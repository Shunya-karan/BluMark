# Technical debt — preliminary review

Date 2026-12-13; baseline commit 99385b9ece8edfd7f3697bf5ab9729071308fe86. This review is incomplete; no new BM issue IDs are assigned without fully verified findings. Existing BM-03 through BM-06 are covered by REPOSITORY-AUDIT.md and are not duplicated here.

- `backend/src/modules/admin/timetable/timetable.routes.js:83` executes a Prisma transaction directly from a route, while other modules separate repository and service responsibilities. This is a maintenance observation, not evidence of a security vulnerability; assess only if it impedes testability or authorization review.
- `backend/src/modules/teachers/teacher.repository.js` is large and combines many attendance operations. Before proposing structural work, identify an actual maintenance or testing problem; code size alone is not a defect.
- `mobile/lib/core/config/app_config.dart:7` hardcodes the hosted development endpoint and defaults builds to it. BM-02 is intentionally deferred for environment separation; all tests must still use explicit isolated configuration.
- `admin/src/pages/parents/ParentsPage.jsx:1` explicitly uses an unavailable-state component; check product scope before treating it as broken functionality.
- The current bulk interface supports manually entered rows (`admin/src/components/common/BulkProvisionModal.jsx`); no CSV or Excel import was identified in that interface. Do not promise file import without further review.

Unused dependencies, circular imports, comprehensive duplicate logic, all TODOs, API contract consistency and the full frontend were not exhaustively analyzed. Perform targeted dependency and static-analysis passes with reproducible tooling before prioritizing cosmetic changes.
