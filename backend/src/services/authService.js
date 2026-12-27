import { config } from "../config/env.js";
import { hashPassword, randomToken, sha256, signJwt, uid, verifyPassword } from "../utils/crypto.js";
import { shiftDateKey, todayDateKey } from "../utils/dates.js";
import { HttpError, isEmailValid } from "../utils/http.js";
import { withTransaction } from "../db/database.js";
import { getEntitlements } from "./billingService.js";

const DEFAULT_LISTS = [
  { name: "Inbox", color: "#6B7280", isSystem: 1 },
  { name: "Personal", color: "#3A7D5C", isSystem: 0 },
  { name: "Work", color: "#C84B31", isSystem: 0 },
  { name: "Study", color: "#3B6E8C", isSystem: 0 },
];

const DEFAULT_HABITS = [
  { title: "Morning top-3 planning", color: "#C84B31", icon: "sun" },
  { title: "25-min deep focus block", color: "#3A7D5C", icon: "timer" },
  { title: "Evening shutdown review", color: "#3B6E8C", icon: "moon" },
];

export function publicUser(user) {
  return {
    id: user.id,
    email: user.email,
    displayName: user.display_name,
    avatarUrl: user.avatar_url || null,
    timezone: user.timezone,
    theme: user.theme,
    dailyGoal: user.daily_goal,
    reminderTime: user.reminder_time,
    createdAt: user.created_at,
  };
}

function seedNewUser(db, userId, timezone) {
  const now = new Date().toISOString();
  const today = todayDateKey(timezone);
  const tomorrow = shiftDateKey(today, 1);

  const listIds = [];
  DEFAULT_LISTS.forEach((l, idx) => {
    const id = idx === 0 ? `inbox_${userId.slice(-6)}` : uid("lst");
    listIds.push(id);
    db.prepare(
      `INSERT INTO lists (id, user_id, name, color, is_system, sort_order, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?)`
    ).run(id, userId, l.name, l.color, l.isSystem, idx, now);
  });

  const starterTasks = [
    {
      listId: listIds[2],
      title: "Plan weekly priorities and top three goals",
      notes: "Pick one deep-work milestone for each day.",
      important: 1,
      priority: "high",
      dueDate: today,
      dueTime: "09:30",
      subtasks: [
        { id: uid("st"), title: "Review last week wins", completed: true },
        { id: uid("st"), title: "Block 2 deep-work slots", completed: false },
      ],
    },
    {
      listId: listIds[1],
      title: "Evening walk & disconnect",
      notes: "25 minutes without phone to reset consistency.",
      important: 0,
      priority: "medium",
      dueDate: today,
      dueTime: "18:30",
      subtasks: [],
    },
    {
      listId: listIds[3],
      title: "Review Flutter state notes",
      notes: "Summarize offline sync pattern.",
      important: 0,
      priority: "low",
      dueDate: tomorrow,
      dueTime: null,
      subtasks: [],
    },
  ];

  starterTasks.forEach((t, idx) => {
    db.prepare(
      `INSERT INTO tasks
        (id, user_id, list_id, title, notes, completed, important, priority, due_date, due_time, subtasks_json, sort_order, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, 0, ?, ?, ?, ?, ?, ?, ?, ?)`
    ).run(
      uid("tsk"),
      userId,
      t.listId,
      t.title,
      t.notes,
      t.important,
      t.priority,
      t.dueDate,
      t.dueTime,
      JSON.stringify(t.subtasks),
      idx,
      now,
      now
    );
  });

  DEFAULT_HABITS.forEach((h) => {
    db.prepare(
      `INSERT INTO habits (id, user_id, title, color, icon, frequency, target_days_json, target_per_day, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, 'daily', '[1,2,3,4,5,6,7]', 1, ?, ?)`
    ).run(uid("hab"), userId, h.title, h.color, h.icon, now, now);
  });

  db.prepare(
    `INSERT INTO subscriptions (id, user_id, plan_id, status, provider, updated_at)
     VALUES (?, ?, 'free', 'active', 'none', ?)`
  ).run(uid("sub"), userId, now);
}

export function issueAuthTokens(db, user, deviceLabel = "android") {
  const accessToken = signJwt(
    { sub: user.id, email: user.email },
    config.jwtAccessSecret,
    config.jwtAccessTtlSeconds
  );
  const refreshToken = randomToken(40);
  const expiresAt = new Date(
    Date.now() + config.refreshTokenTtlDays * 24 * 60 * 60 * 1000
  ).toISOString();

  db.prepare(
    `INSERT INTO refresh_tokens (id, user_id, token_hash, device_label, expires_at, created_at)
     VALUES (?, ?, ?, ?, ?, ?)`
  ).run(uid("rt"), user.id, sha256(refreshToken), deviceLabel, expiresAt, new Date().toISOString());

  return {
    accessToken,
    refreshToken,
    expiresIn: config.jwtAccessTtlSeconds,
    user: publicUser(user),
    entitlements: getEntitlements(db, user.id),
  };
}

