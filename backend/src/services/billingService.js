import fs from "node:fs";
import crypto from "node:crypto";
import { config } from "../config/env.js";
import { sha256, uid } from "../utils/crypto.js";
import { HttpError } from "../utils/http.js";

export const PLAN_CATALOG = Object.freeze([
  {
    id: "free",
    playProductId: null,
    type: "free",
    name: "Free",
    tagline: "Calm daily task planning",
    priceInr: 0,
    priceUsd: 0,
    billingPeriod: null,
    trialDays: 0,
    limits: {
      maxCustomLists: 4,
      heatmapDays: 28,
      monthlyStreakFreezes: 1,
      cloudSync: true,
      focusAnalytics: false,
      customThemes: false,
      aiInsights: false,
    },
    features: [
      "Unlimited tasks & subtasks",
      "Smart quick-add parser",
      "4 custom color-coded lists",
      "7-day streak & 4-week heatmap",
      "1 streak freeze per month",
      "Cloud sync across devices",
    ],
  },
  {
    id: "pro_trial_7d",
    playProductId: "todoai_pro_trial_7d",
    type: "inapp",
    name: "7-Day Trial Pass",
    tagline: "Full Pro access for 7 days (intro pass)",
    priceInr: 50,
    priceUsd: 0.99,
    billingPeriod: "P7D",
    trialDays: 0,
    badge: "7-Day Intro",
    features: [
      "Full Pro consistency hub for 7 days",
      "16-week heatmap & 3 streak freezes",
      "Pro Sage theme & unlimited lists",
      "One-time intro pass (no auto-renewal)",
    ],
  },
  {
    id: "pro_monthly",
    playProductId: "todoai_pro_monthly",
    type: "subscription",
    name: "Pro Monthly",
    tagline: "Full consistency engine & analytics",
    priceInr: 49,
    priceUsd: 0.99,
    billingPeriod: "P1M",
    trialDays: 0,
    badge: "Popular",
    features: [
      "Unlimited custom lists & smart tags",
      "Full 16-week & yearly consistency heatmap",
      "3 streak freezes per month",
      "Pomodoro focus timer & deep analytics",
      "Smart daily planner insights",
      "Exclusive editorial color themes",
      "Priority cloud backups & CSV export",
    ],
  },
  {
    id: "pro_yearly",
    playProductId: "todoai_pro_yearly",
    type: "subscription",
    name: "Pro Yearly",
    tagline: "Best value — save 24% vs ₹49/mo",
    priceInr: 449,
    priceUsd: 8.99,
    billingPeriod: "P1Y",
    trialDays: 0,
    badge: "Best Value",
    features: [
      "Everything in Pro Monthly",
      "Save 24% vs monthly billing (₹449/yr)",
      "Early access to AI habit coaching",
    ],
  },
  {
    id: "pro_lifetime",
    playProductId: "todoai_pro_lifetime",
    type: "inapp",
    name: "Lifetime",
    tagline: "Pay once, own Pro forever",
    priceInr: 1499,
    priceUsd: 29.99,
    billingPeriod: null,
    trialDays: 0,
    badge: "One-Time",
    features: [
      "Everything in Pro forever",
      "No recurring subscription",
      "All future Pro consistency features",
    ],
  },
]);

export function findPlanByProductId(productId) {
  return (
    PLAN_CATALOG.find(
      (p) => p.playProductId === productId || p.id === productId
    ) || null
  );
}

