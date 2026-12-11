# Render deployment and troubleshooting

The admin website is a Render Static Site built from `admin/`; the backend is a separate web service. Check the actual deployed service URLs and revisions before making changes.

## Admin build

- Root directory: `admin`
- Build command: `npm ci && npm run build`
- Publish directory: `dist`
- Set `VITE_API_BASE_URL` to the deployed backend API base URL ending in `/api/v1`. Vite embeds this value at build time, so redeploy after changing it.
- Configure a static-site rewrite from `/*` to `/index.html` so React routes work when opened directly.

## Backend settings

- `FRONTEND_URL` contains the allowed frontend origins as comma-separated URLs. Production code requires HTTPS origins without paths or trailing slashes. Use the exact deployed site origin; do not include localhost HTTP URLs in production.
- `TRUST_PROXY_HOPS=1` was recommended for the Render deployment so Express can recognize HTTPS forwarded by Render's proxy. The user reported that the service worked after troubleshooting; check the deployed configuration if the issue returns. Reassess the trusted hop count if the proxy topology changes.
- `AUTH_COOKIE_CROSS_SITE=true` configures cross-site authentication cookies in production when needed for the separate frontend and backend origins. Test browser cookie behavior and sign-in after changes.
- Never commit actual database URLs, OAuth secrets, refresh tokens, or other credentials.

## Checks

Use `/api/health/live` to check that the API process responds, `/api/health/db` to check PostgreSQL connectivity, and `/api/health/ready` to verify the required attendance and fees schema objects are reachable. A readiness 503 with a successful connectivity check warrants checking migration status against the deployed revision. After the checks pass, sign in from the deployed Admin site and open an authenticated page. A `GET /` 404 can simply mean the backend has no root route; it is not proof that its API is down.

If a browser reports a network error, inspect the failed request URL and status in developer tools and check the backend logs. Do not copy passwords, cookies, tokens, or personal information into documentation.

Password-reset emails use the first `FRONTEND_URL` origin and open the public `/auth/reset-password` page. Deploy the frontend, ensure its rewrite is configured, and test a reset link on a phone. `FRONTEND_URL` is also used for CORS; review both uses before changing it.

## Prisma P2022 on deployed API routes

P2022 means a query referenced a column missing from the database it reached. The attendance insights release requires migration 20261210170000_student_attendance_insights. The correction request release additionally requires 20261211170000_attendance_correction_requests. Missing timetable classification or notification request-link columns can break existing dashboard, attendance, timetable and inbox reads. The readiness route checks those required schema objects without returning database details. It also checks the fees ledger tables introduced in `20261211190000_fee_ledger_foundation`.

Run the following from the backend directory of the deployed revision, in an authorized environment with the production connection already configured:

    npx prisma migrate status --config prisma7.config.ts

The Prisma CLI prefers DIRECT_URL. The running API uses DATABASE_URL. Verify both point to the same Supabase project, database and schema before applying any changes. Review and verify a database backup and rehearse deployment on disposable PostgreSQL. If production migration status reports pending migrations and their application is approved, use:

    npx prisma migrate deploy --config prisma7.config.ts

If status already reports everything applied or reports a failed migration, investigate the connection and migration history before making schema changes. Regenerating Prisma Client alone cannot add missing columns. If the schema change must wait and the service is failing, an operator can roll back the backend to its last healthy schema-compatible deploy. After recovery, verify the authenticated dashboard, attendance summary and history, timetable, and notification inbox.
