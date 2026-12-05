# Project constraints

- Preserve institution isolation, authorization, existing API contracts, and secure authentication.
- Keep the React admin website separate from the Flutter apps.
- Do not change Flutter or BLE logic for unrelated admin work.
- Never commit secrets, private keys, production database URLs, refresh tokens, or personal data.
- Do not run production database migrations without the user's approval or push changes automatically.
- Preserve existing work and review the diff before committing.
- Explain non-obvious logic and meaningful decisions; document verification and remaining uncertainties.
