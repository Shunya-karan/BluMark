import 'package:blumark/features/student/attendance/widgets/student_ble_attendance_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('sent attendance disables the session button', (tester) async {
    var taps = 0;
    Future<void> render({required bool submitted}) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StudentBleAttendanceCard(
            sessionCode: '123456',
            deviceName: 'Teacher',
            rssi: -45,
            endTime: 'Unavailable',
            expired: false,
            isSubmitting: false,
            canMark: true,
            submitted: submitted,
            onMark: () => taps++,
          ),
        ),
      ),
    );

    await render(submitted: false);
    await tester.tap(find.text('Mark Attendance'));
    expect(taps, 1);

    await render(submitted: true);
    final button = find.widgetWithText(FilledButton, 'Attendance Sent');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
  });
}
