class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.deviceSetup});
  final String message;
  final int? statusCode;
  final String? deviceSetup;
  @override
  String toString() => message;
}
