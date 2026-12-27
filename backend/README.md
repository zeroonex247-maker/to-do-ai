# To-Do AI — Backend API

Zero-dependency **Node.js 22** REST API backed by SQLite (`node:sqlite` in WAL mode) powering the To-Do AI Android app (`com.todoai.app`).

## Quick Start

```bash
cp .env.example .env
npm test        # Run all 6 end-to-end integration tests
npm start       # Start API on http://0.0.0.0:4000
```

## Docker Deployment (Cloud Run / Railway / Render / VPS)

```bash
docker compose up --build -d
```

## API Endpoints

- **Health:** `GET /health`
- **Auth:** `POST /api/auth/register`, `POST /api/auth/login`, `POST /api/auth/google`, `POST /api/auth/refresh`, `POST /api/auth/logout`, `GET / PATCH / DELETE /api/me`
- **Lists & Tasks:** `GET / POST /api/lists`, `PATCH / DELETE /api/lists/:id`, `GET / POST /api/tasks`, `PATCH / DELETE /api/tasks/:id`, `POST /api/tasks/reorder`
- **Offline-First Sync:** `POST /api/sync`
- **Consistency & Focus:** `GET /api/consistency/summary`, `POST /api/consistency/freeze`, `POST /api/focus/complete`
- **Habits:** `GET / POST /api/habits`, `POST /api/habits/:id/toggle`, `DELETE /api/habits/:id`
- **Billing (Google Play):** `GET /api/billing/plans`, `GET /api/billing/entitlements`, `POST /api/billing/verify`, `POST /api/billing/cancel`, `POST /api/billing/rtdn`
- **Backup:** `GET /api/export`

## Production Notes
- Set `NODE_ENV=production`, a strong `JWT_ACCESS_SECRET`, `BILLING_MODE=production`, `GOOGLE_CLIENT_ID`, `GOOGLE_PLAY_SERVICE_ACCOUNT_PATH`, and `RTDN_WEBHOOK_SECRET`.
- For multi-instance horizontal scaling, swap `src/db/database.js` to PostgreSQL / Cloud SQL.
