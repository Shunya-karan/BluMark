# BluMark Admin

Standalone React/Vite administration portal for the BluMark API.

## Run locally

1. Copy `.env.example` to `.env` and set `VITE_API_BASE_URL` to the BluMark API base, for example `http://localhost:5000/api/v1`.
2. In `backend/.env`, include the Vite development origin in `FRONTEND_URL`, for example `http://localhost:5173`.
3. Run `npm run dev` from this folder.

Use an existing `INSTITUTION_ADMIN` account. The portal never uses mock data: pages only perform operations exposed by the backend. Pages for parents, courses, admin attendance records, timetable, reports, and system settings explain their required backend contracts until those APIs are implemented.

## Admin browser sessions

Run the updated backend and admin together. In Vite development, requests to
`/api/v1` are proxied to the origin in `VITE_API_BASE_URL` (default
`http://localhost:5000`). Use the precise admin and API configuration for your
environment. Production can serve `/api/v1` through an HTTPS reverse proxy on
the admin origin, or set `VITE_API_BASE_URL` to an HTTPS API on the same site.

If deploying the admin and API on separate sites, set the exact trusted admin
HTTPS origin in the API's `FRONTEND_URL` and opt in with
`AUTH_COOKIE_CROSS_SITE=true`. This configuration depends on browser policy
allowing the API's cookies. Same-site deployment is the default.
