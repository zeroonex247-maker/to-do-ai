import { config } from "../config/env.js";
import { verifyJwt } from "../utils/crypto.js";
import { HttpError } from "../utils/http.js";

export function extractBearerToken(req) {
  const header = req.headers.authorization;
  if (!header || typeof header !== "string") return null;
  const match = /^Bearer\s+(.+)$/i.exec(header.trim());
  return match ? match[1].trim() : null;
}

export function requireAuth(db, req) {
  const token = extractBearerToken(req);
  if (!token) {
    throw new HttpError(401, "AUTH_REQUIRED", "Authentication token is required");
  }
  const payload = verifyJwt(token, config.jwtAccessSecret);
  if (!payload || !payload.sub) {
    throw new HttpError(401, "INVALID_TOKEN", "Access token is invalid or expired");
  }
  const user = db
    .prepare(
      `SELECT id, email, display_name, avatar_url, timezone, theme, daily_goal, reminder_time, created_at, updated_at
       FROM users WHERE id = ?`
    )
    .get(payload.sub);
  if (!user) {
    throw new HttpError(401, "USER_NOT_FOUND", "Account no longer exists");
  }
  return user;
}

export function createRateLimiter({
  windowMs = config.rateLimitWindowMs,
  maxRequests = config.rateLimitMaxRequests,
} = {}) {
  const buckets = new Map();

  return function checkRateLimit(key) {
    const now = Date.now();
    let entry = buckets.get(key);
    if (!entry || now >= entry.resetAt) {
      entry = { count: 0, resetAt: now + windowMs };
      buckets.set(key, entry);
    }
    entry.count += 1;
    // Periodically prune stale buckets to prevent memory growth
    if (buckets.size > 5000) {
      for (const [k, v] of buckets) {
        if (now >= v.resetAt) buckets.delete(k);
      }
    }
    if (entry.count > maxRequests) {
      throw new HttpError(429, "RATE_LIMITED", "Too many requests. Please slow down.");
    }
  };
}
