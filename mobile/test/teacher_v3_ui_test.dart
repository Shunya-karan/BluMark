import 'dart:async';

import 'package:blumark/core/network/api_client.dart';
import 'package:blumark/core/services/app_metadata_service.dart';
import 'package:blumark/core/storage/secure_storage_service.dart';
import 'package:blumark/core/theme/teacher_theme.dart';
import 'package:blumark/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:blumark/features/auth/data/repositories/auth_repository.dart';
import 'package:blumark/features/auth/domain/entities/auth_user.dart';
import 'package:blumark/features/auth/presentation/providers/auth_provider.dart';
import 'package:blumark/features/auth/presentation/screens/change_password_screen.dart';
import 'package:blumark/features/teacher/attendance/screens/active_attendance_screen.dart';
import 'package:blumark/features/teacher/attendance/screens/attendance_history_screen.dart';
import 'package:blumark/features/teacher/attendance/screens/attendance_session_details_screen.dart';
import 'package:blumark/features/teacher/attendance/screens/create_attendance_session_screen.dart';
import 'package:blumark/features/teacher/attendance/screens/teacher_attendance_screen.dart';
import 'package:blumark/features/teacher/classes/screens/class_details_screen.dart';
import 'package:blumark/features/teacher/classes/screens/teacher_classes_screen.dart';
import 'package:blumark/features/teacher/dashboard/screens/teacher_dashboard_screen.dart';
import 'package:blumark/features/teacher/data/teacher_remote_data_source.dart';
import 'package:blumark/features/teacher/data/teacher_repository.dart';
import 'package:blumark/features/teacher/notifications/screens/teacher_notifications_screen.dart';
import 'package:blumark/features/teacher/presentation/widgets/teacher_ui.dart';
import 'package:blumark/features/teacher/profile/screens/edit_teacher_profile_screen.dart';
import 'package:blumark/features/teacher/profile/screens/teacher_help_screen.dart';
import 'package:blumark/features/teacher/profile/screens/teacher_profile_screen.dart';
import 'package:blumark/features/teacher/profile/screens/teacher_settings_screen.dart';
import 'package:blumark/features/teacher/providers/teacher_providers.dart';
import 'package:blumark/features/teacher/students/screens/class_students_screen.dart';
import 'package:blumark/features/teacher/students/screens/student_details_screen.dart';
import 'package:blumark/features/teacher/students/screens/student_directory_screen.dart';
import 'package:blumark/features/teacher/study_materials/screens/teacher_materials_screen.dart';
import 'package:blumark/features/teacher/study_materials/screens/upload_material_screen.dart';
import 'package:blumark/features/teacher/timetable/screens/teacher_timetable_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this._user)
    : super(AuthRemoteDataSource(ApiClient()), SecureStorageService());

  final AuthUser _user;

  @override
  Future<AuthUser> restore() async => _user;
}

class _FakeAuthController extends AuthController {
  _FakeAuthController(AuthUser user) : super(_FakeAuthRepository(user)) {
    state = AuthState(AuthStatus.authenticated, user: user);
  }

  @override
  Future<void> restore() async {}
}

class _FakeTeacherRepository extends TeacherRepository {
  _FakeTeacherRepository()
    : super(TeacherRemoteDataSource(ApiClient()), SecureStorageService());

  static final DateTime _now = DateTime.now();

  static final _teacherProfile = <String, dynamic>{
    'id': 'tch-1',
    'fullName': 'vijay kumar sharma',
    'email': 'vijay.sharma@ves.ac.in',
    'phone': '9820123456',
    'institution': {
      'id': 'inst-1',
      'name':
          'Vivekananda Education Society College Of Arts Science And Commerce',
      'code': 'VESASC',
    },
    'teacherDetails': {
      'employeeCode': 'EMP-2026-41',
      'department': 'ARTIFICIAL INTELLIGENCE & COMPUTER SCIENCE',
    },
    'assignedSubjects': [
      {
        'id': 'cs-ai',
        'schoolClass': {
          'id': 'cls-1',
          'name': 'THIRD YEAR COMPUTER SCIENCE',
          'division': 'A',
          'semester': 5,
        },
        'subject': {
          'id': 'sub-ai',
          'name': 'ARTIFICIAL INTELLIGENCE',
          'code': 'CS-501',
        },
      },
      {
        'id': 'cs-dbms',
        'schoolClass': {
          'id': 'cls-2',
          'name': 'SECOND YEAR COMPUTER SCIENCE',
          'division': 'B',
          'semester': 3,
        },
        'subject': {
          'id': 'sub-dbms',
          'name': 'DATABASE MANAGEMENT SYSTEMS & DBMS LAB',
          'code': 'CS-302',
        },
      },
    ],
  };

