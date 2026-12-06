import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppMetadata {
  const AppMetadata({
    required this.versionName,
    required this.buildNumber,
    required this.packageName,
  });

  final String versionName;
  final String buildNumber;
  final String packageName;

  String get displayVersion => 'v$versionName (Build $buildNumber)';
}

class AppMetadataService {
  AppMetadataService._();

  static const _channel = MethodChannel('blumark/app/info');

  static Future<AppMetadata> load() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'getAppInfo',
      );
      if (result != null) {
        return AppMetadata(
          versionName: result['versionName']?.toString() ?? '1.0.0',
          buildNumber: result['buildNumber']?.toString() ?? '1',
          packageName: result['packageName']?.toString() ?? 'com.blumark.blumark',
        );
      }
    } on MissingPluginException {
      // Fallback for widget tests and non-Android targets.
    } on PlatformException {
      // Fallback if package info cannot be read.
    }
    return const AppMetadata(
      versionName: '1.0.0',
      buildNumber: '1',
      packageName: 'com.blumark.blumark.student',
    );
  }
}

final appMetadataProvider = FutureProvider<AppMetadata>(
  (ref) => AppMetadataService.load(),
);
