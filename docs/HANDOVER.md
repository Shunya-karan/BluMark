# Handover

The Student UI now uses a role-specific theme and retains the existing API,
authentication, and BLE paths. See [Student interface](STUDENT-UI.md) for the
colour mapping, navigation, and device verification checklist.

Last updated: 2026-12-05.

- The user reported that Gmail email delivery started working after configuring Google OAuth.
- A styled credential email was added locally; inbox rendering and deployed version should be verified.
- Resend handling was adjusted for accounts affected by an earlier temporary-password flag issue. End-to-end verification is still needed.
- The current resend process changes the password before confirming email delivery.
- The user reported that access worked after resolving the Render HTTPS error. The diagnosed configuration was `TRUST_PROXY_HOPS=1` on the backend; confirm the deployed setting and test login when troubleshooting.
- The admin frontend has been hosted on Render. Confirm its current exact origin before configuring backend CORS.
- The admin light-theme default was changed locally; verify the deployed version and note that a saved browser preference takes precedence.
- The admin login has a desktop introduction panel and a responsive sign-in form. `logo.png` is the square mark with a background; `logo2.png` is the transparent wordmark. Verify the layout in light and dark themes after deployment.
- The admin authenticated-route loading screen uses `admin/src/components/common/AppLoading.jsx`; verify its appearance and screen-reader status in both themes after deployment.
- A public password-reset page was added at `/auth/reset-password`; deploy it and test the complete email-to-phone flow, including invalid and expired links.
- Next: test account provisioning, first-login password change, resend failure recovery, and the BLE attendance flow on real devices.

Confirm the deployed Render revision and local Git state before treating any change as released.