  static final _classes = <Map<String, dynamic>>[
    {
      'id': 'cls-1',
      'name': 'THIRD YEAR COMPUTER SCIENCE',
      'division': 'A',
      'semester': 5,
      'academicYear': '2026-2027',
      'studentCount': 48,
      'subjects': [
        {
          'classSubjectId': 'cs-ai',
          'id': 'sub-ai',
          'name': 'ARTIFICIAL INTELLIGENCE',
          'code': 'CS-501',
        },
      ],
    },
    {
      'id': 'cls-2',
      'name': 'SECOND YEAR COMPUTER SCIENCE',
      'division': 'B',
      'semester': 3,
      'academicYear': '2026-2027',
      'studentCount': 54,
      'subjects': [
        {
          'classSubjectId': 'cs-dbms',
          'id': 'sub-dbms',
          'name': 'DATABASE MANAGEMENT SYSTEMS & DBMS LAB',
          'code': 'CS-302',
        },
      ],
    },
  ];

  static final _subjects = <Map<String, dynamic>>[
    {
      'id': 'cs-ai',
      'classSubjectId': 'cs-ai',
      'schoolClass': {
        'id': 'cls-1',
        'name': 'THIRD YEAR COMPUTER SCIENCE',
        'division': 'A',
        'semester': 5,
      },
      'subject': {
        'id': 'sub-ai',
        'name': 'ARTIFICIAL INTELLIGENCE',
        'code': 'CS-501',
      },
    },
    {
      'id': 'cs-dbms',
      'classSubjectId': 'cs-dbms',
      'schoolClass': {
        'id': 'cls-2',
        'name': 'SECOND YEAR COMPUTER SCIENCE',
        'division': 'B',
        'semester': 3,
      },
      'subject': {
        'id': 'sub-dbms',
        'name': 'DATABASE MANAGEMENT SYSTEMS & DBMS LAB',
        'code': 'CS-302',
      },
    },
  ];

  static final _roster = List.generate(
    24,
    (index) => {
      'student': {
        'id': 'stu-${index + 1}',
        'fullName': index == 0
            ? 'karan yadav'
            : index == 1
            ? 'ananya krishnamurthy deshmukh'
            : 'student member ${index + 1}',
        'email': 'student${index + 1}@ves.ac.in',
        'phone': '98765432${(10 + index).toString().padLeft(2, '0')}',
        'studentNumber': 'TYCS2026${(558301 + index)}',
      },
      'attendance': {
        'id': 'rec-${index + 1}',
        'recordId': 'rec-${index + 1}',
        'status': index % 4 == 0
            ? 'PRESENT'
            : index % 4 == 1
            ? 'ABSENT'
            : index % 4 == 2
            ? 'LATE'
            : 'UNMARKED',
      },
    },
  );

  static final _activeSession = <String, dynamic>{
    'id': 'sess-live-1',
    'sessionCode': 'TYCS2026558321',
    'status': 'ACTIVE',
    'startsAt': _now.subtract(const Duration(minutes: 4)).toIso8601String(),
    'expiresAt': _now.add(const Duration(minutes: 11)).toIso8601String(),
    'rosterCaptured': true,
    'classSubject': _subjects[0],
  };