export async function registerUser(db, { email, password, displayName, timezone }) {
  const cleanEmail = String(email || "").trim().toLowerCase();
  if (!isEmailValid(cleanEmail)) {
    throw new HttpError(400, "INVALID_EMAIL", "Please enter a valid email address");
  }
  if (!password || String(password).length < 8) {
    throw new HttpError(400, "WEAK_PASSWORD", "Password must be at least 8 characters long");
  }
  const existing = db.prepare(`SELECT id FROM users WHERE email = ?`).get(cleanEmail);
  if (existing) {
    throw new HttpError(409, "EMAIL_EXISTS", "An account with this email already exists");
  }

  const name = String(displayName || cleanEmail.split("@")[0]).trim().slice(0, 80);
  const tz = String(timezone || "Asia/Kolkata").trim().slice(0, 60);
  const passHash = await hashPassword(String(password));
  const id = uid("usr");
  const now = new Date().toISOString();

  withTransaction(db, () => {
    db.prepare(
      `INSERT INTO users (id, email, password_hash, display_name, timezone, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?)`
    ).run(id, cleanEmail, passHash, name, tz, now, now);
    seedNewUser(db, id, tz);
  });

  const user = db.prepare(`SELECT * FROM users WHERE id = ?`).get(id);
  return issueAuthTokens(db, user, "android");
}

export async function loginUser(db, { email, password, deviceLabel }) {
  const cleanEmail = String(email || "").trim().toLowerCase();
  if (!isEmailValid(cleanEmail) || !password) {
    throw new HttpError(400, "INVALID_CREDENTIALS", "Email and password are required");
  }
  const user = db.prepare(`SELECT * FROM users WHERE email = ?`).get(cleanEmail);
  if (!user || !user.password_hash) {
    throw new HttpError(401, "INVALID_CREDENTIALS", "Incorrect email or password");
  }
  const ok = await verifyPassword(String(password), user.password_hash);
  if (!ok) {
    throw new HttpError(401, "INVALID_CREDENTIALS", "Incorrect email or password");
  }
  return issueAuthTokens(db, user, deviceLabel || "android");
}

export async function loginWithGoogleIdToken(db, { idToken, timezone }) {
  if (!idToken || typeof idToken !== "string") {
    throw new HttpError(400, "MISSING_GOOGLE_TOKEN", "Google idToken is required");
  }
  if (!config.googleClientId) {
    throw new HttpError(
      503,
      "GOOGLE_AUTH_NOT_CONFIGURED",
      "GOOGLE_CLIENT_ID is not configured on the server"
    );
  }
  const resp = await fetch(
    `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`
  );
  if (!resp.ok) {
    throw new HttpError(401, "INVALID_GOOGLE_TOKEN", "Could not verify Google sign-in token");
  }
  const info = await resp.json();
  if (info.aud !== config.googleClientId || info.email_verified !== "true") {
    throw new HttpError(401, "GOOGLE_TOKEN_MISMATCH", "Google token audience or email verification failed");
  }

  let user = db
    .prepare(`SELECT * FROM users WHERE google_sub = ? OR email = ?`)
    .get(info.sub, String(info.email).toLowerCase());

  if (!user) {
    const id = uid("usr");
    const now = new Date().toISOString();
    const tz = timezone || "Asia/Kolkata";
    withTransaction(db, () => {
      db.prepare(
        `INSERT INTO users (id, email, google_sub, display_name, avatar_url, timezone, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)`
      ).run(
        id,
        String(info.email).toLowerCase(),
        info.sub,
        info.name || info.email.split("@")[0],
        info.picture || null,
        tz,
        now,
        now
      );
      seedNewUser(db, id, tz);
    });
    user = db.prepare(`SELECT * FROM users WHERE id = ?`).get(id);
  } else if (!user.google_sub) {
    db.prepare(`UPDATE users SET google_sub = ?, avatar_url = COALESCE(avatar_url, ?), updated_at = ? WHERE id = ?`).run(
      info.sub,
      info.picture || null,
      new Date().toISOString(),
      user.id
    );
    user = db.prepare(`SELECT * FROM users WHERE id = ?`).get(user.id);
  }

  return issueAuthTokens(db, user, "android-google");
}

export function rotateRefreshToken(db, refreshToken) {
  if (!refreshToken || typeof refreshToken !== "string") {
    throw new HttpError(400, "MISSING_REFRESH_TOKEN", "refreshToken is required");
  }
  const hash = sha256(refreshToken);
  const record = db.prepare(`SELECT * FROM refresh_tokens WHERE token_hash = ?`).get(hash);
  if (!record || record.revoked_at) {
    throw new HttpError(401, "INVALID_REFRESH_TOKEN", "Refresh token is invalid or revoked");
  }
  if (new Date(record.expires_at).getTime() <= Date.now()) {
    throw new HttpError(401, "REFRESH_TOKEN_EXPIRED", "Refresh token has expired");
  }
  const user = db.prepare(`SELECT * FROM users WHERE id = ?`).get(record.user_id);
  if (!user) {
    throw new HttpError(401, "USER_NOT_FOUND", "Account no longer exists");
  }

  db.prepare(`UPDATE refresh_tokens SET revoked_at = ? WHERE id = ?`).run(
    new Date().toISOString(),
    record.id
  );
  return issueAuthTokens(db, user, record.device_label || "android");
}

export function revokeRefreshToken(db, refreshToken) {
  if (!refreshToken) return;
  db.prepare(`UPDATE refresh_tokens SET revoked_at = ? WHERE token_hash = ? AND revoked_at IS NULL`).run(
    new Date().toISOString(),
    sha256(refreshToken)
  );
}
