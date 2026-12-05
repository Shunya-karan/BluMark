# Rollback

Before a risky change, record the current commit, the changed files, deployment revision, and any database migrations. Inspect the diff and preserve unrelated work.

For a code-only deployment problem, review the deployment platform's rollback option or prepare a targeted revert of the relevant commit. Check authentication, email, and attendance after reverting.

Database changes need a separate, tested recovery plan and verified backup. A code rollback does not automatically reverse data changes. Do not restore, delete, or migrate production data without explicit approval.