  static final _historySessions = <Map<String, dynamic>>[
    _activeSession,
    {
      'id': 'sess-ended-1',
      'sessionCode': 'SYCS2026114422',
      'status': 'ENDED',
      'startsAt': _now.subtract(const Duration(days: 1, hours: 2)).toIso8601String(),
      'expiresAt': _now.subtract(const Duration(days: 1, hours: 1)).toIso8601String(),
      'classSubject': _subjects[1],
      'summary': {
        'present': 42,
        'absent': 6,
        'late': 2,
        'excused': 1,
        'total': 51,
      },
    },
  ];

  static final _timetableSlots = <Map<String, dynamic>>[
    {
      'id': 'slot-1',
      'weekday': _now.weekday,
      'startTime':
          '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}',
      'endTime':
          '${((_now.hour + 1) % 24).toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}',
      'room': 'Lab 403 · Engineering Block B',
      'classSubject': _subjects[0],
    },
    {
      'id': 'slot-2',
      'weekday': ((_now.weekday) % 7) + 1,
      'startTime': '11:00',
      'endTime': '12:00',
      'room': 'Room 208',
      'classSubject': _subjects[1],
    },
  ];

  static final _materials = <Map<String, dynamic>>[
    {
      'id': 'mat-1',
      'title': 'Unit 3: Heuristic Search & A* Notes',
      'description': 'Lecture slides and solved examples for AI module 3.',
      'fileName': 'AI_Unit3_Heuristic_Search.pdf',
      'fileType': 'application/pdf',
      'fileSizeBytes': 2480000,
      'createdAt': _now.subtract(const Duration(hours: 6)).toIso8601String(),
      'classSubject': _subjects[0],
    },
    {
      'id': 'mat-2',
      'title': 'Normalization & BCNF Lab Sheet',
      'description': 'Practical exercises for DBMS lab batch A & B.',
      'fileName': 'DBMS_BCNF_Exercises.docx',
      'fileType':
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'fileSizeBytes': 840000,
      'createdAt': _now.subtract(const Duration(days: 3)).toIso8601String(),
      'classSubject': _subjects[1],
    },
  ];

  static final _notifications = <Map<String, dynamic>>[
    {
      'id': 'tn-1',
      'title': 'Timetable room change',
      'body': 'CS-501 afternoon practical moved to Lab 403.',
      'type': 'TIMETABLE',
      'createdAt': _now.subtract(const Duration(minutes: 25)).toIso8601String(),
      'readAt': null,
    },
    {
      'id': 'tn-2',
      'title': 'Institution circular',
      'body': 'Mid-semester internal marks submission opens next Monday.',
      'type': 'ANNOUNCEMENT',
      'createdAt': _now.subtract(const Duration(days: 2)).toIso8601String(),
      'readAt': _now.subtract(const Duration(days: 1)).toIso8601String(),
    },
  ];

  @override
  Future<Map<String, dynamic>> getDashboard() async => {
    'teacher': _teacherProfile,
    'summary': {
      'totalClasses': 2,
      'totalSubjects': 2,
      'totalStudents': 102,
      'totalAttendanceSessions': 28,
    },
    'todaySchedule': _timetableSlots.take(1).toList(),
    'attendanceSummary': {
      'total': 510,
      'present': 432,
      'late': 18,
      'excused': 12,
      'absent': 48,
      'attendancePercentage': 90.6,
    },
  };

  @override
  Future<Map<String, dynamic>> getDashboardSummary() async => getDashboard();

  @override
  Future<Map<String, dynamic>> getTodaySchedule() async => {
    'todaySchedule': _timetableSlots.take(1).toList(),
  };

  @override
  Future<Map<String, dynamic>> getAttendanceSummary() async => {
    'total': 510,
    'present': 432,
    'late': 18,
    'excused': 12,
    'absent': 48,
    'attendancePercentage': 90.6,
  };

  @override
  Future<Map<String, dynamic>> getAssignedClasses() async => {
    'classes': _classes,
  };

  @override
  Future<Map<String, dynamic>> getClassDetails(String classId) async => {
    'schoolClass': _classes.firstWhere(
      (c) => c['id'] == classId,
      orElse: () => _classes.first,
    ),
  };

