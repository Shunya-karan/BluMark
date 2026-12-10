import 'package:blumark/features/attendance_corrections/correction_repository.dart';
import 'package:blumark/features/attendance_corrections/correction_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Requests extends CorrectionRepository {
  _Requests(this.stale);
  final bool stale;
  String? decision;
  String? remarks;

  Map<String, dynamic> get pending => {
    'id': 'request-1',
    'status': 'PENDING',
    'reason': 'I was in class for the entire session.',
    'originalStatus': 'ABSENT',
    'requestedStatus': 'PRESENT',
    'originalChanged': stale,
    'currentStatus': 'LATE',
    'session': {
      'classSubject': {
        'subject': {'name': 'Mathematics'},
      },
    },
  };

  @override
  Future<Map<String, dynamic>> detail(bool teacher, String id) async => pending;

  @override
  Future<Map<String, dynamic>> decide(
    bool teacher,
    String id, {
    String? decision,
    String? remarks,
  }) async {
    this.decision = decision;
    this.remarks = remarks;
    return {
      ...pending,
      'status': decision,
      'reviewedAt': '2026-12-01T10:00:00Z',
      'reviewerRemarks': remarks,
    };
  }
}

Future<void> openRequest(WidgetTester tester, _Requests repo) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1000);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [correctionRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(
        home: CorrectionDetailScreen(teacher: true, id: 'request-1'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('Approve'),
    180,
    scrollable: find.byType(Scrollable).first,
  );
}

void main() {
  testWidgets('requires teacher remarks and confirmation before approval', (
    tester,
  ) async {
    final repo = _Requests(false);
    await openRequest(tester, repo);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Enter at least 5 characters.'), findsOneWidget);
    expect(repo.decision, isNull);
    await tester.enterText(
      find.byType(TextFormField),
      'Confirmed on the class register.',
    );
    await tester.ensureVisible(find.text('Approve'));
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Approve this request?'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(repo.decision, 'APPROVED');
    expect(repo.remarks, 'Confirmed on the class register.');
  });

  testWidgets('blocks approval when the attendance snapshot changed', (
    tester,
  ) async {
    final repo = _Requests(true);
    await openRequest(tester, repo);
    expect(find.textContaining('Current status: Late'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Approve'))
          .onPressed,
      isNull,
    );
    expect(repo.decision, isNull);
  });
}
