# Bulk student import — implementation

Date: 2026-12-13. Scope: existing manual bulk account form; no CSV/Excel workflow was found in that form. Existing single-student provisioning is unchanged. The implementation is source-level only; full integration and isolated database tests are pending.

The administrator selects an active institution-scoped class, enters student rows, reviews count and class, and confirms. The existing `POST /api/v1/auth/provision-users` body gains a top-level `classId` for student-only batches:

```json
{"classId":"11111111-1111-4111-8111-111111111111","users":[{"role":"STUDENT","fullName":"Example Student","email":"student@example.invalid","studentNumber":"S001"}]}
```

The administrator identity supplies institution context. The server rejects a missing, malformed, inactive or foreign class; class values within rows fail strict validation. A batch containing a selected class and a nonstudent row is rejected. The class is checked again under a database row lock inside each student creation transaction. Profile, student details, credentials, enrollment and audit entry commit or roll back together. Existing email and identifier uniqueness and duplicate handling remain in place. Results remain partial success, one result per input row; each successful account is committed before credential email is attempted. Email failure is reported separately and does not roll back the account. Teacher-only batches do not require a class.

Example success envelope, with fields abbreviated: `{"success":true,"data":{"created":1,"failed":0,"results":[{"index":0,"status":"created","emailDelivery":"sent"}]}}`. Invalid class returns a 404; invalid request schema or a missing class returns 422. Row failures use the existing `VALIDATION_ERROR`, `DUPLICATE`, or `DATABASE_ERROR` result codes. No migration is required; the existing Enrollment relationship is reused.

Required verification on an isolated database: validate both institutions, invalid and inactive classes, duplicate email and student number within and across requests, rollback on insertion failure, partial results and email failure, and class lists, fee eligibility and attendance visibility. Confirm single student and teacher creation and the frontend contract. Syntax checks are not proof of transaction, concurrency or UI behavior.