  @override
  Future<Map<String, dynamic>> getClassSubjects(String classId) async => {
    'subjects': _subjects,
  };

  @override
  Future<Map<String, dynamic>> getClassStatistics(String classId) async => {
    'totalSessions': 14,
    'totalStudents': 48,
    'attendanceRate': 88.5,
  };

  @override
  Future<Map<String, dynamic>> getClassStudents(String classId) async => {
    'students': _roster.map((r) => r['student']).toList(),
  };

  @override
  Future<Map<String, dynamic>> getClassStudentsDirectory(
    String classId, {
    int page = 1,
    int limit = 20,
    String search = '',
    String enrollmentStatus = 'active',
    String sortBy = 'fullName',
    String sortOrder = 'asc',
  }) async {
    final all = _roster.map((r) {
      final s = Map<String, dynamic>.from(r['student'] as Map);
      return {
        ...s,
        'studentDetails': {'studentNumber': s['studentNumber']},
        'enrollmentStatus': 'ACTIVE',
      };
    }).where((s) {
      if (search.trim().isEmpty) return true;
      final q = search.toLowerCase();
      return s['fullName'].toString().toLowerCase().contains(q) ||
          s['studentNumber'].toString().toLowerCase().contains(q);
    }).toList();
    return {
      'students': all,
      'pagination': {'page': page, 'limit': limit, 'total': all.length, 'totalPages': 1},
    };
  }

  @override
  Future<Map<String, dynamic>> getClassStudentDetails(
    String classId,
    String studentId,
  ) async => {
    'class': _classes.first,
    'enrollmentId': 'enr-1',
    'enrolledAt': _now.subtract(const Duration(days: 60)).toIso8601String(),
    'student': {
      'id': studentId,
      'fullName': 'karan yadav',
      'email': 'karanyad9073@gmail.com',
      'phone': '7039231124',
      'studentDetails': {'studentNumber': 'TYCS2026558321'},
    },
  };

  @override
  Future<Map<String, dynamic>> getTimetable() async => {
    'timetable': _timetableSlots,
  };

  @override
  Future<Map<String, dynamic>> getStudyMaterials({
    int page = 1,
    int limit = 20,
    String search = '',
    String? classId,
  }) async => {
    'studyMaterials': _materials,
    'pagination': {
      'page': page,
      'limit': limit,
      'total': _materials.length,
      'totalPages': 1,
    },
  };

  @override
  Future<Map<String, dynamic>> getStudyMaterialDetails(
    String materialId,
  ) async => {'studyMaterial': _materials.first};

  @override
  Future<Map<String, dynamic>> getAttendanceHistory({
    int page = 1,
    int limit = 20,
    String? classId,
  }) async => {
    'sessions': _historySessions,
    'pagination': {
      'page': page,
      'limit': limit,
      'total': _historySessions.length,
      'totalPages': 1,
    },
  };

  @override
  Future<Map<String, dynamic>> getAttendanceSessionDetails(
    String sessionId,
  ) async => {
    'session': _historySessions.last,
    'roster': _roster,
    'records': _roster
        .map(
          (r) => {
            'id': (r['attendance'] as Map)['id'],
            'status': (r['attendance'] as Map)['status'],
            'student': r['student'],
          },
        )
        .toList(),
  };

  @override
  Future<Map<String, dynamic>> getSessionAttendanceRoster(
    String sessionId,
  ) async => {
    'session': _activeSession,
    'roster': _roster,
  };

  @override
  Future<Map<String, dynamic>> getNotifications(
    int page, {
    int limit = 20,
    bool? unread,
  }) async {
    final items = unread == true
        ? _notifications.where((n) => n['readAt'] == null).toList()
        : _notifications;
    return {
      'notifications': items,
      'pagination': {
        'page': page,
        'limit': limit,
        'total': items.length,
        'totalPages': 1,
      },
    };
  }

  @override
  Future<Map<String, dynamic>> getProfile() async => {
    'teacher': _teacherProfile,
  };