export function getEntitlements(db, userId) {
  const row = db
    .prepare(`SELECT * FROM subscriptions WHERE user_id = ?`)
    .get(userId);

  const now = Date.now();
  const isPeriodActive =
    row &&
    (row.plan_id === "pro_lifetime" ||
      !row.current_period_end ||
      new Date(row.current_period_end).getTime() > now);

  const isPro = Boolean(
    row &&
      row.plan_id !== "free" &&
      ["active", "trialing", "grace_period", "canceled"].includes(row.status) &&
      isPeriodActive
  );

  return {
    planId: isPro ? row.plan_id : "free",
    status: row ? row.status : "active",
    provider: row ? row.provider : "none",
    isPro,
    autoRenew: Boolean(row?.auto_renew),
    orderId: row?.order_id || null,
    currentPeriodStart: row?.current_period_start || null,
    currentPeriodEnd: row?.current_period_end || null,
    limits: {
      maxCustomLists: isPro ? 999 : 4,
      heatmapDays: isPro ? 112 : 28,
      monthlyStreakFreezes: isPro ? 3 : 1,
      cloudSync: true,
      focusAnalytics: isPro,
      customThemes: isPro,
      aiInsights: isPro,
    },
  };
}

async function getGooglePlayAccessToken(serviceAccountPath) {
  const raw = fs.readFileSync(serviceAccountPath, "utf8");
  const sa = JSON.parse(raw);
  const now = Math.floor(Date.now() / 1000);
  const header = Buffer.from(JSON.stringify({ alg: "RS256", typ: "JWT" })).toString("base64url");
  const claim = Buffer.from(
    JSON.stringify({
      iss: sa.client_email,
      scope: "https://www.googleapis.com/auth/androidpublisher",
      aud: sa.token_uri || "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    })
  ).toString("base64url");
  const sign = crypto.createSign("RSA-SHA256");
  sign.update(`${header}.${claim}`);
  const signature = sign.sign(sa.private_key, "base64url");
  const assertion = `${header}.${claim}.${signature}`;

  const tokenResp = await fetch(sa.token_uri || "https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!tokenResp.ok) {
    throw new HttpError(502, "PLAY_AUTH_FAILED", "Failed to authenticate with Google Play API");
  }
  const tokenData = await tokenResp.json();
  return tokenData.access_token;
}

async function verifyWithGooglePlayApi({ packageName, productId, purchaseToken, type }) {
  if (!config.playServiceAccountPath || !fs.existsSync(config.playServiceAccountPath)) {
    throw new HttpError(
      503,
      "BILLING_NOT_CONFIGURED",
      "Google Play service account credentials are not configured on the server"
    );
  }
  const accessToken = await getGooglePlayAccessToken(config.playServiceAccountPath);
  const endpoint =
    type === "inapp"
      ? `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${encodeURIComponent(
          packageName
        )}/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}`
      : `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${encodeURIComponent(
          packageName
        )}/purchases/subscriptionsv2/tokens/${encodeURIComponent(purchaseToken)}`;

  const resp = await fetch(endpoint, {
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  if (!resp.ok) {
    throw new HttpError(402, "INVALID_PURCHASE", "Google Play could not verify this purchase token");
  }
  const data = await resp.json();

  if (type === "inapp") {
    if (data.purchaseState !== 0) {
      throw new HttpError(402, "PURCHASE_NOT_COMPLETED", "One-time purchase is not in completed state");
    }
    const startMs = Number(data.purchaseTimeMillis || Date.now());
    const startDt = new Date(startMs);
    const isSevenDayPass = productId === "todoai_pro_trial_7d";
    const endIso = isSevenDayPass
      ? new Date(startMs + 7 * 24 * 60 * 60 * 1000).toISOString()
      : null;
    return {
      status: "active",
      orderId: data.orderId || null,
      periodStart: startDt.toISOString(),
      periodEnd: endIso,
      autoRenew: false,
      raw: data,
    };
  }

  const lineItem = data.lineItems?.[0] || {};
  const stateMap = {
    SUBSCRIPTION_STATE_ACTIVE: "active",
    SUBSCRIPTION_STATE_IN_GRACE_PERIOD: "grace_period",
    SUBSCRIPTION_STATE_CANCELED: "canceled",
    SUBSCRIPTION_STATE_EXPIRED: "expired",
    SUBSCRIPTION_STATE_REVOKED: "revoked",
    SUBSCRIPTION_STATE_PAUSED: "expired",
  };
  return {
    status: stateMap[data.subscriptionState] || "active",
    orderId: data.latestOrderId || null,
    periodStart: data.startTime || new Date().toISOString(),
    periodEnd: lineItem.expiryTime || null,
    autoRenew: Boolean(lineItem.autoRenewingPlan?.autoRenewEnabled),
    raw: data,
  };
}

export async function verifyAndGrantPurchase(db, userId, { productId, purchaseToken, packageName }) {
  const plan = findPlanByProductId(productId);
  if (!plan || plan.id === "free") {
    throw new HttpError(400, "UNKNOWN_PRODUCT", `Unknown billing product: ${productId}`);
  }
  if (!purchaseToken || typeof purchaseToken !== "string" || purchaseToken.length < 8) {
    throw new HttpError(400, "INVALID_PURCHASE_TOKEN", "A valid purchaseToken is required");
  }

  let verified;
  let provider;

  if (config.billingMode === "sandbox") {
    const now = new Date();
    const end = new Date(now);
    if (plan.id === "pro_trial_7d") end.setUTCDate(end.getUTCDate() + 7);
    else if (plan.id === "pro_monthly") end.setUTCMonth(end.getUTCMonth() + 1);
    else if (plan.id === "pro_yearly") end.setUTCFullYear(end.getUTCFullYear() + 1);
    verified = {
      status: plan.trialDays > 0 ? "trialing" : "active",
      orderId: `GPA.SANDBOX-${Date.now()}`,
      periodStart: now.toISOString(),
      periodEnd: plan.id === "pro_lifetime" ? null : end.toISOString(),
      autoRenew: plan.type === "subscription",
      raw: { sandbox: true, productId: plan.playProductId },
    };
    provider = "google_play_sandbox";
  } else {
    verified = await verifyWithGooglePlayApi({
      packageName: packageName || config.playPackageName,
      productId: plan.playProductId,
      purchaseToken,
      type: plan.type,
    });
    provider = "google_play";
  }

  const nowIso = new Date().toISOString();
  const tokenHash = sha256(purchaseToken);

  db.prepare(
    `INSERT INTO subscriptions
      (id, user_id, plan_id, status, provider, purchase_token_hash, order_id, current_period_start, current_period_end, auto_renew, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
     ON CONFLICT(user_id) DO UPDATE SET
      plan_id = excluded.plan_id,
      status = excluded.status,
      provider = excluded.provider,
      purchase_token_hash = excluded.purchase_token_hash,
      order_id = excluded.order_id,
      current_period_start = excluded.current_period_start,
      current_period_end = excluded.current_period_end,
      auto_renew = excluded.auto_renew,
      updated_at = excluded.updated_at`
  ).run(
    uid("sub"),
    userId,
    plan.id,
    verified.status,
    provider,
    tokenHash,
    verified.orderId,
    verified.periodStart,
    verified.periodEnd,
    verified.autoRenew ? 1 : 0,
    nowIso
  );

  db.prepare(
    `INSERT INTO purchase_events (id, user_id, provider, event_type, product_id, order_id, payload_json, created_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?)`
  ).run(
    uid("pe"),
    userId,
    provider,
    "PURCHASE_VERIFIED",
    plan.playProductId,
    verified.orderId,
    JSON.stringify(verified.raw),
    nowIso
  );

  return {
    verified: true,
    sandbox: provider === "google_play_sandbox",
    entitlements: getEntitlements(db, userId),
  };
}

export function processRtdnNotification(db, body) {
  // Supports Cloud Pub/Sub push wrapper: { message: { data: base64 } }
  let decoded = body;
  if (body?.message?.data && typeof body.message.data === "string") {
    try {
      decoded = JSON.parse(Buffer.from(body.message.data, "base64").toString("utf8"));
    } catch {
      throw new HttpError(400, "INVALID_RTDN_PAYLOAD", "Could not decode Pub/Sub message data");
    }
  }

  const subNotif = decoded?.subscriptionNotification;
  const oneTimeNotif = decoded?.oneTimeProductNotification;
  const notif = subNotif || oneTimeNotif;
  const nowIso = new Date().toISOString();

  if (!notif || !notif.purchaseToken) {
    db.prepare(
      `INSERT INTO purchase_events (id, user_id, provider, event_type, product_id, order_id, payload_json, created_at)
       VALUES (?, NULL, 'google_play', 'TEST_OR_UNKNOWN', NULL, NULL, ?, ?)`
    ).run(uid("pe"), JSON.stringify(decoded || {}), nowIso);
    return { handled: true, action: "logged" };
  }

  const tokenHash = sha256(notif.purchaseToken);
  const existing = db
    .prepare(`SELECT * FROM subscriptions WHERE purchase_token_hash = ?`)
    .get(tokenHash);

  // Google Play notificationType codes:
  // 1=RECOVERED, 2=RENEWED, 3=CANCELED, 4=PURCHASED, 6=IN_GRACE_PERIOD,
  // 7=RESTARTED, 12=REVOKED, 13=EXPIRED
  const typeToStatus = {
    1: { status: "active", autoRenew: 1 },
    2: { status: "active", autoRenew: 1 },
    3: { status: "canceled", autoRenew: 0 },
    4: { status: "active", autoRenew: 1 },
    6: { status: "grace_period", autoRenew: 1 },
    7: { status: "active", autoRenew: 1 },
    12: { status: "revoked", autoRenew: 0 },
    13: { status: "expired", autoRenew: 0 },
  };
  const mapping = typeToStatus[notif.notificationType];

  if (existing && mapping) {
    let nextEnd = existing.current_period_end;
    if (notif.notificationType === 2) {
      const base = existing.current_period_end ? new Date(existing.current_period_end) : new Date();
      if (existing.plan_id === "pro_yearly") base.setUTCFullYear(base.getUTCFullYear() + 1);
      else base.setUTCMonth(base.getUTCMonth() + 1);
      nextEnd = base.toISOString();
    }
    db.prepare(
      `UPDATE subscriptions
       SET status = ?, auto_renew = ?, current_period_end = ?, updated_at = ?
       WHERE id = ?`
    ).run(mapping.status, mapping.autoRenew, nextEnd, nowIso, existing.id);
  }

  db.prepare(
    `INSERT INTO purchase_events (id, user_id, provider, event_type, product_id, order_id, payload_json, created_at)
     VALUES (?, ?, 'google_play', ?, ?, ?, ?, ?)`
  ).run(
    uid("pe"),
    existing?.user_id || null,
    `RTDN_${notif.notificationType}`,
    notif.subscriptionId || notif.sku || null,
    existing?.order_id || null,
    JSON.stringify(decoded),
    nowIso
  );

  return { handled: true, matchedUser: Boolean(existing), notificationType: notif.notificationType };
}

export function cancelSubscriptionForUser(db, userId) {
  const existing = db.prepare(`SELECT * FROM subscriptions WHERE user_id = ?`).get(userId);
  if (!existing || existing.plan_id === "free") {
    return getEntitlements(db, userId);
  }
  const nowIso = new Date().toISOString();
  db.prepare(
    `UPDATE subscriptions SET status = 'canceled', auto_renew = 0, updated_at = ? WHERE user_id = ?`
  ).run(nowIso, userId);
  db.prepare(
    `INSERT INTO purchase_events (id, user_id, provider, event_type, product_id, order_id, payload_json, created_at)
     VALUES (?, ?, ?, 'USER_CANCELED', ?, ?, ?, ?)`
  ).run(uid("pe"), userId, existing.provider, existing.plan_id, existing.order_id, "{}", nowIso);
  return getEntitlements(db, userId);
}
