# Pre-Deployment Release Checklist — To-Do AI (`com.todoai.app`)

> **Nothing has been deployed yet.** Review the app, backend, and assets first, then walk through these steps to publish safely to Google Play.

## 1. Deploy the Backend API (HTTPS Required)
- [ ] Host `backend/` on **Google Cloud Run**, Railway, Render, or a Docker VPS using `backend/Dockerfile`.
- [ ] Set strong environment variables (from `backend/.env.example`):
  - `NODE_ENV=production`
  - `JWT_ACCESS_SECRET` (random 64-char hex)
  - `BILLING_MODE=production`
  - `GOOGLE_PLAY_PACKAGE_NAME=com.todoai.app`
  - `GOOGLE_CLIENT_ID` (from Google Cloud Console OAuth Android + Web client)
  - `GOOGLE_PLAY_SERVICE_ACCOUNT_PATH` (Play Developer API JSON key)
  - `RTDN_WEBHOOK_SECRET` (random secret for Pub/Sub webhook header)
- [ ] Note your production HTTPS URL (e.g., `https://api.todoai.app`) and update the default `baseUrl` in `mobile/lib/services/api_client.dart`.
- [ ] Verify `GET https://api.todoai.app/health` returns `{"status":"ok","billingMode":"production"}`.

## 2. Create Upload Keystore & Signing Config
Run locally (keep the `.jks` file backed up safely, **never** commit it to Git):
```bash
keytool -genkey -v -keystore ~/upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
Copy `mobile/android/key.properties.example` → `mobile/android/key.properties` and fill in your passwords and path.

## 3. Configure Google Play Console
- [ ] Register / sign in to [Google Play Console](https://play.google.com/console) (\$25 one-time developer registration fee).
- [ ] Create app: **To-Do AI: Tasks & Streaks** (`com.todoai.app`).
- [ ] Under **Monetize → Products → Subscriptions**, create:
  - `todoai_pro_monthly` (₹49/month)
  - `todoai_pro_yearly` (₹449/year)
- [ ] Under **Monetize → Products → In-app products**, create:
  - `todoai_pro_trial_7d` (₹50 one-time 7-day intro pass)
  - `todoai_pro_lifetime` (₹1,499 one-time)
- [ ] Under **Monetization setup → Real-time developer notifications**, connect a Cloud Pub/Sub push subscription pointing to `https://api.todoai.app/api/billing/rtdn` with header `X-RTDN-Secret`.
- [ ] Host `play_store/PRIVACY_POLICY.md` at a public URL (e.g. GitHub Pages) and paste into **App content → Privacy policy**.
- [ ] Fill out **App content → Data safety** using `play_store/DATA_SAFETY.md`.
- [ ] Upload `play_store/assets/app_icon_512x512.png`, `play_store/assets/feature_graphic_1024x500.png`, and phone screenshots (2–8 screenshots).

## 4. Build Signed Release App Bundle (`.aab`)
Run from `mobile/`:
```bash
flutter build appbundle --release
```
Output: `mobile/build/app/outputs/bundle/release/app-release.aab`

## 5. Staged Rollout
- [ ] Upload `.aab` to **Internal testing** track first.
- [ ] Add license testers to verify UPI/card/Play Billing sandbox purchases + RTDN renewals.
- [ ] Promote to **Closed testing** (14 days / 12 testers if new personal Play Developer account).
- [ ] Promote to **Production** at 20% rollout, monitor crashes in Play Vitals, then 100%.
