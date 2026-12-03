import 'package:blumark/core/network/api_exception.dart';
import 'package:blumark/features/student/device/screens/student_device_setup_screen.dart';
import 'package:blumark/features/student/providers/student_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('first-time device setup offers registration', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [deviceProvider.overrideWith((ref) async => {})],
        child: const MaterialApp(home: StudentDeviceSetupScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Register this device'), findsOneWidget);
    expect(find.text('Request device change'), findsNothing);
  });

  testWidgets('stale replacement flow returns to retry sign-in', (
    tester,
  ) async {
    bool? retrySignIn;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  retrySignIn = await Navigator.of(context).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => StudentDeviceSetupScreen(
                        mismatch: 'replacement',
                        requestReplacement: (_) async =>
                            throw const ApiException(
                              'No active device is registered.',
                              statusCode: 409,
                              deviceSetup: 'registration',
                            ),
                      ),
                    ),
                  );
                },
                child: const Text('Open device setup'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open device setup'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'New phone');
    await tester.tap(find.text('Request device change'));
    await tester.pumpAndSettle();

    expect(retrySignIn, isTrue);
    expect(find.text('Request device change'), findsNothing);
  });

  testWidgets('replacement submission shows pending approval', (tester) async {
    String? submittedReason;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: StudentDeviceSetupScreen(
            mismatch: 'replacement',
            requestReplacement: (reason) async => submittedReason = reason,
          ),
        ),
      ),
    );
    expect(
      find.text('This device is not registered to your account'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField), 'New phone');
    await tester.ensureVisible(find.text('Request device change'));
    await tester.tap(find.text('Request device change'));
    await tester.pumpAndSettle();
    expect(submittedReason, 'New phone');
    expect(find.text('Awaiting administrator approval'), findsOneWidget);
    expect(find.text('Request device change'), findsNothing);
  });

  testWidgets('a phone owned by another student does not offer replacement', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: StudentDeviceSetupScreen(
            mismatch: 'deviceOwnedByAnotherStudent',
          ),
        ),
      ),
    );
    expect(find.text('This device is already registered'), findsOneWidget);
    expect(
      find.textContaining('Each student must use their own approved device'),
      findsOneWidget,
    );
    expect(find.text('Request device change'), findsNothing);
  });
}
