# Fees management

## Availability

Institution admins use **Fees management** to configure categories and fee structures, review and assign a published structure to selected students, and record payments received outside BluMark. Students use **My Fees** to view their own assignments, balances, installments, payment history and receipts. Teachers have no finance routes.

The current release uses INR and Asia/Kolkata fee due dates. The app uses integer paise for calculations and offsets. Academic year comes from the assigned class. Payment and installment dates are calendar dates. Receipt issuance and audit timestamps are UTC.

## Data model

Migration `20261211190000_fee_ledger_foundation` adds ten tables. Categories, structures, items and schedule entries define the original fee. Assignments reference the student's enrollment and capture a fee breakdown snapshot. Installments store dated obligations. Payments and allocations track collections against each obligation. Adjustments record concessions and charges, and a separate reversal record preserves the reversal reason, time and approving administrator. Tenant-scoped foreign keys enforce the institution, class and assignment relationships. Published structures are immutable in the current UI.

Assigned amounts are derived from installments. Net payable is the original amount plus approved charges less concessions. Confirmed allocations count as paid, and pending cheques and reversed payments do not. Outstanding is net payable minus confirmed allocations. Overdue is the outstanding portion of installments whose due date has passed. Gross collections include issued receipts for payments in the selected payment-date range. Reversals are shown separately, and net collections subtract reversals. This is a current-state report using the original payment date, not a point-in-time ledger or a regulatory accounting statement.

## API

The examples use UUIDs for resource identifiers. All amounts ending in `Minor` are integer paise. Responses wrap the payload in `data`. Financial responses use private, no-store caching.

| Scope | Endpoints under `/api/v1` |
| --- | --- |
| Admin setup | `GET/POST /admin/fees/categories`, `GET/POST /admin/fees/structures`, `POST /admin/fees/structures/:id/publish` |
| Admin assignments | `GET/POST /admin/fees/assignments`, `POST /admin/fees/assignments/preview`, `GET /admin/fees/assignments/:id` |
| Admin account actions | `POST /admin/fees/payments`, `POST /admin/fees/payments/:id/confirm`, `POST /admin/fees/payments/:id/reverse`, `POST /admin/fees/adjustments`, `POST /admin/fees/assignments/:id/reminder` |
| Admin reporting | `GET /admin/fees/dashboard`, `GET /admin/fees/reports`, `GET /admin/fees/reports/download`, `GET /admin/fees/receipts/:id/download` |
| Student | `GET /student/fees/overview`, `GET /student/fees/assignments/:id`, `GET /student/fees/receipts/:id/download` |

For example, a payment request with `amountMinor: 125000` records ₹1,250.00. Include `assignmentId`, a unique UUID `idempotencyKey`, `paidOn` as an ISO date, a `method`, and one or more `allocations` with `installmentId` and `amountMinor`. Reuse the same key and same payload to retry after losing the response. A cheque stays pending until an admin confirms clearance. Only confirmed payments receive a receipt. A reversed receipt remains downloadable with a void notice. Receipts use private, authorized downloads and are generated from the issuance snapshot.

## Notifications and deployment

Assignment, payment, reversal and adjustment notifications use the in-app inbox. Manual reminders exclude fully settled assignments and are limited to one per student per rolling 24 hours. Automatic reminders require a reliable scheduler and are not enabled. The module records payments made outside BluMark and does not initiate online transactions.

Rehearse the migration chain on PostgreSQL before deploying. The local `fees-postgres.smoke.js` only accepts a local database named `blumark_ci`. After an authorized deployment, check API liveness, database connectivity and schema readiness. Test setup, assignment preview, duplicate assignment, partial payment, cheque clearance, refund reversal, PDF/XLSX export, and own-record Student access under two institutions. Review [Render](RENDER.md) and [Rollback](ROLLBACK.md) before production changes.

The first release supports class-scoped setup and selected-student assignment, a balance dashboard and collection exports. Draft editing and duplication, dedicated reports for concessions and aged balances, institution-specific fee timezones, advanced collection trends, class-wide assignment without selecting individual students, automatic reminders and full real-device verification are outstanding.
