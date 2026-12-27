import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";

function loadDotEnv(filePath = path.resolve(process.cwd(), ".env")) {
  if (!fs.existsSync(filePath)) return;
  const content = fs.readFileSync(filePath, "utf8");
  for (const rawLine of content.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith("#")) continue;
    const eq = line.indexOf("=");
    if (eq === -1) continue;
    const key = line.slice(0, eq).trim();
    const val = line.slice(eq + 1).trim().replace(/^["']|["']$/g, "");
    if (!(key in process.env)) {
      process.env[key] = val;
    }
  }
}

loadDotEnv();

const nodeEnv = process.env.NODE_ENV || "development";
const isProd = nodeEnv === "production";

const accessSecret =
  process.env.JWT_ACCESS_SECRET ||
  (isProd
    ? (() => {
        throw new Error("JWT_ACCESS_SECRET must be set in production");
      })()
    : crypto.createHash("sha256").update("todo-ai-dev-jwt-secret").digest("hex"));

export const config = Object.freeze({
  port: Number(process.env.PORT || 4000),
  nodeEnv,
  isProd,
  corsOrigins: (process.env.CORS_ORIGINS || "*")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean),
  databasePath: process.env.DATABASE_PATH || "./data/todo_ai.sqlite",
  jwtAccessSecret: accessSecret,
  jwtAccessTtlSeconds: Number(process.env.JWT_ACCESS_TTL_SECONDS || 900),
  refreshTokenTtlDays: Number(process.env.REFRESH_TOKEN_TTL_DAYS || 30),
  googleClientId: process.env.GOOGLE_CLIENT_ID || "",
  billingMode: (process.env.BILLING_MODE || (isProd ? "production" : "sandbox")).toLowerCase(),
  playPackageName: process.env.GOOGLE_PLAY_PACKAGE_NAME || "com.todoai.app",
  playServiceAccountPath: process.env.GOOGLE_PLAY_SERVICE_ACCOUNT_PATH || "",
  rtdnWebhookSecret: process.env.RTDN_WEBHOOK_SECRET || (isProd ? "" : "dev-rtdn-secret"),
  rateLimitWindowMs: Number(process.env.RATE_LIMIT_WINDOW_MS || 60_000),
  rateLimitMaxRequests: Number(process.env.RATE_LIMIT_MAX_REQUESTS || 120),
});
