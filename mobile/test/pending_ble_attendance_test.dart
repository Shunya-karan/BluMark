import 'package:blumark/features/teacher/data/pending_ble_attendance.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'recovers pending records only for the owning account and session',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final queue = PendingBleAttendance('institution', 'teacher', 'session');
      final received = DateTime.utc(2026, 12, 8, 12);
      await queue.save('student', 'approved-device', received);

      final reopened = PendingBleAttendance(
        'institution',
        'teacher',
        'session',
      );
      expect(await reopened.load(), {
        'student': (deviceId: 'approved-device', receivedAt: received),
      });
      expect(
        await PendingBleAttendance('another', 'teacher', 'session').load(),
        isEmpty,
      );
      expect(
        await PendingBleAttendance('institution', 'other', 'session').load(),
        isEmpty,
      );
      expect(
        await PendingBleAttendance('institution', 'teacher', 'other').load(),
        isEmpty,
      );

      await reopened.remove('student');
      expect(await queue.load(), isEmpty);
    },
  );
}
