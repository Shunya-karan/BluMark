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

Open the backend's HTTPS `/api/health/db` endpoint and confirm its response, then sign in from the deployed admin site and open an authenticated page. A `GET /` 404 can simply mean the backend has no root route; it is not proof that its API is down.

If a browser reports a network error, inspect the failed request URL and status in developer tools and check the backend logs. Do not copy passwords, cookies, tokens, or personal information into documentation.

Password-reset emails use the first `FRONTEND_URL` origin and open the public `/auth/reset-password` page. Deploy the frontend, ensure its rewrite is configured, and test a reset link on a phone. `FRONTEND_URL` is also used for CORS; review both uses before changing it.
