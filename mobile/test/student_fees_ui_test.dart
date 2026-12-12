import 'package:blumark/core/network/api_client.dart';
import 'package:blumark/core/storage/secure_storage_service.dart';
import 'package:blumark/core/theme/student_theme.dart';
import 'package:blumark/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:blumark/features/auth/data/repositories/auth_repository.dart';
import 'package:blumark/features/auth/domain/entities/auth_user.dart';
import 'package:blumark/features/auth/presentation/providers/auth_provider.dart';
import 'package:blumark/features/student/data/student_remote_data_source.dart';
import 'package:blumark/features/student/data/student_repository.dart';
import 'package:blumark/features/student/fees/screens/fee_details_screen.dart';
import 'package:blumark/features/student/fees/screens/fee_installments_screen.dart';
import 'package:blumark/features/student/fees/screens/fee_payment_details_screen.dart';
import 'package:blumark/features/student/fees/screens/fee_payment_history_screen.dart';
import 'package:blumark/features/student/fees/screens/fee_receipts_screen.dart';
import 'package:blumark/features/student/fees/screens/student_fees_screen.dart';
import 'package:blumark/features/student/fees/utils/fee_formatters.dart';
import 'package:blumark/features/student/providers/student_providers.dart';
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

class _FeesFakeRepository extends StudentRepository {
  _FeesFakeRepository({this.empty = false})
    : super(StudentRemoteDataSource(ApiClient(), SecureStorageService()));

  final bool empty;
  bool downloadCalled = false;

