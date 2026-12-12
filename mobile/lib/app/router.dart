import '../features/student/fees/screens/fee_details_screen.dart';
import '../features/student/fees/screens/fee_installments_screen.dart';
import '../features/student/fees/screens/fee_payment_details_screen.dart';
import '../features/student/fees/screens/fee_payment_history_screen.dart';
import '../features/student/fees/screens/fee_receipts_screen.dart';
import '../features/student/fees/screens/student_fees_screen.dart';
import '../features/teacher/attendance/screens/teacher_reports_screen.dart';
import '../features/teacher/attendance/screens/teacher_risk_screen.dart';
import '../features/teacher/attendance/screens/teacher_recovery_screen.dart';
import '../features/attendance_corrections/correction_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config/app_role.dart';
import '../features/auth/presentation/providers/auth_provider.dart';
import '../features/auth/presentation/screens/auth_screens.dart';
import '../features/teacher/dashboard/screens/teacher_dashboard_screen.dart';
import '../features/teacher/classes/screens/teacher_classes_screen.dart';
import '../features/teacher/classes/screens/class_details_screen.dart';
import '../features/teacher/students/screens/class_students_screen.dart';
import '../features/teacher/attendance/screens/teacher_attendance_screen.dart';
import '../features/teacher/attendance/screens/create_attendance_session_screen.dart';
import '../features/teacher/attendance/screens/active_attendance_screen.dart';
import '../features/teacher/attendance/screens/attendance_history_screen.dart';
import '../features/teacher/attendance/screens/attendance_session_details_screen.dart';
import '../features/teacher/timetable/screens/teacher_timetable_screen.dart';
import '../features/teacher/study_materials/screens/teacher_materials_screen.dart';
import '../features/teacher/study_materials/screens/upload_material_screen.dart';
import '../features/teacher/notifications/screens/teacher_notifications_screen.dart';
import '../features/teacher/profile/screens/teacher_profile_screen.dart';
import '../features/teacher/profile/screens/edit_teacher_profile_screen.dart';
import '../features/teacher/profile/screens/teacher_settings_screen.dart';
import '../features/teacher/profile/screens/teacher_help_screen.dart';
import '../features/teacher/students/screens/student_directory_screen.dart';
import '../features/teacher/students/screens/student_details_screen.dart';
import '../features/student/device/screens/device_information_screen.dart';
import '../features/student/device/screens/student_device_setup_screen.dart';
import '../features/student/notifications/screens/notifications_screen.dart';
import '../features/student/presentation/student_shell.dart';
import '../features/student/subjects/screens/subjects_screen.dart';
import '../features/student/profile/screens/edit_student_profile_screen.dart';
import '../features/student/attendance/screens/student_nearby_sessions_screen.dart';
import '../features/student/attendance/screens/attendance_insights_screen.dart';
import '../features/student/study_materials/screens/study_materials_screen.dart';
import '../features/student/profile/screens/student_preferences_screen.dart';

class RouterNotifier extends ChangeNotifier {
  RouterNotifier(this._ref) {
    _ref.listen<AuthState>(authProvider, (previous, next) => notifyListeners());
  }

  final Ref _ref;
}

