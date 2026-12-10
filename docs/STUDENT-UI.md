# BluMark Student interface

The Student dashboard now uses a separate brand bar, compact gradient greeting,
two-column attendance summary, Bluetooth attendance shortcut, tinted quick
actions and upcoming class cards. The visual review used test-only preview
data at 360 dp and 430 dp in light and dark modes. Real-device validation and
release APK packaging remain outstanding.

The dashboard uses a branded gradient greeting and compact tinted quick actions
based on the supplied light and dark references. Attendance remains sourced
from the backend without invented status thresholds.

The Student theme follows the Admin palette in `admin/src/index.css`. The
signature colour is `#21C2BC`. Light, dark, and follow-system choices are
available in Profile → Settings. The Student entry point reads the saved
preference before starting the app. Teacher retains its original app theme.

Theme tokens, gradients, and Material component styles live in
`mobile/lib/core/theme/student_theme.dart`. Shared Student page and state
widgets live under `features/student/presentation/widgets/`. Home actions
open existing routes and retain the five-tab index mapping.

## Changed files

- Startup and routing: `main_student.dart`, `app/app.dart`, `app/router.dart`.
- Shared auth: `splash_screen.dart`, `login_screen.dart`,
  `forgot_password_screen.dart`, `change_password_screen.dart`.
- Student presentation: `student_shell.dart`, `student_ui.dart`,
  `student_bottom_navigation.dart`, `student_providers.dart`.
- Dashboard: `student_dashboard_screen.dart`, `dashboard_header.dart`,
  `attendance_summary_card.dart`, `quick_actions.dart`,
  `recent_notifications_card.dart`, `today_timetable_card.dart`.
- Attendance and devices: `attendance_screen.dart`,
  `student_nearby_sessions_screen.dart`, `attendance_record_card.dart`,
  `student_ble_attendance_card.dart`, `device_information_screen.dart`,
  `student_device_setup_screen.dart`.
- Academic and notifications: `subject_card.dart`, `weekday_selector.dart`,
  `study_materials_screen.dart`, `material_card.dart`,
  `notifications_screen.dart`, `notification_card.dart`.
- Profile: `student_profile_screen.dart`, `edit_student_profile_screen.dart`,
  `profile_header.dart`, `profile_information_card.dart`.
- New Dart files: `student_theme.dart`, `student_preferences_screen.dart`.
- Test coverage: the splash assertions and student navigation tests cover
  the updated branding and compact dark-mode navigation.
- The Teacher roster widget test now scrolls and pumps before tapping a
  control at the bottom of the list. Teacher roster application code was not
  edited for this adjustment.

## Behavior

Overall attendance uses the backend total, which includes qualifying late and
excused records in the attended count. No recorded sessions yields an empty
state. The Nearby screen uses the existing Bluetooth protocol. Sending an
attendance request does not confirm it was saved. Students can check the
result in Attendance after the teacher saves the roster.

On phones, verify the Student login and approval gates, settings persistence,
light and dark layouts, large text, signed material downloads, notifications,
and an offline BLE check-in followed by a teacher save. Verify Teacher sign-in
and app appearance after shared auth changes.

## Verification

- `flutter analyze`: 0 errors and 0 warnings across the codebase (15 pre-existing `info` lints only in untouched Teacher attendance files).
- `flutter test`: 31/31 tests passed, including `mobile/test/student_v3_ui_test.dart` covering display-name capitalization/acronym preservation, relative timestamps, raw notification text preservation, Light & Dark modes, `360dp` and `430dp` viewports, `1.3x`–`1.5x` text scaling, keyboard insets, modal sheets, and avatar bounds.
- Visual review: PNG renders captured via Flutter widget tests with bundled `PlusJakartaSans` fonts in Light & Dark modes across Dashboard, Attendance, Subject Analytics, Attendance History, Profile, Settings, Notifications, Timetable, Nearby BLE, Subjects, Study Materials, and Help Centre.
- Android debug & release APKs built cleanly for both flavors:
  - `flutter build apk --flavor student -t lib/main_student.dart --debug` (`app-student-debug.apk`)
  - `flutter build apk --flavor teacher -t lib/main_teacher.dart --debug` (`app-teacher-debug.apk`)
  - `flutter build apk --flavor student -t lib/main_student.dart --release` (`app-student-release.apk`)
  - `flutter build apk --flavor teacher -t lib/main_teacher.dart --release` (`app-teacher-release.apk`)
