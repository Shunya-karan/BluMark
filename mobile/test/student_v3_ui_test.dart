import 'package:blumark/core/network/api_client.dart';
import 'package:blumark/core/services/app_metadata_service.dart';
import 'package:blumark/core/storage/secure_storage_service.dart';
import 'package:blumark/core/theme/student_theme.dart';
import 'package:blumark/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:blumark/features/auth/data/repositories/auth_repository.dart';
import 'package:blumark/features/auth/domain/entities/auth_user.dart';
import 'package:blumark/features/auth/presentation/providers/auth_provider.dart';
import 'package:blumark/features/auth/presentation/screens/change_password_screen.dart';
import 'package:blumark/features/student/attendance/screens/attendance_screen.dart';
import 'package:blumark/features/student/attendance/screens/student_nearby_sessions_screen.dart';
import 'package:blumark/features/student/data/student_remote_data_source.dart';
import 'package:blumark/features/student/data/student_repository.dart';
import 'package:blumark/features/student/device/screens/device_information_screen.dart';
import 'package:blumark/features/student/fees/screens/student_fees_screen.dart';
import 'package:blumark/features/student/notifications/screens/notifications_screen.dart';
import 'package:blumark/features/student/presentation/student_shell.dart';
import 'package:blumark/features/student/presentation/widgets/student_ui.dart';
import 'package:blumark/features/student/profile/screens/edit_student_profile_screen.dart';
import 'package:blumark/features/student/profile/screens/student_preferences_screen.dart';
import 'package:blumark/features/student/profile/widgets/profile_header.dart';
import 'package:blumark/features/student/providers/student_providers.dart';
import 'package:blumark/features/student/study_materials/screens/study_materials_screen.dart';
import 'package:blumark/features/student/subjects/screens/subjects_screen.dart';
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

class _FakeStudentRepository extends StudentRepository {
  _FakeStudentRepository()
    : super(StudentRemoteDataSource(ApiClient(), SecureStorageService()));

  final List<String> readIds = [];
  bool markedAllRead = false;
  String? lastUpdatedName;
  String? lastUpdatedPhone;

  static final DateTime _now = DateTime.now();

  static final _studentProfile = <String, dynamic>{
    'id': 'stu-1',
    'fullName': 'karan yadav',
    'email': 'karanyad9073@gmail.com',
    'phone': '7039231124',
    'studentNumber': 'STU-2026-01',
    'institution': {
      'id': 'inst-1',
      'name': 'Vivekananda Education Society College Of Arts Science And Commerce',
      'shortName': 'VESASC',
    },
    'enrollments': [
      {
        'schoolClass': {
          'id': 'cls-1',
          'name': 'THIRD YEAR COMPUTER SCIENCE',
          'semester': 5,
        },
      },
    ],
  };

  static final _subjects = <Map<String, dynamic>>[
    {
      'subject': {
        'id': 'sub-ai',
        'name': 'ARTIFICIAL INTELLIGENCE',
        'code': 'CS-501',
      },
      'teacher': {'fullName': 'vijay', 'email': 'vijay@ves.ac.in'},
    },
    {
      'subject': {
        'id': 'sub-dbms',
        'name': 'DATABASE MANAGEMENT SYSTEMS & DBMS LAB',
        'code': 'CS-502',
      },
      'teacher': {'fullName': 'ananya sharma', 'email': 'ananya@ves.ac.in'},
    },
    {
      'subject': {
        'id': 'sub-cn',
        'name': 'COMPUTER NETWORKS AND IOT',
        'code': 'CS-503',
      },
      'teacher': {'fullName': 'rohan kulkarni', 'email': 'rohan@ves.ac.in'},
    },
  ];

