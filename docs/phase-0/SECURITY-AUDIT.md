# Security audit — preliminary follow-up

Date: 2026-12-13. Baseline: 99385b9ece8edfd7f3697bf5ab9729071308fe86. This is a limited source review, not the requested complete endpoint-by-endpoint audit. No hosted systems were contacted. BM-01 through BM-06 are documented in REPOSITORY-AUDIT.md; BM-01 and BM-02 are deferred by project direction. No new confirmed vulnerability is asserted from this limited review.

Authentication uses application-managed JWT and PostgreSQL session records, not demonstrably Supabase Auth: see `backend/src/config/jwt.js:2`, `backend/src/modules/auth/auth.repository.js:106`. Access tokens carry a session family ID. Active requests check a non-revoked, unexpired family and account status (`auth.service.js:143`, `auth.repository.js:112`). Refresh rotates hashed tokens under a database row lock and caps expiry at the original absolute deadline (`auth.repository.js:140`); replay revokes a family. Password hashing is Argon2 (`backend/src/utils/auth/password.util.js`). Login rate limits and lockout exist (`auth.routes.js:21`, `auth.service.js:51`); concurrency and lockout semantics are unverified. BM-04 remains applicable: provisioning and resend email temporary passwords. BM-05 and BM-06 remain conditional deployment risks.

## Authorization assessment (incomplete)

- Authentication: public login, refresh, reset and activation; provisioning requires authenticated institution administrator (`backend/src/modules/auth/auth.routes.js:31`).
- Student: student role gate (`backend/src/modules/students/student.routes.js:24`); object and tenant checks for each endpoint remain to be reviewed and tested.
- Teacher: teacher role gate (`backend/src/modules/teachers/teacher.routes.js:53`); assignment, class, attendance, report and material ownership need endpoint-level review and tests.
- Institution admin: admin role gate (`backend/src/modules/admin/admin.routes.js:27`); individual mounted admin routers and direct API object access still need endpoint-level review.
- Fees and corrections: mounted under role-specific routers; service-level object ownership, concurrent payment allocation, idempotency and correction decisions require separate review and tests.

These are gateway observations, not proof of tenant isolation or a complete endpoint inventory. The source contains approximately 154 direct route declarations; nested and multiline declarations require manual reconciliation.

## Safeguards and open questions

`backend/src/app.js:30` applies Helmet, body-size limits and a global API rate limit; `backend/src/config/cors.js` restricts browser origins. `backend/src/middleware/studyMaterialUpload.js:23` limits size and checks MIME and file signatures. `backend/src/utils/s3Storage.js:28` uses server-side encryption and signed downloads; deployed IAM, bucket policy, URL lifetime, access path and ownership checks remain unverified. Raw SQL in inspected paths uses tagged Prisma queries; injection safety of all queries was not established. Error handler sanitizes 5xx output (`backend/src/middleware/error-handler.js:16`); full log review was not performed.

BLE proof code validates nonce and issued-at shape (`backend/src/utils/bleAttendanceProof.js:83`); the protocol's replay, cryptography, device revocation, location and offline guarantees have not been proven. The fee schema has unique idempotency and receipt keys (`backend/prisma/schema.prisma:763`) and uses serializable transaction retries (`backend/src/modules/fees/fee.service.js:61`); balances and adversarial races remain untested. No claims about AWS, Render, Supabase configuration or actual database state can be made.

## OWASP status

Broken access control/API BOLA: **requires runtime verification**; role gates alone are insufficient. Authentication failures: **partially protected**, with BM-04 and untested session/device cases. Injection: **requires further review**; representative Prisma parameterization exists. Security misconfiguration: **potential risk**, BM-05/BM-06 require deployed configuration inspection. Cryptographic failures: **requires verification**, including BLE and secrets history. Vulnerable components: **requires verification**; no advisory scan. Logging/monitoring: **partially protected**, 5xx logging is sanitized but audit completeness and retention are unknown. API resource consumption: **partially protected**, limits exist; distributed rate limiting and resource behavior are unverified. The remaining OWASP categories were not assessed sufficiently to classify. No new issue IDs have been allocated without an established finding.

Immediate: isolate tests from the hosted database; finish session and import regression tests, then perform tenant and financial adversarial tests. Phase 0: assess every route, validate refresh/session lifecycle, BLE and financial invariants. Advanced engineering: reduce demonstrated coupling and expand test coverage. Before production: address BM-01/BM-02 and review deployed security configuration. Optional: clean up tracked IDE metadata after team agreement.
