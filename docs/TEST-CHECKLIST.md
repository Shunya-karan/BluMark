# Test checklist

Run only checks appropriate to the change. These commands are documented by the repository; they have not been run as part of creating these notes.

- Backend: from `backend/`, run `npm test`.
- Admin production build: from `admin/`, run `npm run build`.
- Flutter static analysis: from `mobile/`, run `flutter analyze`.
- Credential emails: in a safe test environment, create an account, inspect delivery, sign in, and change the temporary password.
- Resend: check successful delivery and failure behavior; do not repeatedly reset real accounts while diagnosing.
- BLE: use two authorized test phones; verify registration, nearby check-in, teacher save, and the stored attendance record.
- Authorization: verify another institution's records cannot be accessed.
- Render: open the backend `/api/health/db` over HTTPS, then test admin login and authenticated requests from the actual hosted frontend origin.

Never run the repository seed script against a database with data you need: the README warns it deletes existing application data. Do not apply production migrations without approval.