  static final _notifications = <Map<String, dynamic>>[
    {
      'id': 'n-1',
      'title': 'hello',
      'body': 'hii',
      'type': 'ANNOUNCEMENT',
      'createdAt': _now.subtract(const Duration(minutes: 18)).toIso8601String(),
      'readAt': null,
    },
    {
      'id': 'n-2',
      'title': 'GREETING',
      'body': 'HELLO EVERYONE , YOUR WELCOME TO BLUMARK!!',
      'type': 'GENERAL',
      'createdAt': _now.subtract(const Duration(days: 6)).toIso8601String(),
      'readAt': _now.subtract(const Duration(days: 5)).toIso8601String(),
    },
    {
      'id': 'n-3',
      'title': 'Lab Timetable Update',
      'body': 'AI practical batch B moved to Lab 302 for Friday morning.',
      'type': 'TIMETABLE',
      'createdAt': _now.subtract(const Duration(hours: 3)).toIso8601String(),
      'readAt': null,
    },
  ];

  static final _records = <Map<String, dynamic>>[
    {
      'id': 'rec-1',
      'status': 'PRESENT',
      'markedAt': _now.toIso8601String(),
      'session': {
        'startedAt': _now.subtract(const Duration(hours: 2)).toIso8601String(),
        'subject': {'id': 'sub-ai', 'name': 'ARTIFICIAL INTELLIGENCE', 'code': 'CS-501'},
        'teacher': {'fullName': 'vijay'},
      },
    },
    {
      'id': 'rec-2',
      'status': 'EXCUSED',
      'markedAt': _now.subtract(const Duration(days: 2)).toIso8601String(),
      'session': {
        'startedAt': _now.subtract(const Duration(days: 2, hours: 1)).toIso8601String(),
        'subject': {'id': 'sub-dbms', 'name': 'DATABASE MANAGEMENT SYSTEMS & DBMS LAB', 'code': 'CS-502'},
        'teacher': {'fullName': 'ananya sharma'},
      },
    },
    {
      'id': 'rec-3',
      'status': 'LATE',
      'markedAt': _now.subtract(const Duration(days: 2)).toIso8601String(),
      'session': {
        'startedAt': _now.subtract(const Duration(days: 2, hours: 3)).toIso8601String(),
        'subject': {'id': 'sub-cn', 'name': 'COMPUTER NETWORKS AND IOT', 'code': 'CS-503'},
        'teacher': {'fullName': 'rohan kulkarni'},
      },
    },
    {
      'id': 'rec-4',
      'status': 'ABSENT',
      'markedAt': _now.subtract(const Duration(days: 4)).toIso8601String(),
      'session': {
        'startedAt': _now.subtract(const Duration(days: 4, hours: 2)).toIso8601String(),
        'subject': {'id': 'sub-ai', 'name': 'ARTIFICIAL INTELLIGENCE', 'code': 'CS-501'},
        'teacher': {'fullName': 'vijay'},
      },
    },
  ];

  @override
  Future<Map<String, dynamic>> feeAssignments(
    int page, {
    String? academicYear,
  }) async => {
    'assignments': [
      {
        'id': 'sample-assignment',
        'academicYear': '2026-2027',
        'snapshot': {'name': 'Annual tuition'},
      },
    ],
    'hasMore': false,
  };

  @override
  Future<Map<String, dynamic>> feeAssignment(String id) async => {
    'academicYear': '2026-2027',
    'currency': 'INR',
    'snapshot': {'name': 'Annual tuition', 'items': <Object>[]},
    'status': 'PARTIALLY_PAID',
    'originalMinor': 2500000,
    'payableMinor': 2500000,
    'paidMinor': 1000000,
    'outstandingMinor': 1500000,
    'overdueMinor': 0,
    'installments': [
      {
        'label': 'First installment',
        'dueOn': '2026-12-08T00:00:00.000Z',
        'payableMinor': 2500000,
        'paidMinor': 1000000,
        'outstandingMinor': 1500000,
      }
    ],
  };

