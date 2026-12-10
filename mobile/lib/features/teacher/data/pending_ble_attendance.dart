import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class PendingBleAttendance {
  PendingBleAttendance(this.institutionId, this.teacherId, this.sessionId);
  final String institutionId;
  final String teacherId;
  final String sessionId;
  static const _storage = FlutterSecureStorage();
  String get _prefix =>
      'attendance.pending.$institutionId.$teacherId.$sessionId.';

  static Future<Map<String, int>> sessionCounts(
    String institutionId,
    String teacherId,
  ) async {
    final prefix = 'attendance.pending.$institutionId.$teacherId.';
    final entries = await _storage.readAll();
    final counts = <String, int>{};
    for (final key in entries.keys.where((key) => key.startsWith(prefix))) {
      final parts = key.substring(prefix.length).split('.');
      if (parts.length != 2 || parts.first.isEmpty) continue;
      counts.update(parts.first, (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  Future<void> save(String studentId, String deviceId, DateTime receivedAt) =>
      _storage.write(
        key: '$_prefix$studentId',
        value: jsonEncode({
          'deviceId': deviceId,
          'receivedAt': receivedAt.toIso8601String(),
        }),
      );

  Future<void> remove(String studentId) =>
      _storage.delete(key: '$_prefix$studentId');

  Future<Map<String, ({String deviceId, DateTime receivedAt})>> load() async {
    final entries = await _storage.readAll();
    final pending = <String, ({String deviceId, DateTime receivedAt})>{};
    for (final entry in entries.entries.where(
      (entry) => entry.key.startsWith(_prefix),
    )) {
      try {
        final data = jsonDecode(entry.value) as Map;
        final deviceId = data['deviceId'];
        final timestamp = DateTime.tryParse(
          data['receivedAt'] as String? ?? '',
        );
        if (deviceId is String && timestamp != null) {
          pending[entry.key.substring(_prefix.length)] = (
            deviceId: deviceId,
            receivedAt: timestamp,
          );
        }
      } on FormatException {
        continue;
      } on TypeError {
        continue;
      }
    }
    return pending;
  }
}