  @override
  Future<Map<String, dynamic>> feeAssignments(
    int page, {
    String? academicYear,
  }) async {
    if (empty) {
      return {
        'page': 1,
        'total': 0,
        'hasMore': false,
        'availableAcademicYears': <String>[],
        'summary': {
          'currency': 'INR',
          'assignmentCount': 0,
          'originalMinor': 0,
          'concessionsMinor': 0,
          'chargesMinor': 0,
          'payableMinor': 0,
          'paidMinor': 0,
          'outstandingMinor': 0,
          'overdueMinor': 0,
          'completionPercent': 0,
          'status': 'NO_FEES',
          'nextInstallment': null,
          'earliestOverdueInstallment': null,
        },
        'assignments': <Map<String, dynamic>>[],
      };
    }
    return {
      'page': 1,
      'total': 1,
      'hasMore': false,
      'availableAcademicYears': ['2026-2027'],
      'summary': {
        'currency': 'INR',
        'academicYear': academicYear,
        'assignmentCount': 1,
        'originalMinor': 5000000,
        'concessionsMinor': 500000,
        'chargesMinor': 100000,
        'payableMinor': 4600000,
        'paidMinor': 2000000,
        'outstandingMinor': 2600000,
        'overdueMinor': 600000,
        'completionPercent': 43,
        'status': 'PARTIALLY_PAID',
        'nextInstallment': {
          'id': 'inst-1',
          'assignmentId': 'assign-1',
          'assignmentName': 'Annual Tuition Fee',
          'academicYear': '2026-2027',
          'currency': 'INR',
          'position': 1,
          'label': 'Term 1',
          'dueOn': '2026-01-15T00:00:00.000Z',
          'payableMinor': 2600000,
          'paidMinor': 2000000,
          'outstandingMinor': 600000,
          'overdueMinor': 600000,
          'status': 'OVERDUE',
        },
        'earliestOverdueInstallment': null,
      },
      'assignments': [
        {
          'id': 'assign-1',
          'academicYear': '2026-2027',
          'className': 'TYCS A',
          'currency': 'INR',
          'originalMinor': 5000000,
          'concessionsMinor': 500000,
          'chargesMinor': 100000,
          'payableMinor': 4600000,
          'paidMinor': 2000000,
          'outstandingMinor': 2600000,
          'overdueMinor': 600000,
          'status': 'PARTIALLY_PAID',
          'nextDueOn': '2026-01-15T00:00:00.000Z',
          'installmentCount': 2,
          'paidInstallmentCount': 0,
          'snapshot': {'name': 'Annual Tuition Fee'},
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> feeAssignment(String id) async => {
    'id': id,
    'academicYear': '2026-2027',
    'className': 'TYCS A',
    'institutionName': 'VESASC',
    'currency': 'INR',
    'status': 'PARTIALLY_PAID',
    'originalMinor': 5000000,
    'concessionsMinor': 500000,
    'chargesMinor': 100000,
    'payableMinor': 4600000,
    'paidMinor': 2000000,
    'outstandingMinor': 2600000,
    'overdueMinor': 600000,
    'snapshot': {
      'name': 'Annual Tuition Fee',
      'items': [
        {
          'category': 'Tuition',
          'label': 'Academic tuition',
          'amountMinor': 4000000,
          'mandatory': true,
        },
        {
          'category': 'Lab',
          'label': 'Computer laboratory',
          'amountMinor': 1000000,
          'mandatory': true,
        },
      ],
    },
    'installments': [
      {
        'id': 'inst-1',
        'position': 1,
        'label': 'Term 1',
        'dueOn': '2026-01-15T00:00:00.000Z',
        'originalMinor': 2500000,
        'concessionsMinor': 0,
        'chargesMinor': 100000,
        'payableMinor': 2600000,
        'paidMinor': 2000000,
        'outstandingMinor': 600000,
        'overdueMinor': 600000,
        'status': 'OVERDUE',
        'adjustments': [
          {
            'id': 'adj-1',
            'kind': 'CHARGE',
            'amountMinor': 100000,
            'reason': 'Late administrative fee',
            'createdAt': '2026-01-20T00:00:00.000Z',
          },
        ],
      },
      {
        'id': 'inst-2',
        'position': 2,
        'label': 'Term 2',
        'dueOn': '2099-06-15T00:00:00.000Z',
        'originalMinor': 2500000,
        'concessionsMinor': 500000,
        'chargesMinor': 0,
        'payableMinor': 2000000,
        'paidMinor': 0,
        'outstandingMinor': 2000000,
        'overdueMinor': 0,
        'status': 'UPCOMING',
        'adjustments': [
          {
            'id': 'adj-2',
            'kind': 'SCHOLARSHIP',
            'amountMinor': 500000,
            'reason': 'Merit scholarship grant',
            'createdAt': '2026-01-05T00:00:00.000Z',
          },
        ],
      },
    ],
    'payments': [
      {
        'id': 'pay-1',
        'assignmentId': id,
        'status': 'CONFIRMED',
        'amountMinor': 2000000,
        'paidOn': '2026-01-10T00:00:00.000Z',
        'method': 'UPI',
        'reference': 'UPI-123456',
        'remarks': 'Paid via parent UPI',
        'receiptNumber': 'BM-PAY-1',
        'allocations': [
          {'installmentId': 'inst-1', 'label': 'Term 1', 'amountMinor': 2000000},
        ],
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> feePayments({
    int page = 1,
    String? academicYear,
    String? status,
  }) async {
    final all = [
      {
        'id': 'pay-1',
        'assignmentId': 'assign-1',
        'structureName': 'Annual Tuition Fee',
        'academicYear': '2026-2027',
        'currency': 'INR',
        'status': 'CONFIRMED',
        'amountMinor': 2000000,
        'paidOn': '2026-01-10T00:00:00.000Z',
        'method': 'UPI',
        'reference': 'UPI-123456',
        'receiptNumber': 'BM-PAY-1',
      },
      {
        'id': 'pay-2',
        'assignmentId': 'assign-1',
        'structureName': 'Annual Tuition Fee',
        'academicYear': '2026-2027',
        'currency': 'INR',
        'status': 'PENDING_CLEARANCE',
        'amountMinor': 600000,
        'paidOn': '2026-02-01T00:00:00.000Z',
        'method': 'CHEQUE',
        'reference': 'CHQ-9988',
        'receiptNumber': null,
      },
    ];
    final filtered = status == null
        ? all
        : all.where((p) => p['status'] == status).toList();
    return {
      'page': page,
      'total': filtered.length,
      'hasMore': false,
      'payments': filtered,
    };
  }

  @override
  Future<Map<String, dynamic>> feePaymentDetails(String id) async => {
    'id': id,
    'assignmentId': 'assign-1',
    'structureName': 'Annual Tuition Fee',
    'academicYear': '2026-2027',
    'institutionName': 'VESASC',
    'className': 'TYCS A',
    'currency': 'INR',
    'status': 'CONFIRMED',
    'amountMinor': 2000000,
    'paidOn': '2026-01-10T00:00:00.000Z',
    'method': 'UPI',
    'reference': 'UPI-123456',
    'remarks': 'Paid via parent UPI',
    'receiptNumber': 'BM-PAY-1',
    'allocations': [
      {
        'installmentId': 'inst-1',
        'label': 'Term 1',
        'dueOn': '2026-01-15T00:00:00.000Z',
        'amountMinor': 2000000,
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> feeReceipts({
    int page = 1,
    String? academicYear,
  }) async => {
    'page': 1,
    'total': 1,
    'hasMore': false,
    'receipts': [
      {
        'id': 'pay-1',
        'assignmentId': 'assign-1',
        'structureName': 'Annual Tuition Fee',
        'academicYear': '2026-2027',
        'currency': 'INR',
        'receiptNumber': 'BM-PAY-1',
        'status': 'CONFIRMED',
        'amountMinor': 2000000,
        'paidOn': '2026-01-10T00:00:00.000Z',
        'method': 'UPI',
      },
    ],
  };

  @override
  Future<Uint8List> downloadFeeReceipt(String id) async {
    downloadCalled = true;
    return Uint8List.fromList([0x25, 0x50, 0x44, 0x46]);
  }
}

const _studentUser = AuthUser(
  id: 'stu-1',
  fullName: 'Karan Yadav',
  email: 'karan@example.com',
  role: 'STUDENT',
  institutionId: 'inst-1',
  institutionName: 'VESASC',
  mustChangePassword: false,
  studentNumber: 'STU-2026-01',
  attendanceDeviceApproved: true,
  attendanceDeviceId: 'dev-1',
);

Widget _app({
  required Widget child,
  required _FeesFakeRepository repo,
  ThemeMode mode = ThemeMode.light,
}) {
  return ProviderScope(
    overrides: [
      studentRepositoryProvider.overrideWithValue(repo),
      authProvider.overrideWith((ref) => _FakeAuthController(_studentUser)),
    ],
    child: MaterialApp(
      theme: studentTheme(Brightness.light),
      darkTheme: studentTheme(Brightness.dark),
      themeMode: mode,
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const reportsChannel = MethodChannel('blumark/attendance_reports');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(reportsChannel, (call) async {
          if (call.method == 'save') return '/tmp/receipt.pdf';
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(reportsChannel, null);
  });

  group('Fee formatters', () {
    test('formats INR amounts with Indian grouping and negative values', () {
      expect(formatInrMinor(0), '₹0.00');
      expect(formatInrMinor(1500000), '₹15,000.00');
      expect(formatInrMinor(12500050), '₹1,25,000.50');
      expect(formatInrMinor(-50000), '-₹500.00');
    });

    test('formats UTC calendar dates without shifting days', () {
      final dt = DateTime.parse('2026-01-15T00:00:00.000Z');
      expect(formatFeeCalendarDate(dt), '15 Jan 2026');
      expect(formatFeeMonthYear(dt), 'January 2026');
    });
  });

  group('Student Fees UI screens', () {
    testWidgets('StudentFeesScreen shows overview, empty state, and routes cleanly', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Empty state
      await tester.pumpWidget(
        _app(
          repo: _FeesFakeRepository(empty: true),
          child: const StudentFeesScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No fees assigned'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Populated overview with GoRouter
      final repo = _FeesFakeRepository();
      final router = GoRouter(
        initialLocation: '/student/fees',
        routes: [
          GoRoute(
            path: '/student/fees',
            builder: (_, _) => const StudentFeesScreen(),
            routes: [
              GoRoute(
                path: 'payments',
                builder: (_, _) => const FeePaymentHistoryScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (_, s) =>
                    FeeDetailsScreen(assignmentId: s.pathParameters['id']!),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentRepositoryProvider.overrideWithValue(repo),
            authProvider.overrideWith((ref) => _FakeAuthController(_studentUser)),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            theme: studentTheme(Brightness.light),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('₹26,000.00'), findsWidgets);
      expect(find.text('Annual Tuition Fee'), findsWidgets);
      expect(find.text('Overdue installment'), findsOneWidget);
      expect(find.text('Installments'), findsOneWidget);
      expect(find.text('Payments'), findsOneWidget);
      expect(find.text('Receipts'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('FeeDetailsScreen renders components, adjustments, and installments', (
      tester,
    ) async {
      final repo = _FeesFakeRepository();
      await tester.pumpWidget(
        _app(
          repo: repo,
          mode: ThemeMode.dark,
          child: const FeeDetailsScreen(assignmentId: 'assign-1'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Academic tuition'), findsOneWidget);
      expect(find.text('Merit scholarship grant'), findsOneWidget);
      expect(find.text('Late administrative fee'), findsOneWidget);
      expect(find.text('₹46,000.00'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Installments, Payment History, Payment Details, and Receipts render and download receipt', (
      tester,
    ) async {
      final repo = _FeesFakeRepository();

      await tester.pumpWidget(
        _app(
          repo: repo,
          child: const FeeInstallmentsScreen(assignmentId: 'assign-1'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Term 1'), findsOneWidget);
      expect(find.text('Term 2'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _app(repo: repo, child: const FeePaymentHistoryScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('₹20,000.00'), findsOneWidget);
      expect(find.textContaining('Awaiting clearance'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _app(repo: repo, child: const FeePaymentDetailsScreen(paymentId: 'pay-1')),
      );
      await tester.pumpAndSettle();
      expect(find.text('UPI-123456'), findsOneWidget);
      expect(find.text('BM-PAY-1'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _app(repo: repo, child: const FeeReceiptsScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('BM-PAY-1'), findsOneWidget);
      await tester.tap(find.text('Download receipt PDF'));
      await tester.pumpAndSettle();
      expect(repo.downloadCalled, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
