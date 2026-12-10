# Student attendance insights

The dashboard and insights reuse the student attendance calculation. Completed and expired eligible sessions count through the current time. Present, Late and Excused count as attended. Eligible unmarked sessions count as absent. Cancelled and future sessions are excluded.

## Policy configuration

An institution admin can read and update their policy with GET and PATCH /api/v1/admin/attendance/policy. A PATCH accepts attendanceTargetPercent, attendanceCriticalGap and attendanceWarningMisses. Set a value to null to inherit the deployment default. A subject override takes precedence through PATCH /api/v1/admin/attendance/policy/subjects/{id}, with attendanceTargetPercent as the JSON field. These settings are managed through the authenticated API.

Defaults are ATTENDANCE_INSIGHT_TARGET_PERCENT (75), ATTENDANCE_INSIGHT_CRITICAL_GAP (10 percentage points) and ATTENDANCE_INSIGHT_WARNING_MISSES (1). The app identifies the fallback target. Subject overrides affect planning and risk while the attendance numerator and denominator stay consistent across views.

Critical means below target by at least the critical gap. At risk means below target by less than that gap. Warning means the number of safe absences is below the warning limit. On track means the student meets the target and can miss at least the warning limit. A subject without counted sessions has insufficient data.

For a target as a fraction, required consecutive sessions are ceil((target * total - attended) / (1 - target)), with a minimum of zero. Safe absences are floor(attended / target - total), with a minimum of zero. A previous miss prevents recovery to a 100% target by attending future sessions alone.

## Student endpoints

- GET /api/v1/student/attendance/insights provides the overview and per-subject targets and projections.
- GET /api/v1/student/attendance/insights/{subjectId} provides enrollment-scoped history, 25 rows per page, up to 12 monthly trend points, and upcoming weekly slots. It accepts page and kind.
- POST /api/v1/student/attendance/insights/alerts refreshes insights and reconciles the latest risk. The app calls it when insights load or refresh. Alerts appear in the existing in-app inbox. The first adverse observation can alert. Repeated observations, stale updates and intermediate recoveries do not send duplicate messages. Risk state and notification writes share a transaction. No background job or push delivery is required.

Classify a timetable slot with PATCH /api/v1/admin/attendance/policy/timetable-slots/{id}, using attendanceKind set to LECTURE, PRACTICAL or null. Linked history follows the current tag on that slot. Unlinked and untagged history stays Unclassified. Subject totals include all types. The chart displays when two or more months have counted sessions. Timetable slots are weekly projections and do not establish a confirmed term-end total, so term-wide achievability stays unknown.

## Database and deployment

Migration 20261210170000_student_attendance_insights adds attendance_risk_states with one row per institution, student and subject. It adds three policy columns to institutions, one target override column to subjects, and one classification column to timetable_slots. Notifications continue to use the existing notifications table. The migration does not backfill or rewrite attendance records.

Validate the migration in a disposable database before deploying. Apply the migration before starting the updated backend and regenerate the Prisma client during the backend build. Production migration requires approval.

## Manual verification

1. Set an institution target of 80 and one subject target of 85. Verify fallback behavior for another subject and for a separate institution.
2. Sign in as the student and compare counts against existing Attendance. Open a subject and change its session type filter. Check history pages and monthly counts.
3. Try an unassigned subject and a subject from another institution. Both should return 404.
4. Refresh twice with the same risk. Verify no additional alert. Change the recorded risk in a test fixture and verify one alert after refresh, including a recovery to On track.
5. Check a student with no history and a subject with a 100% target following a miss. Verify the screen distinguishes missing data and an unattainable target.

## Teacher attendance risk

The Teacher dashboard counts unique students and uses the highest risk across their assigned subjects. The list contains a row for each student and teaching assignment. Counts reuse the student risk formulas, institution defaults and subject overrides. Present, late and excused count as attended. Captured rosters determine expected attendance where available. Legacy sessions use enrollment dates. Eligible missing marks count as absent. Cancelled and future sessions are excluded.

GET /api/v1/teacher/attendance/risk returns dashboard totals, authorized filter options and 25 rows per page. The studentId filter adds authorized history (up to 100 sessions per assignment), trends (up to 12 months), recent absences and pending corrections. The dataset is reusable for future exports. The API batches queries and paginates after calculating risks. Very large institutions may need database-side aggregation before broad report exports.

POST /api/v1/teacher/attendance/risk/warnings accepts up to 20 assignment/student pairs and rechecks current risk, enrollment and ownership. It sends an in-app warning at most once per teacher and recipient in seven days. No schema migration or saved calculated percentages are required.

Manual checks: Sign in as a teacher assigned to multiple subjects. Filter a class, academic year, dates and session type, and verify the dashboard counts a student once. Compare a newly enrolled student and a low-attendance student. Approve a correction and refresh. Try a class outside the teacher's assignments. Send a warning to two eligible students, then repeat and verify the inbox receives one warning per student.

## Teacher Excel and PDF reports

Open Teacher Attendance and select the report icon. Choose an academic period, class and assigned subject. The screen supports daily, individual session, weekly, monthly, custom range, subject, student, defaulter, lecture, practical and correction reports. Preview shows the report scope and matching detail rows. Downloads use private Android cache storage with expiring access and explicitly granted read access to the selected viewer or share recipient.

The authenticated GET endpoints are /api/v1/teacher/attendance/reports/options, /preview and /download. Preview and download share the same dataset and attendance policy as Teacher Insights. The server resolves academic period from the owned assignment. Date filters use UTC calendar days. The recorded status filter limits detail rows while keeping attendance totals and targets comparable. Unmarked rows are identified separately with a counted status of absent when the student was expected. Unsynced check-ins on a teacher's phone are outside the server's dataset. Corrections use the original session's date for filtering and include the decision and its timestamps.

Limits are 1 day for daily, 7 for weekly, 31 for monthly and 93 for other report types. Large exports require a shorter date range, with a maximum of 500 sessions, 1,000 enrolled students and a conservative 20,000 student-session budget per report. Downloads are private, with teacher and institution authorization and an account rate limit. There are no new database tables or production migrations.

The Excel writer uses the maintained @ayocore/exceljs package and writes exact text values as string cells. Workbooks have a cover and relevant Summary, Attendance details, Defaulters or Corrections sheets. PDFKit writes landscape PDFs with page numbers, repeated table headers and wrapped names. Backend files are written directly to the authenticated response. PDF rendering uses built-in Helvetica and has limited coverage for names outside its supported glyph set.

Manual checks: In staging, sign in as a teacher with two assigned subjects. Compare preview and both exports to Teacher Insights for matching filters. Verify an unmarked session, recorded absence, a cancelled session and an approved correction. Try an unassigned class or session. On Android, open XLSX and PDF with an installed viewer, share to a test recipient, and verify that another account cannot reopen the original report through BluMark. Check light and dark themes and long student names.

Generate synthetic examples from the backend directory with node tests/report-example.fixture.js followed by an output folder. The sample contains fixture data only.
