import assert from "node:assert/strict";
import { after, before, describe, it } from "node:test";
import { createDatabase } from "../src/db/database.js";
import { createApp } from "../src/app.js";

describe("To-Do AI Backend End-to-End API", () => {
  let db;
  let server;
  let baseUrl;
  let accessToken;
  let refreshToken;
  let createdTaskId;
  let createdHabitId;

  before(async () => {
    db = createDatabase(":memory:");
    server = createApp(db, { rateLimit: { maxRequests: 1000, windowMs: 60_000 } });
    await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
    const addr = server.address();
    baseUrl = `http://127.0.0.1:${addr.port}`;
  });

  after(() => {
    server.close();
    db.close();
  });

  async function api(path, { method = "GET", body, token = accessToken, headers = {} } = {}) {
    const resp = await fetch(`${baseUrl}${path}`, {
      method,
      headers: {
        "Content-Type": "application/json",
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
        ...headers,
      },
      body: body !== undefined ? JSON.stringify(body) : undefined,
    });
    const json = await resp.json().catch(() => ({}));
    return { status: resp.status, json };
  }

  it("reports healthy status and billing plan catalog", async () => {
    const health = await api("/health", { token: null });
    assert.equal(health.status, 200);
    assert.equal(health.json.status, "ok");

    const plans = await api("/api/billing/plans", { token: null });
    assert.equal(plans.status, 200);
    assert.equal(plans.json.plans.length, 5);
    const trial7 = plans.json.plans.find((p) => p.playProductId === "todoai_pro_trial_7d");
    const monthly = plans.json.plans.find((p) => p.playProductId === "todoai_pro_monthly");
    assert.equal(trial7.priceInr, 50);
    assert.equal(monthly.priceInr, 49);
    assert.ok(plans.json.plans.some((p) => p.playProductId === "todoai_pro_yearly"));
  });

  it("registers a new user, seeds starter data, and rotates refresh tokens", async () => {
    const reg = await api("/api/auth/register", {
      method: "POST",
      token: null,
      body: {
        email: "aarav@example.com",
        password: "StrongPassword!123",
        displayName: "Aarav",
        timezone: "Asia/Kolkata",
      },
    });
    assert.equal(reg.status, 201);
    assert.ok(reg.json.accessToken);
    assert.ok(reg.json.refreshToken);
    assert.equal(reg.json.entitlements.isPro, false);

    accessToken = reg.json.accessToken;
    refreshToken = reg.json.refreshToken;

    // Duplicate email rejected
    const dup = await api("/api/auth/register", {
      method: "POST",
      token: null,
      body: { email: "aarav@example.com", password: "StrongPassword!123" },
    });
    assert.equal(dup.status, 409);

    // Seeded lists & tasks exist
    const lists = await api("/api/lists");
    assert.equal(lists.status, 200);
    assert.ok(lists.json.lists.length >= 4);

    // Refresh token rotation works and invalidates old token
    const refreshed = await api("/api/auth/refresh", {
      method: "POST",
      token: null,
      body: { refreshToken },
    });
    assert.equal(refreshed.status, 200);
    const oldRefresh = refreshToken;
    accessToken = refreshed.json.accessToken;
    refreshToken = refreshed.json.refreshToken;

    const replay = await api("/api/auth/refresh", {
      method: "POST",
      token: null,
      body: { refreshToken: oldRefresh },
    });
    assert.equal(replay.status, 401);
  });

  it("rejects unauthorized requests and wrong passwords", async () => {
    const unauth = await api("/api/tasks", { token: null });
    assert.equal(unauth.status, 401);

    const badLogin = await api("/api/auth/login", {
      method: "POST",
      token: null,
      body: { email: "aarav@example.com", password: "WrongPassword" },
    });
    assert.equal(badLogin.status, 401);
  });

  it("supports task CRUD, completion tracking, habits, focus timer, and streak freezes", async () => {
    const createTask = await api("/api/tasks", {
      method: "POST",
      body: {
        title: "Ship Android Play Store bundle",
        priority: "high",
        important: true,
        subtasks: [{ id: "st_1", title: "Run flutter analyze", completed: true }],
      },
    });
    assert.equal(createTask.status, 201);
    createdTaskId = createTask.json.task.id;

    // Complete task -> increments consistency streak
    const doneTask = await api(`/api/tasks/${createdTaskId}`, {
      method: "PATCH",
      body: { completed: true },
    });
    assert.equal(doneTask.status, 200);
    assert.equal(doneTask.json.task.completed, true);

    // Create & toggle habit
    const hab = await api("/api/habits", {
      method: "POST",
      body: { title: "Read 20 pages", color: "#3A7D5C" },
    });
    assert.equal(hab.status, 201);
    createdHabitId = hab.json.habits.find((h) => h.title === "Read 20 pages").id;

    const habToggle = await api(`/api/habits/${createdHabitId}/toggle`, {
      method: "POST",
      body: {},
    });
    assert.equal(habToggle.status, 200);
    const updatedHab = habToggle.json.habits.find((h) => h.id === createdHabitId);
    assert.equal(updatedHab.completedToday, true);
    assert.equal(updatedHab.streak, 1);

    // Log focus session
    const focus = await api("/api/focus/complete", {
      method: "POST",
      body: { durationMinutes: 25, taskId: createdTaskId },
    });
    assert.equal(focus.status, 201);
    assert.equal(focus.json.consistency.totalFocusMinutes, 25);

    // Consistency summary reflects task + habit + streak
    const summary = await api("/api/consistency/summary");
    assert.equal(summary.status, 200);
    assert.ok(summary.json.currentStreak >= 1);
    assert.ok(summary.json.completedToday >= 2);
    assert.equal(summary.json.heatmapDaysReturned, 28); // Free tier cap

    // Streak freeze works once on Free tier
    const freeze1 = await api("/api/consistency/freeze", {
      method: "POST",
      body: { dateKey: "2026-12-26" },
    });
    assert.equal(freeze1.status, 200);
    assert.equal(freeze1.json.freezes.usedThisMonth, 1);

    const freeze2 = await api("/api/consistency/freeze", {
      method: "POST",
      body: { dateKey: "2026-12-25" },
    });
    assert.equal(freeze2.status, 403);
    assert.equal(freeze2.json.error.code, "FREEZE_LIMIT_REACHED");
  });

  it("enforces free-tier list limits and unlocks Pro after verified billing + handles RTDN", async () => {
    // Seeded 3 custom lists -> 4th succeeds, 5th blocked on Free
    const lst4 = await api("/api/lists", { method: "POST", body: { name: "Fitness", color: "#3A7D5C" } });
    assert.equal(lst4.status, 201);
    const lst5 = await api("/api/lists", { method: "POST", body: { name: "Finance", color: "#B7791F" } });
    assert.equal(lst5.status, 403);
    assert.equal(lst5.json.error.code, "LIST_LIMIT_REACHED");

    // Verify sandbox Pro Yearly purchase
    const purchaseToken = "sandbox_play_token_abcdef123456";
    const verify = await api("/api/billing/verify", {
      method: "POST",
      body: { productId: "todoai_pro_yearly", purchaseToken },
    });
    assert.equal(verify.status, 200);
    assert.equal(verify.json.verified, true);
    assert.equal(verify.json.sandbox, true);
    assert.equal(verify.json.entitlements.isPro, true);
    assert.equal(verify.json.entitlements.limits.heatmapDays, 112);
    assert.equal(verify.json.entitlements.limits.monthlyStreakFreezes, 3);

    // 5th list now succeeds for Pro user!
    const lst5Pro = await api("/api/lists", { method: "POST", body: { name: "Finance", color: "#B7791F" } });
    assert.equal(lst5Pro.status, 201);

    // Full 16-week heatmap unlocked
    const proSummary = await api("/api/consistency/summary");
    assert.equal(proSummary.json.heatmapDaysReturned, 112);

    // RTDN webhook rejects wrong secret
    const badRtdn = await api("/api/billing/rtdn", {
      method: "POST",
      token: null,
      headers: { "X-RTDN-Secret": "wrong" },
      body: {},
    });
    assert.equal(badRtdn.status, 401);

    // RTDN webhook revokes subscription cleanly
    const encoded = Buffer.from(
      JSON.stringify({
        subscriptionNotification: {
          notificationType: 12,
          purchaseToken,
          subscriptionId: "todoai_pro_yearly",
        },
      })
    ).toString("base64");
    const rtdn = await api("/api/billing/rtdn", {
      method: "POST",
      token: null,
      headers: { "X-RTDN-Secret": "dev-rtdn-secret" },
      body: { message: { data: encoded } },
    });
    assert.equal(rtdn.status, 200);
    assert.equal(rtdn.json.matchedUser, true);

    const entAfter = await api("/api/billing/entitlements");
    assert.equal(entAfter.json.entitlements.isPro, false);
    assert.equal(entAfter.json.entitlements.status, "revoked");
  });

  it("supports offline sync and Play-compliant account deletion", async () => {
    const sync = await api("/api/sync", {
      method: "POST",
      body: {
        lists: [],
        tasks: [
          {
            id: "tsk_offline_1",
            listId: "inbox",
            title: "Offline queued task",
            priority: "medium",
            completed: false,
            updatedAt: new Date().toISOString(),
          },
        ],
      },
    });
    assert.equal(sync.status, 200);
    assert.ok(sync.json.tasks.some((t) => t.id === "tsk_offline_1"));

    const del = await api("/api/me", { method: "DELETE" });
    assert.equal(del.status, 200);
    assert.equal(del.json.deleted, true);

    const afterDel = await api("/api/me");
    assert.equal(afterDel.status, 401);
  });
});
