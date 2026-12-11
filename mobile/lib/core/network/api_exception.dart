class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.deviceSetup,
    this.attendanceRecovery,
  });
  final String message;
  final int? statusCode;
  final String? deviceSetup;
  final String? attendanceRecovery;
  @override
  String toString() => message;
}
