# Release hardening and fees

This page records the local implementation and the work still required from the release specification. The starting checkout was a clean `main` at `1ce12e4` and matched the local `origin/main` reference. The public GitHub main tree was available for inspection. The shell could not fetch the remote reference to verify its current SHA.

## Implemented

- Individual student attendance reports now require a selected student in both preview and download. The existing assignment ownership and enrollment checks still apply.
- The API exposes separate liveness, connectivity, and application-schema readiness checks. Readiness returns a generic 503 for an unavailable database or missing attendance or fees schema. The connectivity check remains useful even when migrations are pending.
- The repository excludes generated Admin bundles and IDE cache/library metadata. Render still builds the Admin website from the source and publishes the resulting `dist` folder.
- The initial GitHub Actions workflow runs backend tests and checks a fresh migration against a disposable PostgreSQL service. It also builds the Admin site and runs Flutter analysis, tests, and debug build steps for both APK flavors.

## Audit and implementation order

| Area | Current behavior and next work |
| --- | --- |
| Migration management | The baseline had eight migrations. The fees ledger adds one migration. Review the configured runtime and migration URLs together, then validate the chain and existing-record compatibility on disposable PostgreSQL. Use readiness after deploying to staging. See [Render](RENDER.md) for the migration and rollback sequence. |
| BLE and recovery | Verified BLE remains opt-in. The existing account-scoped encrypted SQLite queue distinguishes local evidence from server confirmation. First-time proofs still need an active session and the 30-second freshness window. Previously committed receipts can reconcile after expiry subject to authorization. The current client separates late evidence that requires review from rejected evidence. Native logs no longer include the session code. A dedicated authorized review workflow, trusted delayed acceptance design, and Android device testing are outstanding. See [Verified BLE](issues/VERIFIED-BLE-V2.md). |
| Attendance reports | The existing report API scopes assignments to the teacher and institution. Reports use UTC. Institution-local boundaries, complete historical roster coverage, Unicode PDF fonts, and larger workload profiling are still required. |
| Fees data model | The ledger migration adds tenant-scoped relationships, captured assignment snapshots, and integer monetary fields. It has been validated as a Prisma schema, with PostgreSQL application and transaction verification still to run. |
| Fees write path | Admin workflows cover publishing, assignments, adjustments, payment recording, cheque clearance, and reversals. The CI integration script checks concurrent assignment and payment behavior on disposable PostgreSQL. |
| Fees read path | Admin metrics, collections exports, Student views, authorized PDFs and manual reminders are implemented. See [Fees management](FEES.md) for the details that remain. |

No production migration or deployment was performed. Both local debug APK attempts reached Gradle settings initialization and failed before Kotlin compilation, with the same failure under an explicit JDK 17 invocation. Physical BLE testing and an independent review of the custom secure channel remain rollout prerequisites.

## Local verification

| Check | Result |
| --- | --- |
| Backend baseline | 262 tests passed. |
| Backend after implementation | 288 tests passed. That includes authenticated-route prerequisites, fee calculations, PDF output and BLE proof checks. |
| Prisma | Schema validation and client generation succeeded. Deploying the migration chain and running the fees concurrency script on isolated PostgreSQL remain outstanding. |
| Admin | The production build and the new Fees page's Prettier check succeeded. |
| Flutter | The 54-test suite passed, then the additional compact My Fees widget test passed in both themes. Analysis reported six existing informational lints. |
| Android APKs | Both debug flavor builds failed at the Flutter plugin-loader settings step. Gradle reported that the Flutter SDK plugin directory was not writable or usable. JDK and Gradle diagnostics did not reach Kotlin compilation. |
| Financial files | Rendered the sample receipt and collections PDFs and reopened the sample XLSX to reconcile the totals. |
| External verification | The GitHub Actions workflow is prepared locally. GitHub Actions, physical Android BLE and deployed Admin/Student workflows were not run. |

Before enabling verified BLE, exercise an Android version and manufacturer matrix that covers permissions, advertiser startup and teardown, discovery, reconnection and interrupted synchronization. Record the observed radio behavior separately from the server-confirmed attendance result.