  @override
  Future<Map<String, dynamic>> getSubjects() async => {'subjects': _subjects};
}

const _teacherUser = AuthUser(
  id: 'tch-1',
  email: 'vijay.sharma@ves.ac.in',
  role: 'TEACHER',
  fullName: 'vijay kumar sharma',
  institutionId: 'inst-1',
  institutionName:
      'Vivekananda Education Society College Of Arts Science And Commerce',
  mustChangePassword: false,
  attendanceDeviceApproved: true,
  employeeId: 'EMP-2026-41',
);

List<Override> _teacherOverrides(_FakeTeacherRepository repo) => [
  authProvider.overrideWith((ref) => _FakeAuthController(_teacherUser)),
  teacherRepositoryProvider.overrideWithValue(repo),
  appMetadataProvider.overrideWith(
    (ref) async => const AppMetadata(
      versionName: '1.0.0',
      buildNumber: '42',
      packageName: 'com.blumark.blumark.teacher',
    ),
  ),
];

Widget _wrapRouter({
  required String initialLocation,
  required _FakeTeacherRepository repo,
  required Brightness brightness,
  double textScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
  List<Override> extraOverrides = const [],
}) {
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/teacher',
        builder: (_, _) => const TeacherDashboardScreen(),
      ),
      GoRoute(
        path: '/teacher/classes',
        builder: (_, _) => const TeacherClassesScreen(),
      ),
      GoRoute(
        path: '/teacher/classes/:classId',
        builder: (_, _) => const ClassDetailsScreen(),
      ),
      GoRoute(
        path: '/teacher/classes/:classId/students',
        builder: (_, _) => const ClassStudentsScreen(),
      ),
      GoRoute(
        path: '/teacher/classes/:classId/students/:studentId',
        builder: (_, _) => const StudentDetailsScreen(),
      ),
      GoRoute(
        path: '/teacher/students',
        builder: (_, _) => const StudentDirectoryScreen(),
      ),
      GoRoute(
        path: '/teacher/attendance',
        builder: (_, _) => const TeacherAttendanceScreen(),
      ),
      GoRoute(
        path: '/teacher/attendance/create',
        builder: (_, _) => const CreateAttendanceSessionScreen(),
      ),
      GoRoute(
        path: '/teacher/attendance/active/:sessionId',
        builder: (_, _) => const ActiveAttendanceScreen(),
      ),
      GoRoute(
        path: '/teacher/attendance/history',
        builder: (_, _) => const AttendanceHistoryScreen(),
      ),
      GoRoute(
        path: '/teacher/attendance/sessions/:sessionId',
        builder: (_, _) => const AttendanceSessionDetailsScreen(),
      ),
      GoRoute(
        path: '/teacher/timetable',
        builder: (_, _) => const TeacherTimetableScreen(),
      ),
      GoRoute(
        path: '/teacher/materials',
        builder: (_, _) => const TeacherMaterialsScreen(),
      ),
      GoRoute(
        path: '/teacher/materials/upload',
        builder: (_, _) => const UploadMaterialScreen(),
      ),
      GoRoute(
        path: '/teacher/notifications',
        builder: (_, _) => const TeacherNotificationsScreen(),
      ),
      GoRoute(
        path: '/teacher/profile',
        builder: (_, _) => const TeacherProfileScreen(),
      ),
      GoRoute(
        path: '/teacher/profile/edit',
        builder: (_, _) => const EditTeacherProfileScreen(),
      ),
      GoRoute(
        path: '/teacher/settings',
        builder: (_, _) => const TeacherSettingsScreen(),
      ),
      GoRoute(
        path: '/teacher/settings/password',
        builder: (_, _) => const ChangePasswordScreen(fromSettings: true),
      ),
      GoRoute(
        path: '/teacher/help',
        builder: (_, _) => const TeacherHelpScreen(),
      ),
    ],
  );

  return ProviderScope(
    overrides: [..._teacherOverrides(repo), ...extraOverrides],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: teacherTheme(Brightness.light),
      darkTheme: teacherTheme(Brightness.dark),
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      routerConfig: router,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: viewInsets,
          ),
          child: child!,
        );
      },
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const storageChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  final mockStorage = <String, String>{};

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, (call) async {
          final args = call.arguments as Map?;
          final key = args?['key']?.toString();
          switch (call.method) {
            case 'read':
              return key == null ? null : mockStorage[key];
            case 'write':
              if (key != null && args?['value'] != null) {
                mockStorage[key] = args!['value'].toString();
              }
              return null;
            case 'delete':
              if (key != null) mockStorage.remove(key);
              return null;
            default:
              return null;
          }
        });
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, null);
  });

  for (final brightness in Brightness.values) {
    testWidgets('Teacher menu opens and routes in ${brightness.name} mode', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrapRouter(
          initialLocation: '/teacher',
          repo: _FakeTeacherRepository(),
          brightness: brightness,
          textScale: 1.6,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      final drawer = find.byType(Drawer);
      expect(drawer, findsOneWidget);
      expect(tester.getRect(drawer).right, 320);
      final logo = find.byKey(const ValueKey('drawer-logo'));
      final logoBounds = tester.getRect(logo);
      final image = find.descendant(of: logo, matching: find.byType(Image));
      final imageBounds = tester.getRect(image);
      expect(logoBounds.size, const Size.square(36));
      expect(logoBounds.contains(imageBounds.topLeft), isTrue);
      expect(logoBounds.contains(imageBounds.bottomRight), isTrue);
      expect(tester.widget<Image>(image).fit, BoxFit.contain);
      final scrollable = find.descendant(
        of: drawer,
        matching: find.byType(Scrollable),
      );
      expect(
        find.descendant(of: drawer, matching: find.text('Vijay Kumar Sharma')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Close menu'));
      await tester.pumpAndSettle();
      expect(drawer, findsNothing);

      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.descendant(of: drawer, matching: find.text('Help & support')).hitTestable(),
        250,
        scrollable: scrollable,
      );
      await tester.tap(
        find.descendant(of: drawer, matching: find.text('Help & support')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TeacherHelpScreen), findsOneWidget);
      expect(drawer, findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(TeacherDashboardScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  test('Teacher design tokens, default theme & safe display formatting', () async {
    const light = TeacherPalette(Brightness.light);
    const dark = TeacherPalette(Brightness.dark);

    expect(light.brandAccent, const Color(0xFF21C2BC));
    expect(light.background, const Color(0xFFEDF6F8));
    expect(light.surface, const Color(0xFFFFFFFF));
    expect(light.secondarySurface, const Color(0xFFD9F3F0));
    expect(light.textPrimary, const Color(0xFF102A43));
    expect(light.textSecondary, const Color(0xFF64748B));
    expect(light.primaryAction, const Color(0xFF0F766E));
    expect(light.border, const Color(0xFFD4E5E8));

    expect(dark.background, const Color(0xFF0B1120));
    expect(dark.surface, const Color(0xFF111E2E));
    expect(dark.elevatedSurface, const Color(0xFF162A38));
    expect(dark.textPrimary, const Color(0xFFF1F5F9));
    expect(dark.textSecondary, const Color(0xFF94A3B8));
    expect(dark.primaryAction, const Color(0xFF0D9488));
    expect(dark.brandAccent, const Color(0xFF21C2BC));
    expect(dark.border, const Color(0xFF243746));

    expect(teacherDisplayName('vijay kumar sharma'), 'Vijay Kumar Sharma');
    expect(
      teacherDisplayName('ARTIFICIAL INTELLIGENCE'),
      'Artificial Intelligence',
    );
    expect(teacherDisplayName('DBMS & IOT'), 'DBMS & IoT');
    expect(
      teacherDisplayName('THIRD YEAR COMPUTER SCIENCE'),
      'Third Year Computer Science',
    );

    mockStorage.clear();
    expect(await loadTeacherTheme(), ThemeMode.light);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(teacherThemeProvider), ThemeMode.light);
    await container.read(teacherThemeProvider.notifier).select(ThemeMode.dark);
    expect(container.read(teacherThemeProvider), ThemeMode.dark);
    expect(await loadTeacherTheme(), ThemeMode.dark);
  });

  for (final size in [const Size(360, 780), const Size(430, 932)]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      testWidgets(
        'Teacher core tabs & secondary routes render cleanly (${size.width.toInt()}px, ${brightness.name})',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final repo = _FakeTeacherRepository();

          for (final route in [
            '/teacher',
            '/teacher/classes',
            '/teacher/classes/cls-1',
            '/teacher/classes/cls-1/students',
            '/teacher/classes/cls-1/students/stu-1',
            '/teacher/students',
            '/teacher/attendance',
            '/teacher/attendance/create',
            '/teacher/attendance/active/sess-live-1',
            '/teacher/attendance/history',
            '/teacher/attendance/sessions/sess-ended-1',
            '/teacher/timetable',
            '/teacher/materials',
            '/teacher/notifications',
            '/teacher/profile',
            '/teacher/settings',
            '/teacher/help',
          ]) {
            await tester.pumpWidget(
              _wrapRouter(
                initialLocation: route,
                repo: repo,
                brightness: brightness,
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 200));
            expect(
              tester.takeException(),
              isNull,
              reason: 'Unexpected layout/render exception on $route',
            );
          }
        },
      );
    }
  }

  testWidgets(
    'Teacher active session displays long code & 24-student roster without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeTeacherRepository();
      await tester.pumpWidget(
        _wrapRouter(
          initialLocation: '/teacher/attendance/active/sess-live-1',
          repo: repo,
          brightness: Brightness.light,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('TYCS2026558321'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Karan Yadav'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Karan Yadav'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Teacher Settings shows 3 theme previews, About BluMark metadata, and Change Password contrast',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeTeacherRepository();
      await tester.pumpWidget(
        _wrapRouter(
          initialLocation: '/teacher/settings',
          repo: repo,
          brightness: Brightness.dark,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('System'), findsOneWidget);
      expect(find.textContaining('v1.0.0 (Build 42)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _wrapRouter(
          initialLocation: '/teacher/settings/password',
          repo: repo,
          brightness: Brightness.dark,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Teacher form screens handle 1.4x text scale and keyboard viewInsets cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeTeacherRepository();
      for (final route in [
        '/teacher/attendance/create',
        '/teacher/materials/upload',
        '/teacher/profile/edit',
      ]) {
        await tester.pumpWidget(
          _wrapRouter(
            initialLocation: route,
            repo: repo,
            brightness: Brightness.light,
            textScale: 1.4,
            viewInsets: const EdgeInsets.only(bottom: 280),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow with 1.4x text scale & keyboard on $route',
        );
      }
    },
  );

  testWidgets(
    'Teacher screens handle loading, empty, and error states gracefully',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeTeacherRepository();

      // Loading state on Dashboard
      await tester.pumpWidget(
        KeyedSubtree(
          key: const ValueKey('teacher-loading'),
          child: _wrapRouter(
            initialLocation: '/teacher',
            repo: repo,
            brightness: Brightness.light,
            extraOverrides: [
              teacherDashboardProvider.overrideWith(
                (ref) => Completer<Map<String, dynamic>>().future,
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Empty state on Classes
      await tester.pumpWidget(
        KeyedSubtree(
          key: const ValueKey('teacher-empty'),
          child: _wrapRouter(
            initialLocation: '/teacher/classes',
            repo: repo,
            brightness: Brightness.light,
            extraOverrides: [
              teacherAssignedClassesProvider.overrideWith(
                (ref) async => {'classes': const []},
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('No classes assigned'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Error state on Classes
      await tester.pumpWidget(
        KeyedSubtree(
          key: const ValueKey('teacher-error'),
          child: _wrapRouter(
            initialLocation: '/teacher/classes',
            repo: repo,
            brightness: Brightness.dark,
            extraOverrides: [
              teacherAssignedClassesProvider.overrideWith(
                (ref) => Future<Map<String, dynamic>>.error(
                  StateError('Network unreachable'),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Retry'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
