# BluMark Student interface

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

- Dart formatting completed. Static analysis reported informational lints
  and no errors or warnings.
- The existing Flutter suite plus the compact dark navigation test passed
  (21 tests).
- Release APKs could not be produced in this environment. Both Gradle
  offline retries failed while loading the build settings. Package resolution
  also failed or stalled, so analysis and tests used existing dependencies.
- Physical phone flows and screenshots remain unverified. One device was
  connected, but there was no verified release APK for this revision.
