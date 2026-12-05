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
