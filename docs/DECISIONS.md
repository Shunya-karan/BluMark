# Decisions

## Gmail API for email

The project uses Gmail's HTTPS API because the Render free web service blocks common outbound SMTP ports. Nodemailer constructs the email message; delivery uses HTTPS. OAuth credentials must stay on the backend.

Gmail testing-mode refresh tokens can expire. Production reliability and Google verification requirements remain to be assessed.

## Temporary passwords

Passwords are stored as hashes, which cannot be decrypted. Resending generates a new temporary password and requires the user to change it. The current order can invalidate the previous password even when delivery fails; see `issues/CREDENTIAL-EMAIL.md`.

Historical reasoning and model versions for earlier changes were not verified; do not infer them from this document.

## Admin login branding

The sign-in page pairs a product introduction with the login form on desktop and stacks them on small screens. The square `logo.png` includes a light background; `logo2.png` includes the wordmark on transparency and is suited to light surfaces. Choose assets based on the surrounding surface and contrast.