final routerNotifierProvider = Provider<RouterNotifier>((ref) {
  return RouterNotifier(ref);
});

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(routerNotifierProvider);
  final appRole = ref.watch(appRoleProvider);
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: notifier,
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => LoginScreen(role: appRole.apiRole),
      ),
      GoRoute(
        path: '/forgot',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/change-password',
        builder: (context, state) => const ChangePasswordScreen(),
      ),

      GoRoute(
        path: '/student/device-setup',
        builder: (context, state) => const StudentDeviceSetupScreen(),
      ),

      // Student Routes
      GoRoute(
        path: '/student',
        builder: (context, state) => const StudentShell(),
        routes: [
          GoRoute(
            path: 'fees',
            builder: (context, state) => const StudentFeesScreen(),
            routes: [
              GoRoute(
                path: 'installments',
                builder: (context, state) => const FeeInstallmentsScreen(),
              ),
              GoRoute(
                path: 'payments',
                builder: (context, state) => const FeePaymentHistoryScreen(),
                routes: [
                  GoRoute(
                    path: ':paymentId',
                    builder: (context, state) => FeePaymentDetailsScreen(
                      paymentId: state.pathParameters['paymentId']!,
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'receipts',
                builder: (context, state) => const FeeReceiptsScreen(),
              ),
              GoRoute(
                path: ':assignmentId',
                builder: (context, state) => FeeDetailsScreen(
                  assignmentId: state.pathParameters['assignmentId']!,
                ),
                routes: [
                  GoRoute(
                    path: 'installments',
                    builder: (context, state) => FeeInstallmentsScreen(
                      assignmentId: state.pathParameters['assignmentId'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: 'settings',
            builder: (context, state) => const StudentPreferencesScreen(),
          ),
          GoRoute(
            path: 'settings/password',
            builder: (context, state) =>
                const ChangePasswordScreen(fromSettings: true),
          ),
          GoRoute(
            path: 'help',
            builder: (context, state) => const StudentHelpScreen(),
          ),
          GoRoute(
            path: 'profile/edit',
            builder: (context, state) => const EditStudentProfileScreen(),
          ),
          GoRoute(
            path: 'subjects',
            builder: (context, state) => const SubjectsScreen(),
          ),
          GoRoute(
            path: 'materials',
            builder: (context, state) => const StudyMaterialsScreen(),
          ),
          GoRoute(
            path: 'notifications',
            builder: (context, state) => const NotificationsScreen(),
          ),
          GoRoute(
            path: 'device',
            builder: (context, state) => const DeviceInformationScreen(),
          ),
          GoRoute(
            path: 'attendance/correction-requests',
            builder: (context, state) =>
                const CorrectionRequestsScreen(teacher: false),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) => CorrectionDetailScreen(
                  teacher: false,
                  id: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'attendance/correction-candidates',
            builder: (context, state) => const CorrectionCandidatesScreen(),
          ),
          GoRoute(
            path: 'attendance/correction-new',
            builder: (context, state) => state.extra is Map<String, dynamic>
                ? NewCorrectionScreen(
                    record: state.extra! as Map<String, dynamic>,
                  )
                : const CorrectionCandidatesScreen(),
          ),
          GoRoute(
            path: 'attendance/insights',
            builder: (context, state) => const AttendanceInsightsScreen(),
          ),
          GoRoute(
            path: 'attendance/nearby',
            builder: (context, state) => const StudentNearbySessionsScreen(),
          ),
        ],
      ),

      // Teacher Routes
      GoRoute(
        path: '/teacher',
        builder: (context, state) => const TeacherDashboardScreen(),
        routes: [
          GoRoute(
            path: 'students',
            builder: (context, state) => const StudentDirectoryScreen(),
          ),
          GoRoute(
            path: 'classes',
            builder: (context, state) => const TeacherClassesScreen(),
            routes: [
              GoRoute(
                path: ':classId',
                builder: (context, state) => const ClassDetailsScreen(),
                routes: [
                  GoRoute(
                    path: 'students',
                    builder: (context, state) => const ClassStudentsScreen(),
                    routes: [
                      GoRoute(
                        path: ':studentId',
                        builder: (context, state) =>
                            const StudentDetailsScreen(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: 'attendance/correction-requests',
            builder: (context, state) =>
                const CorrectionRequestsScreen(teacher: true),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) => CorrectionDetailScreen(
                  teacher: true,
                  id: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'attendance/recovery',
            builder: (context, state) => const TeacherRecoveryScreen(),
          ),
          GoRoute(
            path: 'attendance/reports',
            builder: (context, state) => const TeacherReportsScreen(),
          ),
          GoRoute(
            path: 'attendance/risk',
            builder: (context, state) => const TeacherRiskScreen(),
          ),
          GoRoute(
            path: 'attendance',
            builder: (context, state) => const TeacherAttendanceScreen(),
            routes: [
              GoRoute(
                path: 'create',
                builder: (context, state) =>
                    const CreateAttendanceSessionScreen(),
              ),
              GoRoute(
                path: 'active/:sessionId',
                builder: (context, state) => const ActiveAttendanceScreen(),
              ),
              GoRoute(
                path: 'history',
                builder: (context, state) => const AttendanceHistoryScreen(),
                routes: [
                  GoRoute(
                    path: 'sessions/:sessionId',
                    builder: (context, state) =>
                        const AttendanceSessionDetailsScreen(),
                  ),
                ],
              ),
              GoRoute(
                path: 'sessions/:sessionId',
                builder: (context, state) =>
                    const AttendanceSessionDetailsScreen(),
              ),
            ],
          ),
          GoRoute(
            path: 'timetable',
            builder: (context, state) => const TeacherTimetableScreen(),
          ),
          GoRoute(
            path: 'materials',
            builder: (context, state) => const TeacherMaterialsScreen(),
            routes: [
              GoRoute(
                path: 'upload',
                builder: (context, state) => const UploadMaterialScreen(),
              ),
              GoRoute(
                path: 'edit/:materialId',
                builder: (context, state) => UploadMaterialScreen(
                  materialId: state.pathParameters['materialId'],
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'notifications',
            builder: (context, state) => const TeacherNotificationsScreen(),
          ),
          GoRoute(
            path: 'profile',
            builder: (context, state) => const TeacherProfileScreen(),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (context, state) => const EditTeacherProfileScreen(),
              ),
            ],
          ),
          GoRoute(
            path: 'settings',
            builder: (context, state) => const TeacherSettingsScreen(),
            routes: [
              GoRoute(
                path: 'password',
                builder: (context, state) =>
                    const ChangePasswordScreen(fromSettings: true),
              ),
            ],
          ),
          GoRoute(
            path: 'help',
            builder: (context, state) => const TeacherHelpScreen(),
          ),
        ],
      ),
    ],
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final path = state.matchedLocation;
      final isPublic =
          path == '/splash' || path == '/login' || path == '/forgot';

      if (auth.status == AuthStatus.initial ||
          auth.status == AuthStatus.refreshing) {
        if (path == '/splash') {
          return null;
        }
        return '/splash';
      }

      if (auth.status == AuthStatus.unauthenticated ||
          auth.status == AuthStatus.error) {
        if (path == '/splash') {
          return '/login';
        }
        if (isPublic) {
          return null;
        }
        return '/login';
      }

      if (auth.status == AuthStatus.loading) {
        return null;
      }

      if (auth.status == AuthStatus.authenticated) {
        final user = auth.user;
        if (user == null || user.role.toUpperCase() != appRole.apiRole) {
          return '/login';
        }

        if (user.mustChangePassword) {
          if (path == '/change-password') {
            return null;
          }
          return '/change-password';
        }

        final homePath = appRole.homePath;
        const deviceSetupPath = '/student/device-setup';
        if (appRole == AppRole.student && !user.attendanceDeviceApproved) {
          return path == deviceSetupPath ? null : deviceSetupPath;
        }
        if (path == deviceSetupPath) return homePath;

        if (path == '/splash' || isPublic || path == '/change-password') {
          return homePath;
        }

        if (appRole == AppRole.student && path.startsWith('/teacher')) {
          return '/student';
        }

        if (appRole == AppRole.teacher && path.startsWith('/student')) {
          return '/teacher';
        }

        return null;
      }

      return null;
    },
  );
});
