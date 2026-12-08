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

  String get _verifiedPrefix => 'verified.$_prefix';

  Future<void> saveVerified(Map<String, dynamic> proof) => _storage.write(
    key: '$_verifiedPrefix${proof['nonce']}',
    value: jsonEncode(proof),
  );

  Future<void> removeVerified(String nonce) =>
      _storage.delete(key: '$_verifiedPrefix$nonce');

  Future<List<Map<String, dynamic>>> loadVerified() async {
    final values = await _storage.readAll();
    final proofs = <Map<String, dynamic>>[];
    for (final entry in values.entries.where(
      (e) => e.key.startsWith(_verifiedPrefix),
    )) {
      try {
        final proof = jsonDecode(entry.value);
        if (proof is Map<String, dynamic>) proofs.add(proof);
      } on FormatException {
        continue;
      }
    }
    return proofs;
  }
}
