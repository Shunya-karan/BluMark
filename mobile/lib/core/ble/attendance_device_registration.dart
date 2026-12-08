import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('blumark/attendance_device_key');

Future<Map<String, String>> attendanceDeviceRegistration(
  String identifier,
) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return {};
  final result = await _channel.invokeMapMethod<String, String>('registerKey', {
    'deviceIdentifier': identifier,
  });
  final key = result?['publicKey'];
  final proof = result?['keyProof'];
  if (key == null || proof == null) {
    throw StateError('Could not prepare the attendance device key');
  }
  return {'publicKey': key, 'keyProof': proof};
}
