# BluMark — Phase 0.2 repository and production readiness audit

Audit date: 2026-12-12 (Asia/Kolkata). Repository: `C:\KaranYadav\BluMark`; branch `main`; commit `99385b9ece8edfd7f3697bf5ab9729071308fe86`. Git status was clean at inspection. This is a targeted static audit, not a complete line-by-line review or a penetration test; findings are a lower bound.

## Executive summary

**Verdict: not demonstrated production-ready.** Four confirmed P1 issues and two confirmed P2 issues were identified; no confirmed P0 or P3 issue is asserted. Release is blocked on safe Android signing, isolation of development/test traffic, and credible security and financial verification. A P1 issue is a release blocker for the affected release path; P0 means confirmed critical release blocker. No claim is made that a production exploit occurred.

## Repository and architecture

The tracked tree contains 676 files: Express/Prisma backend, React/Vite admin, Flutter student and teacher entrypoints with Android native BLE code, Prisma migrations, and documentation. Root ignore rules exclude env files, node_modules, logs and common outputs; `.idea` project files are tracked. Backend has module routes, controllers, services and repositories, with exceptions such as direct transactions in `backend/src/modules/admin/timetable/timetable.routes.js:83`. JWT signing and verification use `jose` (`backend/src/config/jwt.js:2`), so the described Supabase Auth integration is not established by this review; Supabase may still host PostgreSQL. Production behavior must be established from deployment configuration. App middleware adds Helmet, CORS, request IDs, rate limits and HTTPS enforcement (`backend/src/app.js:24`); shutdown closes the server and database (`backend/src/server.js:24`). Student, teacher and admin base routes apply authentication and role gates (`backend/src/modules/students/student.routes.js:24`, `backend/src/modules/teachers/teacher.routes.js:53`, `backend/src/modules/admin/admin.routes.js:27`). These controls do not prove object or tenant isolation.

Dependency manifests and locks exist for both Node applications and Flutter. No network vulnerability scan, installed dependency integrity review, comprehensive unused dependency analysis, circular-dependency analysis, or comprehensive duplicate-code analysis was performed. Current tracked and historical filenames were searched for environment and key file names: only `.env.example` names appeared, which does not exclude credentials in source, other filenames, blobs, or history. No secret values are included here. IDE metadata and commented debug URLs are cleanup candidates, not proof of a production defect.

## Confirmed findings

### BM-01 — P1: Android release uses debug signing
- **Evidence:** `mobile/android/app/build.gradle.kts:47`–`50` configures the release build with `signingConfigs.getByName("debug")`.
- **Explanation / impact:** Release artifacts built using this configuration are signed with a debug key, unsuitable for trustworthy distribution and application update identity. Whether any deployed artifact used this config is unknown.
- **Fix:** Provision a protected, dedicated release signing key and configure release builds to fail if unavailable; establish key custody and rotation.
- **Verify:** Inspect a release artifact's certificate with Android signing tools and compare with the authorized certificate; verify update installation and protect the key.

### BM-02 — P1: Mobile defaults to production, including release builds
- **Evidence:** `mobile/lib/core/config/app_config.dart:7`–`20` returns the production URL unconditionally in release mode, before the build-time override; debug paths default to it as well.
- **Explanation / impact:** Debug and release acceptance testing can reach real data unless explicitly overridden in non-release mode; an isolated release-mode build cannot select staging through the supplied override. Data changes or emails could affect real users.
- **Fix:** Require explicit environment-specific API configuration, reject unsafe defaults for nonproduction, and support isolated release-mode staging builds.
- **Verify:** Build both flavors in debug and release against staging; confirm requests never reach production and missing configuration fails safely.

### BM-03 — P1: No tracked backend automated test suite
- **Evidence:** `backend/package.json:9` invokes Vitest; `git ls-files` contains no backend test/spec files. An iOS `mobile/ios/RunnerTests/RunnerTests.swift` exists; its behavior was not assessed. `docs/TEST-CHECKLIST.md` is a manual checklist.
- **Explanation / impact:** There is no tracked automated evidence for tenant isolation, object authorization, BLE replay, synchronization, payments, concurrency or regressions at this commit. The presence of Vitest/Supertest dependencies is not evidence of coverage.
- **Fix:** Restore or implement isolated unit/API/integration suites, prioritizing security boundaries and financial and attendance invariants.
- **Verify:** Run against an explicitly disposable database and mocked external services; exercise cross-tenant and cross-role denial, duplicate/retry and concurrent writes. Do not point tests at production.

### BM-04 — P1: Temporary passwords sent in email
- **Evidence:** `backend/src/config/email.js:144`, `:158`, `:182`; calls in `backend/src/modules/auth/auth.service.js:394` and `:449`.
- **Explanation / impact:** Provisioning and credential reset emails contain reusable temporary passwords in message bodies, exposing them to mailbox access, forwarding and retention until changed. Forced change is present in `backend/src/middleware/authenticate.js:22`, but does not protect the initial credential.
- **Fix:** Use a short-lived single-use activation/reset link with server-side expiry and replay protection; avoid sending passwords.
- **Verify:** Inspect test messages and logs for credentials, redeem link once, and verify expiry, reuse rejection and revocation.