- Physical device end-to-end BLE check-in (student scan + teacher GATT confirmation/roster save) and live S3 signed URL download on device remain to be verified on a physical Teacher + Student device pair.

## Attendance correction requests

BluMark already supported direct teacher corrections for owned sessions. The new request workflow uses the same attendance records, eligibility data, audit log and notification inbox. Approval records a manual mark, clears the current device and RSSI fields, and leaves the previously captured evidence and attendance history infrastructure intact.

### Policy and access

The default window is seven days after a completed session ends. An institution admin can PATCH /api/v1/admin/attendance/correction-policy with attendanceCorrectionDays (1 to 90) and attendanceCorrectionAllowExpired (default false). Null resets either field. For expired sessions the deadline is measured from expiresAt. Submission validates the captured roster or, for legacy sessions without a roster, the student's eligible enrollment in the specific class. Active, future and cancelled sessions are ineligible.

A student may file one request per session. Finalized requests remain in history and cannot be reopened under the current policy. A missing mark may be disputed as Present, Late or Excused. An existing mark may be disputed using a different status. Student reasons require 15 characters and teacher remarks require 5, with a 1,000-character maximum. Submission attempts are limited to 12 per account per hour per backend instance.

The original session teacher reviews the request. When the attendance record changes, approval is blocked. The teacher sees the current status, can check the attendance register, and can reject the stale request with an explanation. The existing direct teacher correction path remains available if the register still needs updating. The submission deadline does not limit review of requests submitted on time.

### API and app

- Student list and submit at /api/v1/student/attendance/correction-requests. Append /{id} for detail and /{id}/cancel for PATCH cancellation.
- Teacher queue at /api/v1/teacher/attendance/correction-requests. Append /{id} for detail and /{id}/review for PATCH approval or rejection.
- Both queues support page, limit, status, subjectId, from and to (submission timestamps), and search. The response returns status counts for the visible queue.
- The Student Attendance tab shows server-authorized correction actions and existing request status. My attendance requests includes search, status and date filters, details and a session picker.
- Teacher Attendance shows a queue link and the number pending. Review decisions and submission/cancellation generate notifications with authorized links. Attendance statistics use the existing read paths and therefore include approvals on refresh. Opening an approved request refreshes the Student app's cached dashboard, history and insights; the Teacher app invalidates its summary and history after a decision.

### Migration and deployment

20261211170000_attendance_correction_requests creates attendance_correction_requests and its status enum, with tenant-bound foreign keys and a unique institution/student/session constraint. It adds two policy columns on institutions, a request-link column on notifications and a composite unique index on attendance_records for the scoped foreign key. Existing attendance rows are retained. The request, manual mark, audit event and notification are committed atomically on approval. The notification link is an optional pointer; any navigation still passes the correction endpoint's ownership checks.

Apply the migration to a disposable staging database first. Generate Prisma Client with the updated schema, deploy the new backend only after the migration, and then distribute the updated Student and Teacher builds. Production migration requires separate approval.

### Manual checks

1. With separate student and teacher accounts, submit an eligible request from an absent or missing mark, and check both notifications. Verify duplicate submission is rejected and an unrelated teacher or student cannot open the request.
2. Approve one request and confirm the manual mark plus dashboard, history, and insight totals. Reject another request and verify the mark is preserved. Cancel a third request and verify teachers can no longer review it.
3. For a pending request, change the register first. Verify approval is blocked and the changed mark is preserved. Attempt review from two teacher clients and confirm that exactly one final state and notification are committed.
4. Exercise policy deadlines, status/search/date filters, pagination, and notification links on a phone with both themes.