  @override
  Future<Map<String, dynamic>> dashboard() async => {
    'profile': _studentProfile,
    'institution': _studentProfile['institution'],
    'enrollment': (_studentProfile['enrollments'] as List).first,
    'attendance': {
      'presentSessions': 19,
      'absentSessions': 5,
      'lateSessions': 1,
      'totalSessions': 24,
      'attendancePercentage': 79.2,
    },
    'upcomingTimetable': [
      {
        'id': 'slot-1',
        'weekday': _now.weekday,
        'startTime': '09:30',
        'endTime': '10:30',
        'room': 'Room 403',
        'nextOccurrence': _now.add(const Duration(hours: 1)).toIso8601String(),
        'subject': {'id': 'sub-ai', 'name': 'ARTIFICIAL INTELLIGENCE', 'code': 'CS-501'},
        'teacher': {'fullName': 'vijay'},
      },
      {
        'id': 'slot-2',
        'weekday': _now.weekday,
        'startTime': '11:00',
        'endTime': '12:00',
        'room': 'Lab 302',
        'nextOccurrence': _now.add(const Duration(hours: 3)).toIso8601String(),
        'subject': {'id': 'sub-dbms', 'name': 'DATABASE MANAGEMENT SYSTEMS & DBMS LAB', 'code': 'CS-502'},
        'teacher': {'fullName': 'ananya sharma'},
      },
    ],
    'latestNotifications': _notifications,
  };

