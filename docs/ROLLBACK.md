# Rollback

Before a risky change, record the current commit, the changed files, deployment revision, and any database migrations. Inspect the diff and preserve unrelated work.

For a code-only deployment problem, review the deployment platform's rollback option or prepare a targeted revert of the relevant commit. Check authentication, email, and attendance after reverting.

Database changes need a separate, tested recovery plan and verified backup. A code rollback does not automatically reverse data changes. Do not restore, delete, or migrate production data without explicit approval.

For the fees release, rehearse the existing migration chain and the additive fee ledger migration on disposable PostgreSQL. Check a restore from the intended pre-deployment backup. After an authorized deploy, verify readiness, Admin payments and Student receipts.

If the code must be rolled back, keep the fee tables so posted transactions remain available for reconciliation. Revert the application deployment to a compatible revision. Removing fee tables or restoring a snapshot over recorded payments requires a separate recovery plan and explicit authorization.
