import http from "node:http";
import { config } from "./config/env.js";
import { createRateLimiter, requireAuth } from "./middleware/auth.js";
import {
  loginUser,
  loginWithGoogleIdToken,
  publicUser,
  registerUser,
  revokeRefreshToken,
  rotateRefreshToken,
} from "./services/authService.js";
import {
  cancelSubscriptionForUser,
  getEntitlements,
  PLAN_CATALOG,
  processRtdnNotification,
  verifyAndGrantPurchase,
} from "./services/billingService.js";
import {
  applyStreakFreeze,
  getConsistencySummary,
  listHabitsWithStats,
} from "./services/consistencyService.js";
import { withTransaction } from "./db/database.js";
import { uid } from "./utils/crypto.js";
import { isDateKey, todayDateKey } from "./utils/dates.js";
import {
  applySecurityHeaders,
  clampInt,
  HttpError,
  readJsonBody,
  sendError,
  sendJson,
} from "./utils/http.js";

function mapList(row) {
  return {
    id: row.id,
    name: row.name,
    color: row.color,
    isSystem: Boolean(row.is_system),
    sortOrder: row.sort_order,
    updatedAt: row.updated_at,
  };
}

function mapTask(row) {
  let subtasks = [];
  try {
    subtasks = JSON.parse(row.subtasks_json || "[]");
  } catch {
    subtasks = [];
  }
  return {
    id: row.id,
    listId: row.list_id,
    title: row.title,
    notes: row.notes || "",
    completed: Boolean(row.completed),
    completedAt: row.completed_at || null,
    important: Boolean(row.important),
    priority: row.priority || "medium",
    dueDate: row.due_date || null,
    dueTime: row.due_time || null,
    recurrence: row.recurrence || "none",
    subtasks,
    sortOrder: row.sort_order || 0,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function recordCompletion(db, userId, entityType, entityId, dateKey, durationMinutes = 0) {
  db.prepare(
    `INSERT INTO completion_events (id, user_id, entity_type, entity_id, date_key, duration_minutes, created_at)
     VALUES (?, ?, ?, ?, ?, ?, ?)`
  ).run(uid("ce"), userId, entityType, entityId, dateKey, durationMinutes, new Date().toISOString());
}

function removeCompletion(db, userId, entityType, entityId, dateKey = null) {
  if (dateKey) {
    db.prepare(
      `DELETE FROM completion_events WHERE user_id = ? AND entity_type = ? AND entity_id = ? AND date_key = ?`
    ).run(userId, entityType, entityId, dateKey);
  } else {
    db.prepare(
      `DELETE FROM completion_events WHERE user_id = ? AND entity_type = ? AND entity_id = ?`
    ).run(userId, entityType, entityId);
  }
}

export function createApp(db, options = {}) {
  const checkRateLimit = createRateLimiter(options.rateLimit);

  const server = http.createServer(async (req, res) => {
    const origin = req.headers.origin;
    applySecurityHeaders(res, origin, config.corsOrigins);

    if (req.method === "OPTIONS") {
      res.writeHead(204);
      res.end();
      return;
    }

    const url = new URL(req.url || "/", `http://${req.headers.host || "localhost"}`);
    const pathname = url.pathname.replace(/\/+$/, "") || "/";
    const method = req.method || "GET";

    try {
      const clientKey = req.headers["x-forwarded-for"] || req.socket.remoteAddress || "unknown";
      checkRateLimit(`${clientKey}:${pathname.startsWith("/api/auth") ? "auth" : "api"}`);

      // Health check
      if (method === "GET" && pathname === "/health") {
        sendJson(res, 200, {
          status: "ok",
          service: "todo-ai-backend",
          version: "1.0.0",
          billingMode: config.billingMode,
          time: new Date().toISOString(),
        });
        return;
      }

      // Public Billing Plan Catalog
      if (method === "GET" && pathname === "/api/billing/plans") {
        sendJson(res, 200, {
          currencyDefault: "INR",
          billingMode: config.billingMode,
          plans: PLAN_CATALOG,
        });
        return;
      }

      // Google Play RTDN Cloud Pub/Sub Webhook
      if (method === "POST" && pathname === "/api/billing/rtdn") {
        const secret = req.headers["x-rtdn-secret"] || url.searchParams.get("secret") || "";
        if (config.rtdnWebhookSecret && secret !== config.rtdnWebhookSecret) {
          throw new HttpError(401, "INVALID_WEBHOOK_SECRET", "Invalid RTDN webhook secret");
        }
        const body = await readJsonBody(req);
        const result = processRtdnNotification(db, body);
        sendJson(res, 200, result);
        return;
      }

      // Auth Endpoints
      if (method === "POST" && pathname === "/api/auth/register") {
        const body = await readJsonBody(req);
        const result = await registerUser(db, body);
        sendJson(res, 201, result);
        return;
      }
      if (method === "POST" && pathname === "/api/auth/login") {
        const body = await readJsonBody(req);
        const result = await loginUser(db, body);
        sendJson(res, 200, result);
        return;
      }
      if (method === "POST" && pathname === "/api/auth/google") {
        const body = await readJsonBody(req);
        const result = await loginWithGoogleIdToken(db, body);
        sendJson(res, 200, result);
        return;
      }
      if (method === "POST" && pathname === "/api/auth/refresh") {
        const body = await readJsonBody(req);
        const result = rotateRefreshToken(db, body.refreshToken);
        sendJson(res, 200, result);
        return;
      }
      if (method === "POST" && pathname === "/api/auth/logout") {
        const body = await readJsonBody(req);
        revokeRefreshToken(db, body.refreshToken);
        sendJson(res, 200, { ok: true });
        return;
      }

      // All routes below require authentication
      const user = requireAuth(db, req);

      // Profile & Account
      if (method === "GET" && pathname === "/api/me") {
        sendJson(res, 200, {
          user: publicUser(user),
          entitlements: getEntitlements(db, user.id),
        });
        return;
      }

      if (method === "PATCH" && pathname === "/api/me") {
        const body = await readJsonBody(req);
        const entitlements = getEntitlements(db, user.id);
        const allowedThemes = entitlements.limits.customThemes
          ? ["light", "dark", "system", "sage", "espresso", "slate"]
          : ["light", "dark", "system"];
        const nextTheme =
          body.theme && allowedThemes.includes(body.theme) ? body.theme : user.theme;
        if (body.theme && !allowedThemes.includes(body.theme)) {
          throw new HttpError(403, "PRO_REQUIRED", "Custom editorial themes require To-Do AI Pro");
        }
        const nextName =
          typeof body.displayName === "string" && body.displayName.trim()
            ? body.displayName.trim().slice(0, 80)
            : user.display_name;
        const nextTz =
          typeof body.timezone === "string" && body.timezone.trim()
            ? body.timezone.trim().slice(0, 60)
            : user.timezone;
        const nextGoal = clampInt(body.dailyGoal, 1, 20, user.daily_goal);
        const nextReminder =
          typeof body.reminderTime === "string" && /^\d{2}:\d{2}$/.test(body.reminderTime)
            ? body.reminderTime
            : user.reminder_time;
        const now = new Date().toISOString();

        db.prepare(
          `UPDATE users SET display_name = ?, timezone = ?, theme = ?, daily_goal = ?, reminder_time = ?, updated_at = ?
           WHERE id = ?`
        ).run(nextName, nextTz, nextTheme, nextGoal, nextReminder, now, user.id);

        const updated = db.prepare(`SELECT * FROM users WHERE id = ?`).get(user.id);
        sendJson(res, 200, {
          user: publicUser(updated),
          entitlements,
        });
        return;
      }

      if (method === "DELETE" && pathname === "/api/me") {
        // Required by Google Play Store account deletion policy
        db.prepare(`DELETE FROM users WHERE id = ?`).run(user.id);
        sendJson(res, 200, { deleted: true });
        return;
      }

      // Lists
      if (method === "GET" && pathname === "/api/lists") {
        const rows = db
          .prepare(
            `SELECT * FROM lists WHERE user_id = ? AND deleted_at IS NULL ORDER BY sort_order ASC, updated_at ASC`
          )
          .all(user.id);
        sendJson(res, 200, { lists: rows.map(mapList) });
        return;
      }

      if (method === "POST" && pathname === "/api/lists") {
        const body = await readJsonBody(req);
        const name = String(body.name || "").trim().slice(0, 40);
        if (!name) throw new HttpError(400, "INVALID_LIST_NAME", "List name is required");

        const entitlements = getEntitlements(db, user.id);
        const customCount = db
          .prepare(
            `SELECT COUNT(*) as cnt FROM lists WHERE user_id = ? AND is_system = 0 AND deleted_at IS NULL`
          )
          .get(user.id).cnt;
        if (customCount >= entitlements.limits.maxCustomLists) {
          throw new HttpError(
            403,
            "LIST_LIMIT_REACHED",
            `Free plan supports up to ${entitlements.limits.maxCustomLists} custom lists. Upgrade to Pro for unlimited lists.`
          );
        }

        const id = body.id && typeof body.id === "string" ? body.id : uid("lst");
        const color = /^#[0-9a-fA-F]{6}$/.test(body.color || "") ? body.color : "#C84B31";
        const now = new Date().toISOString();
        const maxOrder = db
          .prepare(`SELECT COALESCE(MAX(sort_order), 0) as m FROM lists WHERE user_id = ?`)
          .get(user.id).m;

        db.prepare(
          `INSERT INTO lists (id, user_id, name, color, is_system, sort_order, updated_at)
           VALUES (?, ?, ?, ?, 0, ?, ?)`
        ).run(id, user.id, name, color, Number(maxOrder) + 1, now);

        const row = db.prepare(`SELECT * FROM lists WHERE id = ?`).get(id);
        sendJson(res, 201, { list: mapList(row) });
        return;
      }

      const listMatch = /^\/api\/lists\/([^/]+)$/.exec(pathname);
      if (listMatch) {
        const listId = decodeURIComponent(listMatch[1]);
        const existing = db
          .prepare(`SELECT * FROM lists WHERE id = ? AND user_id = ? AND deleted_at IS NULL`)
          .get(listId, user.id);
        if (!existing) throw new HttpError(404, "LIST_NOT_FOUND", "List not found");

        if (method === "PATCH") {
          const body = await readJsonBody(req);
          const name =
            typeof body.name === "string" && body.name.trim()
              ? body.name.trim().slice(0, 40)
              : existing.name;
          const color = /^#[0-9a-fA-F]{6}$/.test(body.color || "")
            ? body.color
            : existing.color;
          const now = new Date().toISOString();
          db.prepare(`UPDATE lists SET name = ?, color = ?, updated_at = ? WHERE id = ?`).run(
            name,
            color,
            now,
            listId
          );
          const updated = db.prepare(`SELECT * FROM lists WHERE id = ?`).get(listId);
          sendJson(res, 200, { list: mapList(updated) });
          return;
        }

        if (method === "DELETE") {
          if (existing.is_system) {
            throw new HttpError(400, "SYSTEM_LIST", "System lists cannot be deleted");
          }
          const now = new Date().toISOString();
          db.prepare(`UPDATE lists SET deleted_at = ?, updated_at = ? WHERE id = ?`).run(
            now,
            now,
            listId
          );
          sendJson(res, 200, { deleted: true, id: listId });
          return;
        }
      }

      // Tasks
      if (method === "GET" && pathname === "/api/tasks") {
        const rows = db
          .prepare(
            `SELECT * FROM tasks WHERE user_id = ? AND deleted_at IS NULL ORDER BY sort_order ASC, created_at DESC`
          )
          .all(user.id);
        sendJson(res, 200, { tasks: rows.map(mapTask) });
        return;
      }

      if (method === "POST" && pathname === "/api/tasks") {
        const body = await readJsonBody(req);
        const title = String(body.title || "").trim().slice(0, 200);
        if (!title) throw new HttpError(400, "INVALID_TASK_TITLE", "Task title is required");

        const id = body.id && typeof body.id === "string" ? body.id : uid("tsk");
        const fallbackList = db
          .prepare(`SELECT id FROM lists WHERE user_id = ? AND deleted_at IS NULL ORDER BY is_system DESC LIMIT 1`)
          .get(user.id);
        const listId = body.listId || fallbackList?.id || "inbox";
        const priority = ["low", "medium", "high"].includes(body.priority)
          ? body.priority
          : "medium";
        const dueDate = isDateKey(body.dueDate) ? body.dueDate : null;
        const dueTime =
          typeof body.dueTime === "string" && /^\d{2}:\d{2}$/.test(body.dueTime)
            ? body.dueTime
            : null;
        const recurrence = ["none", "daily", "weekdays", "weekly"].includes(body.recurrence)
          ? body.recurrence
          : "none";
        const subtasks = Array.isArray(body.subtasks) ? body.subtasks.slice(0, 50) : [];
        const completed = Boolean(body.completed);
        const now = new Date().toISOString();
        const maxOrder = db
          .prepare(`SELECT COALESCE(MAX(sort_order), 0) as m FROM tasks WHERE user_id = ?`)
          .get(user.id).m;

        withTransaction(db, () => {
          db.prepare(
            `INSERT INTO tasks
              (id, user_id, list_id, title, notes, completed, completed_at, important, priority, due_date, due_time, recurrence, subtasks_json, sort_order, created_at, updated_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
          ).run(
            id,
            user.id,
            listId,
            title,
            String(body.notes || "").slice(0, 4000),
            completed ? 1 : 0,
            completed ? now : null,
            body.important ? 1 : 0,
            priority,
            dueDate,
            dueTime,
            recurrence,
            JSON.stringify(subtasks),
            Number(body.sortOrder ?? Number(maxOrder) + 1),
            now,
            now
          );
          if (completed) {
            recordCompletion(db, user.id, "task", id, todayDateKey(user.timezone));
          }
        });

        const row = db.prepare(`SELECT * FROM tasks WHERE id = ?`).get(id);
        sendJson(res, 201, { task: mapTask(row) });
        return;
      }

      if (method === "POST" && pathname === "/api/tasks/reorder") {
        const body = await readJsonBody(req);
        if (!Array.isArray(body.orderedIds)) {
          throw new HttpError(400, "INVALID_PAYLOAD", "orderedIds array is required");
        }
        const now = new Date().toISOString();
        withTransaction(db, () => {
          const stmt = db.prepare(
            `UPDATE tasks SET sort_order = ?, updated_at = ? WHERE id = ? AND user_id = ?`
          );
          body.orderedIds.forEach((taskId, idx) => {
            stmt.run(idx, now, String(taskId), user.id);
          });
        });
        sendJson(res, 200, { ok: true });
        return;
      }

      const taskMatch = /^\/api\/tasks\/([^/]+)$/.exec(pathname);
      if (taskMatch) {
        const taskId = decodeURIComponent(taskMatch[1]);
        const existing = db
          .prepare(`SELECT * FROM tasks WHERE id = ? AND user_id = ? AND deleted_at IS NULL`)
          .get(taskId, user.id);
        if (!existing) throw new HttpError(404, "TASK_NOT_FOUND", "Task not found");

        if (method === "PATCH") {
          const body = await readJsonBody(req);
          const nextTitle =
            typeof body.title === "string" && body.title.trim()
              ? body.title.trim().slice(0, 200)
              : existing.title;
          const nextNotes =
            typeof body.notes === "string" ? body.notes.slice(0, 4000) : existing.notes;
          const nextCompleted =
            body.completed !== undefined ? Boolean(body.completed) : Boolean(existing.completed);
          const nextImportant =
            body.important !== undefined ? Boolean(body.important) : Boolean(existing.important);
          const nextPriority = ["low", "medium", "high"].includes(body.priority)
            ? body.priority
            : existing.priority;
          const nextListId = typeof body.listId === "string" && body.listId ? body.listId : existing.list_id;
          const nextDueDate =
            body.dueDate === null
              ? null
              : isDateKey(body.dueDate)
              ? body.dueDate
              : existing.due_date;
          const nextDueTime =
            body.dueTime === null
              ? null
              : typeof body.dueTime === "string" && /^\d{2}:\d{2}$/.test(body.dueTime)
              ? body.dueTime
              : existing.due_time;
          const nextRecurrence = ["none", "daily", "weekdays", "weekly"].includes(body.recurrence)
            ? body.recurrence
            : existing.recurrence;
          const nextSubtasksJson = Array.isArray(body.subtasks)
            ? JSON.stringify(body.subtasks.slice(0, 50))
            : existing.subtasks_json;
          const now = new Date().toISOString();
          const completedAt = nextCompleted ? existing.completed_at || now : null;
          const dateKey = isDateKey(body.dateKey) ? body.dateKey : todayDateKey(user.timezone);

          withTransaction(db, () => {
            db.prepare(
              `UPDATE tasks
               SET list_id = ?, title = ?, notes = ?, completed = ?, completed_at = ?, important = ?,
                   priority = ?, due_date = ?, due_time = ?, recurrence = ?, subtasks_json = ?, updated_at = ?
               WHERE id = ? AND user_id = ?`
            ).run(
              nextListId,
              nextTitle,
              nextNotes,
              nextCompleted ? 1 : 0,
              completedAt,
              nextImportant ? 1 : 0,
              nextPriority,
              nextDueDate,
              nextDueTime,
              nextRecurrence,
              nextSubtasksJson,
              now,
              taskId,
              user.id
            );

            if (!existing.completed && nextCompleted) {
              recordCompletion(db, user.id, "task", taskId, dateKey);
            } else if (existing.completed && !nextCompleted) {
              removeCompletion(db, user.id, "task", taskId);
            }
          });

          const updated = db.prepare(`SELECT * FROM tasks WHERE id = ?`).get(taskId);
          sendJson(res, 200, { task: mapTask(updated) });
          return;
        }

        if (method === "DELETE") {
          const now = new Date().toISOString();
          db.prepare(`UPDATE tasks SET deleted_at = ?, updated_at = ? WHERE id = ?`).run(
            now,
            now,
            taskId
          );
          sendJson(res, 200, { deleted: true, id: taskId });
          return;
        }
      }

      // Offline-first Bulk Sync (Last-Write-Wins)
      if (method === "POST" && pathname === "/api/sync") {
        const body = await readJsonBody(req);
        const now = new Date().toISOString();

        withTransaction(db, () => {
          if (Array.isArray(body.lists)) {
            for (const l of body.lists.slice(0, 200)) {
              if (!l?.id || !l?.name) continue;
              const existing = db
                .prepare(`SELECT updated_at FROM lists WHERE id = ? AND user_id = ?`)
                .get(l.id, user.id);
              const incomingTs = l.updatedAt || now;
              if (!existing || incomingTs > existing.updated_at) {
                db.prepare(
                  `INSERT INTO lists (id, user_id, name, color, is_system, sort_order, deleted_at, updated_at)
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                   ON CONFLICT(id) DO UPDATE SET
                     name = excluded.name,
                     color = excluded.color,
                     sort_order = excluded.sort_order,
                     deleted_at = excluded.deleted_at,
                     updated_at = excluded.updated_at`
                ).run(
                  String(l.id),
                  user.id,
                  String(l.name).slice(0, 40),
                  /^#[0-9a-fA-F]{6}$/.test(l.color || "") ? l.color : "#6B7280",
                  l.isSystem ? 1 : 0,
                  Number(l.sortOrder || 0),
                  l.deletedAt || null,
                  incomingTs
                );
              }
            }
          }

          if (Array.isArray(body.tasks)) {
            for (const t of body.tasks.slice(0, 1000)) {
              if (!t?.id || !t?.title) continue;
              const existing = db
                .prepare(`SELECT completed, updated_at FROM tasks WHERE id = ? AND user_id = ?`)
                .get(t.id, user.id);
              const incomingTs = t.updatedAt || now;
              if (!existing || incomingTs > existing.updated_at) {
                const isDone = Boolean(t.completed);
                db.prepare(
                  `INSERT INTO tasks
                    (id, user_id, list_id, title, notes, completed, completed_at, important, priority, due_date, due_time, recurrence, subtasks_json, sort_order, deleted_at, created_at, updated_at)
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                   ON CONFLICT(id) DO UPDATE SET
                     list_id = excluded.list_id,
                     title = excluded.title,
                     notes = excluded.notes,
                     completed = excluded.completed,
                     completed_at = excluded.completed_at,
                     important = excluded.important,
                     priority = excluded.priority,
                     due_date = excluded.due_date,
                     due_time = excluded.due_time,
                     recurrence = excluded.recurrence,
                     subtasks_json = excluded.subtasks_json,
                     sort_order = excluded.sort_order,
                     deleted_at = excluded.deleted_at,
                     updated_at = excluded.updated_at`
                ).run(
                  String(t.id),
                  user.id,
                  String(t.listId || "inbox"),
                  String(t.title).slice(0, 200),
                  String(t.notes || "").slice(0, 4000),
                  isDone ? 1 : 0,
                  isDone ? t.completedAt || now : null,
                  t.important ? 1 : 0,
                  ["low", "medium", "high"].includes(t.priority) ? t.priority : "medium",
                  isDateKey(t.dueDate) ? t.dueDate : null,
                  typeof t.dueTime === "string" && /^\d{2}:\d{2}$/.test(t.dueTime) ? t.dueTime : null,
                  ["none", "daily", "weekdays", "weekly"].includes(t.recurrence) ? t.recurrence : "none",
                  JSON.stringify(Array.isArray(t.subtasks) ? t.subtasks : []),
                  Number(t.sortOrder || 0),
                  t.deletedAt || null,
                  t.createdAt || now,
                  incomingTs
                );
                if (!existing?.completed && isDone) {
                  recordCompletion(db, user.id, "task", String(t.id), todayDateKey(user.timezone));
                }
              }
            }
          }
        });

        const lists = db
          .prepare(`SELECT * FROM lists WHERE user_id = ? AND deleted_at IS NULL ORDER BY sort_order ASC`)
          .all(user.id)
          .map(mapList);
        const tasks = db
          .prepare(`SELECT * FROM tasks WHERE user_id = ? AND deleted_at IS NULL ORDER BY sort_order ASC`)
          .all(user.id)
          .map(mapTask);

        sendJson(res, 200, {
          syncedAt: now,
          lists,
          tasks,
          habits: listHabitsWithStats(db, user),
          consistency: getConsistencySummary(db, user),
          entitlements: getEntitlements(db, user.id),
        });
        return;
      }

      // Consistency Engine & Focus Timer
      if (method === "GET" && pathname === "/api/consistency/summary") {
        const days = url.searchParams.get("days");
        sendJson(res, 200, getConsistencySummary(db, user, days));
        return;
      }

      if (method === "POST" && pathname === "/api/consistency/freeze") {
        const body = await readJsonBody(req);
        const dateKey = isDateKey(body.dateKey) ? body.dateKey : todayDateKey(user.timezone);
        const summary = applyStreakFreeze(db, user, dateKey);
        sendJson(res, 200, summary);
        return;
      }

      if (method === "POST" && pathname === "/api/focus/complete") {
        const body = await readJsonBody(req);
        const minutes = clampInt(body.durationMinutes, 1, 180, 25);
        const dateKey = isDateKey(body.dateKey) ? body.dateKey : todayDateKey(user.timezone);
        const taskId = typeof body.taskId === "string" && body.taskId ? body.taskId : "general";
        recordCompletion(db, user.id, "focus", taskId, dateKey, minutes);
        sendJson(res, 201, {
          recorded: true,
          durationMinutes: minutes,
          consistency: getConsistencySummary(db, user),
        });
        return;
      }

      // Habits
      if (method === "GET" && pathname === "/api/habits") {
        sendJson(res, 200, { habits: listHabitsWithStats(db, user) });
        return;
      }

      if (method === "POST" && pathname === "/api/habits") {
        const body = await readJsonBody(req);
        const title = String(body.title || "").trim().slice(0, 80);
        if (!title) throw new HttpError(400, "INVALID_HABIT_TITLE", "Habit title is required");
        const id = uid("hab");
        const now = new Date().toISOString();
        const color = /^#[0-9a-fA-F]{6}$/.test(body.color || "") ? body.color : "#3A7D5C";
        const icon = typeof body.icon === "string" ? body.icon.slice(0, 24) : "flame";
        const frequency = ["daily", "weekdays", "custom"].includes(body.frequency)
          ? body.frequency
          : "daily";
        const targetDays = Array.isArray(body.targetDays) ? body.targetDays : [1, 2, 3, 4, 5, 6, 7];
        const targetPerDay = clampInt(body.targetPerDay, 1, 20, 1);

        db.prepare(
          `INSERT INTO habits (id, user_id, title, color, icon, frequency, target_days_json, target_per_day, reminder_time, created_at, updated_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
        ).run(
          id,
          user.id,
          title,
          color,
          icon,
          frequency,
          JSON.stringify(targetDays),
          targetPerDay,
          typeof body.reminderTime === "string" ? body.reminderTime : null,
          now,
          now
        );

        sendJson(res, 201, { habits: listHabitsWithStats(db, user) });
        return;
      }

      const habitToggleMatch = /^\/api\/habits\/([^/]+)\/toggle$/.exec(pathname);
      if (habitToggleMatch && method === "POST") {
        const habitId = decodeURIComponent(habitToggleMatch[1]);
        const habit = db
          .prepare(`SELECT * FROM habits WHERE id = ? AND user_id = ? AND archived = 0`)
          .get(habitId, user.id);
        if (!habit) throw new HttpError(404, "HABIT_NOT_FOUND", "Habit not found");
        const body = await readJsonBody(req);
        const dateKey = isDateKey(body.dateKey) ? body.dateKey : todayDateKey(user.timezone);
        const existingLog = db
          .prepare(`SELECT * FROM habit_logs WHERE habit_id = ? AND date_key = ?`)
          .get(habitId, dateKey);

        withTransaction(db, () => {
          if (existingLog) {
            db.prepare(`DELETE FROM habit_logs WHERE id = ?`).run(existingLog.id);
            removeCompletion(db, user.id, "habit", habitId, dateKey);
          } else {
            db.prepare(
              `INSERT INTO habit_logs (id, user_id, habit_id, date_key, count, completed_at)
               VALUES (?, ?, ?, ?, ?, ?)`
            ).run(uid("hl"), user.id, habitId, dateKey, habit.target_per_day, new Date().toISOString());
            recordCompletion(db, user.id, "habit", habitId, dateKey);
          }
        });

        sendJson(res, 200, {
          habits: listHabitsWithStats(db, user),
          consistency: getConsistencySummary(db, user),
        });
        return;
      }

      const habitMatch = /^\/api\/habits\/([^/]+)$/.exec(pathname);
      if (habitMatch && method === "DELETE") {
        const habitId = decodeURIComponent(habitMatch[1]);
        db.prepare(`UPDATE habits SET archived = 1, updated_at = ? WHERE id = ? AND user_id = ?`).run(
          new Date().toISOString(),
          habitId,
          user.id
        );
        sendJson(res, 200, { deleted: true, id: habitId });
        return;
      }

      // Billing & Entitlements
      if (method === "GET" && pathname === "/api/billing/entitlements") {
        sendJson(res, 200, {
          entitlements: getEntitlements(db, user.id),
          billingMode: config.billingMode,
        });
        return;
      }

      if (method === "POST" && pathname === "/api/billing/verify") {
        const body = await readJsonBody(req);
        const result = await verifyAndGrantPurchase(db, user.id, {
          productId: body.productId,
          purchaseToken: body.purchaseToken,
          packageName: body.packageName,
        });
        sendJson(res, 200, result);
        return;
      }

      if (method === "POST" && pathname === "/api/billing/cancel") {
        const entitlements = cancelSubscriptionForUser(db, user.id);
        sendJson(res, 200, { entitlements });
        return;
      }

      // Portable Export
      if (method === "GET" && pathname === "/api/export") {
        const lists = db
          .prepare(`SELECT * FROM lists WHERE user_id = ? AND deleted_at IS NULL`)
          .all(user.id)
          .map(mapList);
        const tasks = db
          .prepare(`SELECT * FROM tasks WHERE user_id = ? AND deleted_at IS NULL`)
          .all(user.id)
          .map(mapTask);
        sendJson(res, 200, {
          exportedAt: new Date().toISOString(),
          user: publicUser(user),
          lists,
          tasks,
          habits: listHabitsWithStats(db, user),
          consistency: getConsistencySummary(db, user),
        });
        return;
      }

      throw new HttpError(404, "NOT_FOUND", `Route not found: ${method} ${pathname}`);
    } catch (err) {
      sendError(res, err);
    }
  });

  return server;
}