  @override
  Future<Map<String, dynamic>> attendanceSummary() async => {
    'presentSessions': 19,
    'absentSessions': 5,
    'lateSessions': 1,
    'excusedSessions': 1,
    'totalSessions': 24,
    'attendancePercentage': 79.2,
    'subjects': [
      {
        'subjectId': 'sub-ai',
        'subjectName': 'ARTIFICIAL INTELLIGENCE',
        'subjectCode': 'CS-501',
        'presentSessions': 8,
        'absentSessions': 2,
        'lateSessions': 1,
        'excusedSessions': 0,
        'totalSessions': 10,
        'attendancePercentage': 80.0,
      },
      {
        'subjectId': 'sub-dbms',
        'subjectName': 'DATABASE MANAGEMENT SYSTEMS & DBMS LAB',
        'subjectCode': 'CS-502',
        'presentSessions': 6,
        'absentSessions': 1,
        'lateSessions': 0,
        'excusedSessions': 1,
        'totalSessions': 7,
        'attendancePercentage': 85.7,
      },
      {
        'subjectId': 'sub-cn',
        'subjectName': 'COMPUTER NETWORKS AND IOT',
        'subjectCode': 'CS-503',
        'presentSessions': 5,
        'absentSessions': 2,
        'lateSessions': 1,
        'excusedSessions': 0,
        'totalSessions': 7,
        'attendancePercentage': 71.4,
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> attendanceHistory({
    int page = 1,
    String? status,
    String? subjectId,
    DateTime? from,
    DateTime? to,
  }) async {
    final filtered = _records.where((rec) {
      if (status != null && rec['status'] != status) return false;
      final session = rec['session'] as Map<String, dynamic>;
      final sub = session['subject'] as Map<String, dynamic>;
      if (subjectId != null && sub['id'] != subjectId) return false;
      return true;
    }).toList();
    return {'records': filtered};
  }

  @override
  Future<Map<String, dynamic>> timetable() async => {
    'slots': [
      {
        'id': 'slot-1',
        'weekday': _now.weekday,
        'startTime': '09:30',
        'endTime': '10:30',
        'room': 'Room 403',
        'subject': {'id': 'sub-ai', 'name': 'ARTIFICIAL INTELLIGENCE', 'code': 'CS-501'},
        'teacher': {'fullName': 'vijay'},
      },
      {
        'id': 'slot-2',
        'weekday': _now.weekday,
        'startTime': '11:00',
        'endTime': '12:00',
        'room': 'Lab 302',
        'subject': {'id': 'sub-dbms', 'name': 'DATABASE MANAGEMENT SYSTEMS & DBMS LAB', 'code': 'CS-502'},
        'teacher': {'fullName': 'ananya sharma'},
      },
      {
        'id': 'slot-3',
        'weekday': (_now.weekday % 7) + 1,
        'startTime': '14:00',
        'endTime': '15:00',
        'room': 'Room 204',
        'subject': {'id': 'sub-cn', 'name': 'COMPUTER NETWORKS AND IOT', 'code': 'CS-503'},
        'teacher': {'fullName': 'rohan kulkarni'},
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> subjects() async => {'subjects': _subjects};

  @override
  Future<Map<String, dynamic>> materials({String? search, String? subjectId}) async {
    final items = [
      {
        'id': 'mat-1',
        'title': 'Module 1: Heuristic Search & A* Notes',
        'description': 'Lecture slides and worked numerical examples covering informed search strategies.',
        'fileName': 'unit1_heuristic_search.pdf',
        'fileType': 'pdf',
        'mimeType': 'application/pdf',
        'fileSize': 2485120,
        'createdAt': _now.subtract(const Duration(days: 2)).toIso8601String(),
        'classSubject': {
          'subject': {'id': 'sub-ai', 'name': 'ARTIFICIAL INTELLIGENCE', 'code': 'CS-501'},
        },
        'subject': {'id': 'sub-ai', 'name': 'ARTIFICIAL INTELLIGENCE', 'code': 'CS-501'},
      },
      {
        'id': 'mat-2',
        'title': 'Normalization & BCNF Worksheet',
        'description': 'Practice problems on functional dependencies and lossless decomposition.',
        'fileName': 'bcnf_practice_sheet.docx',
        'fileType': 'doc',
        'mimeType': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'fileSize': 485120,
        'createdAt': _now.subtract(const Duration(days: 5)).toIso8601String(),
        'classSubject': {
          'subject': {'id': 'sub-dbms', 'name': 'DATABASE MANAGEMENT SYSTEMS & DBMS LAB', 'code': 'CS-502'},
        },
        'subject': {'id': 'sub-dbms', 'name': 'DATABASE MANAGEMENT SYSTEMS & DBMS LAB', 'code': 'CS-502'},
      },
    ];
    final filtered = items.where((item) {
      final sub = item['subject'] as Map<String, dynamic>;
      if (subjectId != null && sub['id'] != subjectId) return false;
      if (search != null && search.isNotEmpty) {
        final q = search.toLowerCase();
        return item['title'].toString().toLowerCase().contains(q) ||
            item['description'].toString().toLowerCase().contains(q);
      }
      return true;
    }).toList();
    return {'materials': filtered};
  }

  @override
  Future<Map<String, dynamic>> notifications({bool unreadOnly = false}) async {
    final list = unreadOnly
        ? _notifications.where((n) => n['readAt'] == null).toList()
        : _notifications;
    return {
      'notifications': list,
      'pagination': {'total': list.length},
    };
  }

  @override
  Future<void> readNotification(String id) async {
    readIds.add(id);
  }

  @override
  Future<void> readAllNotifications() async {
    markedAllRead = true;
  }

  @override
  Future<Map<String, dynamic>> profile() async => _studentProfile;

  @override
  Future<Map<String, dynamic>> updateProfile({
    required String fullName,
    String? phone,
  }) async {
    lastUpdatedName = fullName;
    lastUpdatedPhone = phone;
    return {..._studentProfile, 'fullName': fullName, 'phone': phone};
  }

  String? lastReplacementReason;

  @override
  Future<Map<String, dynamic>> device() async => {
    'attendanceDeviceApproved': true,
    'activeDevice': {
      'id': 'dev-123',
      'deviceIdentifier': 'PIXEL-8A-HASH-9876543210',
      'approvedAt': _now.subtract(const Duration(days: 30)).toIso8601String(),
    },
    'pendingDevice': null,
  };

  @override
  Future<Map<String, dynamic>> requestReplacement(String id, String reason) async {
    lastReplacementReason = reason;
    return {'requested': true};
  }
}

const _testUser = AuthUser(
  id: 'stu-1',
  fullName: 'karan yadav',
  email: 'karanyad9073@gmail.com',
  role: 'STUDENT',
  institutionId: 'inst-1',
  institutionName: 'Vivekananda Education Society College Of Arts Science And Commerce',
  mustChangePassword: false,
  studentNumber: 'STU-2026-01',
  attendanceDeviceApproved: true,
  attendanceDeviceId: 'dev-123',
);

Widget _harness({
  required Widget child,
  required _FakeStudentRepository repo,
  Brightness brightness = Brightness.light,
  ThemeMode themeMode = ThemeMode.light,
  double textScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
}) {
  return ProviderScope(
    overrides: [
      studentRepositoryProvider.overrideWithValue(repo),
      authProvider.overrideWith((ref) => _FakeAuthController(_testUser)),
      initialStudentTheme.overrideWithValue(themeMode),
      appMetadataProvider.overrideWith(
        (ref) async => const AppMetadata(
          versionName: '1.4.2',
          buildNumber: '42',
          packageName: 'com.blumark.blumark.student',
        ),
      ),
    ],
    child: Consumer(
      builder: (context, ref, _) {
        final mode = ref.watch(studentThemeProvider);
        return MaterialApp(
          theme: studentTheme(Brightness.light),
          darkTheme: studentTheme(Brightness.dark),
          themeMode: mode == ThemeMode.system ? (brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light) : mode,
          builder: (context, inner) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(textScale),
                viewInsets: viewInsets,
              ),
              child: inner!,
            );
          },
          home: child,
        );
      },
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const bleMethods = MethodChannel('blumark/ble/methods');
  const secureStorageChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(bleMethods, (call) async {
          switch (call.method) {
            case 'getDeviceStatus':
              return <String, dynamic>{
                'bluetoothOn': true,
                'bluetoothPermissionGranted': true,
                'locationRequired': true,
                'locationOn': true,
                'locationPermissionGranted': true,
              };
            case 'requestPermissions':
              return true;
            default:
              return null;
          }
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, (call) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(bleMethods, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, null);
  });

  group('Presentation formatting helpers', () {
    test('studentDisplayName formats names and titles while preserving acronyms', () {
      expect(studentDisplayName('karan yadav'), 'Karan Yadav');
      expect(studentDisplayName('vijay'), 'Vijay');
      expect(studentDisplayName('ARTIFICIAL INTELLIGENCE'), 'Artificial Intelligence');
      expect(studentDisplayName('THIRD YEAR COMPUTER SCIENCE'), 'Third Year Computer Science');
      expect(
        studentDisplayName('DATABASE MANAGEMENT SYSTEMS & DBMS LAB'),
        'Database Management Systems & DBMS Lab',
      );
      expect(studentDisplayName('COMPUTER NETWORKS AND IOT'), 'Computer Networks and IoT');
      expect(studentDisplayName('CS-501 AI ML LAB'), 'CS-501 AI ML Lab');
    });

    test('studentRelativeTime formats recent and older timestamps cleanly', () {
      final now = DateTime.now();
      expect(studentRelativeTime(now.subtract(const Duration(seconds: 20)).toIso8601String()), 'Just now');
      expect(studentRelativeTime(now.subtract(const Duration(minutes: 15)).toIso8601String()), '15m ago');
      final fourHoursAgo = now.subtract(const Duration(hours: 4));
      final sameDay = DateUtils.isSameDay(now, fourHoursAgo);
      expect(studentRelativeTime(fourHoursAgo.toIso8601String()), sameDay ? '4h ago' : 'Yesterday');
      expect(studentRelativeTime(now.subtract(const Duration(days: 1)).toIso8601String()), 'Yesterday');
    });
  });

  group('BluMark Student V3 screens across sizes, themes & scaling', () {
    for (final size in const [Size(360, 780), Size(430, 932)]) {
      for (final brightness in const [Brightness.light, Brightness.dark]) {
        testWidgets(
          'StudentShell dashboard & tabs render cleanly (${size.width.toInt()}px, ${brightness.name})',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final repo = _FakeStudentRepository();
            await tester.pumpWidget(
              _harness(
                repo: repo,
                brightness: brightness,
                themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
                child: const StudentShell(),
              ),
            );
            await tester.pumpAndSettle();

            // Dashboard checks: formatted names, metrics, no errors
            expect(find.text('Karan Yadav'), findsOneWidget);
            expect(find.text('79.2%'), findsOneWidget);
            expect(find.text('Mark attendance'), findsOneWidget);
            expect(find.text('Artificial Intelligence'), findsWidgets);
            expect(tester.takeException(), isNull);

            // Tap Attendance tab
            await tester.tap(find.text('Attendance'));
            await tester.pumpAndSettle();
            expect(find.text('Subject analytics'), findsOneWidget);
            expect(find.text('Attendance history'), findsOneWidget);
            expect(tester.takeException(), isNull);

            // Tap Nearby BLE tab
            await tester.tap(find.text('Scan'));
            await tester.pumpAndSettle();
            expect(find.text('Start scanning'), findsOneWidget);
            expect(tester.takeException(), isNull);

            // Tap Timetable tab
            await tester.tap(find.text('Timetable'));
            await tester.pumpAndSettle();
            expect(find.text('Timetable'), findsWidgets);
            expect(tester.takeException(), isNull);

            await tester.tap(find.text('Menu'));
            await tester.pumpAndSettle();
            final drawer = find.byType(Drawer);
            expect(drawer, findsOneWidget);
            expect(tester.getRect(drawer).right, size.width);
            expect(
              find.descendant(of: drawer, matching: find.text('Karan Yadav')),
              findsOneWidget,
            );

            final menuScroll = find.descendant(
              of: drawer,
              matching: find.byType(Scrollable),
            );
            final help = find.descendant(
              of: drawer,
              matching: find.text('Help & support'),
            );
            await tester.scrollUntilVisible(
              help.hitTestable(),
              240,
              scrollable: menuScroll,
            );
            await tester.pumpAndSettle();
            expect(help.hitTestable(), findsOneWidget);

            final profileLink = find.descendant(
              of: drawer,
              matching: find.text('View profile'),
            );
            await tester.scrollUntilVisible(
              profileLink.hitTestable(),
              -240,
              scrollable: menuScroll,
            );
            await tester.pumpAndSettle();
            await tester.tap(profileLink);
            await tester.pumpAndSettle();
            expect(drawer, findsNothing);
            final headerFinder = find.byType(ProfileHeader);
            expect(headerFinder, findsOneWidget);
            final headerBox = tester.getRect(headerFinder);
            expect(headerBox.top, greaterThanOrEqualTo(0));
            expect(headerBox.height, greaterThan(140));
            // Long institution wraps naturally
            expect(
              find.text('Vivekananda Education Society College of Arts Science and Commerce'),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('Student menu opens a routed screen and returns to its tab', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: '/student',
        routes: [
          GoRoute(
            path: '/student',
            builder: (_, _) => const StudentShell(),
            routes: [
              GoRoute(
                path: 'subjects',
                builder: (_, _) => const SubjectsScreen(),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentRepositoryProvider.overrideWithValue(_FakeStudentRepository()),
            authProvider.overrideWith((ref) => _FakeAuthController(_testUser)),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            theme: studentTheme(Brightness.light),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bottomBar = find.byType(NavigationBar);
      await tester.tap(
        find.descendant(of: bottomBar, matching: find.text('Timetable')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      final drawer = find.byType(Drawer);
      final subjects = find.descendant(
        of: drawer,
        matching: find.text('My subjects'),
      );
      await tester.ensureVisible(subjects);
      await tester.pumpAndSettle();
      await tester.tap(subjects);
      await tester.pumpAndSettle();
      expect(find.byType(SubjectsScreen), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();
      expect(drawer, findsNothing);
      expect(tester.widget<NavigationBar>(bottomBar).selectedIndex, 3);
      expect(tester.takeException(), isNull);
    });

    testWidgets('My Fees displays the read-only balance in both themes', (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        await tester.pumpWidget(
          KeyedSubtree(
            key: ValueKey(mode),
            child: _harness(
              repo: _FakeStudentRepository(),
              child: const StudentFeesScreen(assignmentId: 'sample-assignment'),
              themeMode: mode,
              textScale: 1.35,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Annual tuition'), findsOneWidget);
        expect(find.text('Partially paid'), findsWidgets);
        expect(find.text('₹15,000.00'), findsWidgets);
        expect(find.text('Pay now'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Attendance screen opens info dialog and advanced filters sheet cleanly', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeStudentRepository();
      await tester.pumpWidget(
        _harness(
          repo: repo,
          child: AttendanceScreen(onNavigateToNearby: () {}),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('How attendance is calculated'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Present, Late, or Excused'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Filter attendance'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Present').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Settings screen displays 3 theme preview cards and real app metadata', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeStudentRepository();
      await tester.pumpWidget(
        _harness(
          repo: repo,
          child: const StudentPreferencesScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('System'), findsOneWidget);
      expect(find.textContaining('v1.4.2 (Build 42)'), findsOneWidget);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Notifications screen preserves original institution messages and supports Unread filter', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeStudentRepository();
      await tester.pumpWidget(
        _harness(
          repo: repo,
          child: const NotificationsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Original institution text preserved verbatim!
      expect(find.text('hello'), findsOneWidget);
      expect(find.text('hii'), findsOneWidget);
      expect(find.text('GREETING'), findsOneWidget);
      expect(find.text('HELLO EVERYONE , YOUR WELCOME TO BLUMARK!!'), findsOneWidget);

      // Filter by Unread
      await tester.tap(find.textContaining('Unread'));
      await tester.pumpAndSettle();
      expect(find.text('GREETING'), findsNothing);
      expect(find.text('hello'), findsOneWidget);

      // Tap notification to open detail sheet and trigger read API
      await tester.tap(find.text('hello'));
      await tester.pumpAndSettle();
      expect(repo.readIds, contains('n-1'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Subjects, Study Materials, Device Info, and Edit Profile handle large text scale and keyboard insets', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeStudentRepository();

      await tester.pumpWidget(
        _harness(repo: repo, textScale: 1.5, child: const SubjectsScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Artificial Intelligence'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _harness(
          repo: repo,
          textScale: 1.3,
          viewInsets: const EdgeInsets.only(bottom: 260),
          child: const StudyMaterialsScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Module 1: Heuristic Search & A* Notes'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _harness(repo: repo, child: const DeviceInformationScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Approved attendance device'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _harness(
          repo: repo,
          viewInsets: const EdgeInsets.only(bottom: 280),
          child: const EditStudentProfileScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit profile'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _harness(
          repo: repo,
          viewInsets: const EdgeInsets.only(bottom: 260),
          child: const StudentNearbySessionsScreen(embedded: false),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nearby attendance'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _harness(
          repo: repo,
          textScale: 1.4,
          child: const StudentHelpScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Help centre'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ProfileHeader centers content even with short text', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: studentTheme(Brightness.light),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ProfileHeader(
                name: 'Ali',
                studentNumber: 'S1',
                academicDetails: 'CS · 1',
                onEdit: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final headerRect = tester.getRect(find.byType(ProfileHeader));
      final nameRect = tester.getRect(find.text('Ali'));
      final editRect = tester.getRect(find.text('Edit profile'));
      expect((nameRect.center.dx - headerRect.center.dx).abs(), lessThan(2.0));
      expect((editRect.center.dx - headerRect.center.dx).abs(), lessThan(12.0));
    });

    testWidgets('ChangePasswordScreen back button is high-contrast in dark mode', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeStudentRepository();
      await tester.pumpWidget(
        _harness(
          repo: repo,
          brightness: Brightness.dark,
          themeMode: ThemeMode.dark,
          child: const ChangePasswordScreen(fromSettings: true),
        ),
      );
      await tester.pumpAndSettle();

      final backText = tester.widget<Text>(find.text('Back'));
      final backIcon = tester.widget<Icon>(find.byIcon(Icons.arrow_back_rounded));
      final darkPalette = StudentPalette(Brightness.dark);
      expect(backText.style?.color, darkPalette.textPrimary);
      expect(backIcon.color, darkPalette.textPrimary);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Device replacement dialog submits cleanly without TextEditingController disposal crash', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeStudentRepository();
      await tester.pumpWidget(
        _harness(repo: repo, child: const DeviceInformationScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Request replacement with this device'));
      await tester.pumpAndSettle();

      // Validation blocks < 3 chars
      await tester.tap(find.text('Submit request'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a reason with at least 3 characters.'), findsOneWidget);

      // Valid submission closes dialog and runs requestReplacement without controller disposal crash
      await tester.enterText(find.byType(TextFormField), 'Upgraded to a new Android phone');
      await tester.tap(find.text('Submit request'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(repo.lastReplacementReason, 'Upgraded to a new Android phone');
      expect(tester.takeException(), isNull);
    });

    test('Default Student appearance is ThemeMode.light', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(initialStudentTheme), ThemeMode.light);
      expect(container.read(studentThemeProvider), ThemeMode.light);
      expect(await loadStudentTheme(), ThemeMode.light);
    });
  });
}
