# Code flows

## Resending a temporary password

1. An administrator uses the action in `admin/src/components/common/PeoplePage.jsx`.
2. `admin/src/services/authService.js` calls the backend resend endpoint.
3. `backend/src/modules/auth/auth.routes.js` routes the request to the authentication controller.
4. `auth.service.js` checks the administrator and account, creates a new temporary password, and calls `rotateTemporaryPassword` in `auth.repository.js`.
5. The repository stores a password hash and requires a password change. The original password cannot be recovered from that hash.
6. `backend/src/config/email.js` exchanges the configured refresh token for an access token and sends the email via Gmail's HTTPS API.

Important: the password is rotated before email delivery. If delivery fails, the previous password is no longer valid. Improving this flow requires careful handling of concurrency and delivery failures.

Other flows, including BLE and account creation, should be documented after tracing their actual implementations.

## Password reset

The backend emails a one-time link to `/auth/reset-password?token=...` on the first `FRONTEND_URL` origin. `admin/src/pages/auth/ResetPasswordPage.jsx` accepts the token and posts it with the new password to the existing `/auth/reset-password` API. The backend validates and consumes the token. Students and teachers return to their app to sign in. The deployed flow and expiry behavior still require end-to-end testing.

## Teacher navigation

The Teacher bottom bar keeps Home, Classes, Attendance and Timetable as tabs. Menu opens a scrollable drawer on the right with a profile summary, workspace, attendance, teaching resources, and account and support links. Use the existing list and overview screens to reach class, student, session, and material details that require a selection. The drawer uses the signed-in teacher's initials and available profile details alongside the BluMark logo.

## Student navigation

The Student bottom bar keeps Home, Attendance, Scan and Timetable. Menu opens a scrollable right-side drawer with academic, attendance, and account links. View profile opens the existing Profile tab. Scan and the drawer shortcut share the same Nearby Sessions screen, and the dashboard avatar still opens Profile. Both mobile flavors use a padded logo tile in their navigation drawers.
