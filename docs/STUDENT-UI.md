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
