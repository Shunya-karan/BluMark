# Handover

Last updated: 2026-12-05.

- The user reported that Gmail email delivery started working after configuring Google OAuth.
- A styled credential email was added locally; inbox rendering and deployed version should be verified.
- Resend handling was adjusted for accounts affected by an earlier temporary-password flag issue. End-to-end verification is still needed.
- The current resend process changes the password before confirming email delivery.
- Next: test account provisioning, first-login password change, resend failure recovery, and the BLE attendance flow on real devices.

Confirm the deployed Render revision and local Git state before treating any change as released.