### BM-05 — P2: Production proxy configuration validation disabled
- **Evidence:** `backend/src/server.js:11`–`13` comments out the production validation; `backend/src/app.js:24` defaults trusted proxy hops to zero and `:32` enforces `req.secure`.
- **Explanation / impact:** A deployment behind TLS termination with absent/incorrect proxy configuration may reject valid requests; an overly permissive proxy trust setting could instead let untrusted forwarded headers influence request security and client IP. Actual Render configuration was not inspected.
- **Fix:** Validate the precise trusted proxy topology at startup and document deployment values; enforce only trusted forwarding paths.
- **Verify:** In an isolated deployment, test TLS termination, direct requests and spoofed forwarded headers, plus rate-limit client IP attribution.

### BM-06 — P2: Production email configuration check disabled at startup
- **Evidence:** `backend/src/server.js:5` and `:10` comment out `assertEmailConfigured`; email delivery is needed by `backend/src/modules/auth/auth.service.js:250` and `:394`.
- **Explanation / impact:** A misconfigured deployment can start successfully and fail provisioning, activation or recovery later. This is a configuration validation gap; no actual mail outage was verified.
- **Fix:** Validate required mail and frontend link configuration at startup or in deployment readiness checks without logging credentials.
- **Verify:** Start an isolated instance with missing and valid test-only email configuration, and exercise activation, reset and delivery failure behavior.

## Database assessment

Prisma schema and migration directory exist. Attendance records have a session/student unique constraint (`backend/prisma/schema.prisma:456`). Fee payment has tenant-scoped idempotency and receipt uniqueness (`:763`–`764`), while fees service uses serializable transactions with bounded retry (`backend/src/modules/fees/fee.service.js:61`); many relationships use tenant-qualified keys and fee deletion restrictions. These are useful controls, not proof that all operations maintain integrity. Explicit cascade relationships occur (`backend/prisma/schema.prisma:99`, `:546`), and deletion effects need business review. Representative SQL uses Prisma tagged raw queries (`backend/src/modules/fees/fee.service.js:330`); this is not a complete SQL injection assessment. Migration application, schema drift, FK enforcement, indexing plans and the actual production database were not checked. No migrations or database writes were run.

## Functionality and integration status

Source exists for authentication, institution administration, student/teacher management, departments, classes/subjects, timetable, device management, verified BLE attendance, offline recovery, corrections, materials, notifications, fees, reports and audit logging. Existence does not establish end-to-end operation: **all remain unverified at runtime**. Admin parents page is explicitly unavailable (`admin/src/pages/parents/ParentsPage.jsx:1`); determine whether this is in release scope. Fees routes are mounted under role-specific routes (`backend/src/modules/admin/admin.routes.js:32`, `backend/src/modules/students/student.routes.js:26`); Flutter and React contain fee clients and screens, but request/response compatibility, loading, empty and error states and actual receipts were not comprehensively checked. Android BLE native code exists; permissions, device binding, GATT crypto, replay resistance, offline synchronization and location claims require real-device and adversarial tests. S3 authorization, presigned URL scope, bucket policies and expiry require configuration and integration review.

## Tests and limitations

No tests were executed: isolation and service endpoints were not established, and mobile defaults to production. No production services, deployment settings, secrets, S3 policies or database were accessed. Coverage is unknown. Dependency advisories, full Git-history content secret scanning, detailed endpoint-by-endpoint authorization, frontend contract review, financial calculation proofs, complete migrations comparison and full repository review remain outstanding. A filename-only history search cannot rule out exposed secrets. The six findings are confirmed source observations; possible consequences and deployment states are clearly conditional. Further defects may exist.

## Manual verification and remediation order

1. Correct BM-01 and BM-02 before distribution or testing; use isolated staging and signing controls.
2. Replace emailed passwords (BM-04), then execute two-institution, cross-role and object-ID substitution tests for every student, teacher, admin, fee, material, report and attendance endpoint; include token expiry, logout and revoked device cases.
3. Establish BM-03 coverage on disposable infrastructure: race duplicate payments, reversals, allocations, retry keys, attendance, correction decisions and offline replay; reconcile ledger balances and audit records.
4. Verify BLE on real student and teacher devices: permissions denied/revoked, wrong institution/class/device, copied credentials, replay, location manipulation, disconnect/reconnect and offline retries.
5. Verify all admin and mobile workflows, API contracts, loading/error/empty states, S3 upload/download permissions, email links, report exports and application lifecycle in staging. Test iOS separately if supported.
6. Address BM-05/BM-06 and inspect Render TLS/proxy, rate limits, CORS, deployment environment, S3 access, log redaction, database backup/restore and migration status. Run dependency advisory and secret history scans without exposing values; investigate findings privately.
7. Review deletion cascades, all tenant-qualified relationships, schema drift, indexing, dependency use and circular imports before scheduling lower-priority debt work.

## Phase 0 readiness checklist

- [x] Commit, branch and clean working status recorded.
- [x] Static review identified concrete issues and safeguards, with limitations.
- [ ] All source and historical secrets comprehensively reviewed; dependency advisories checked.
- [ ] Isolated automated security, authorization, finance and concurrency tests pass.
- [ ] Staging migration, backup/restore and production configuration verified.
- [ ] Android signing and environment isolation fixed and validated.
- [ ] Role-based frontend, real-device BLE, offline recovery, S3 and email flows manually verified.
- [ ] All release-blocking findings remediated and independently retested.
