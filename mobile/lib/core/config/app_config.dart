class AppConfig {
  AppConfig._();

  static String get apiBaseUrl => validateApiBaseUrl(
    const String.fromEnvironment('APP_ENV'),
    const String.fromEnvironment('API_BASE_URL'),
    const String.fromEnvironment('PRODUCTION_API_ORIGIN'),
  );

  static String validateApiBaseUrl(String environment, String baseUrl, String productionOrigin) {
    if (!const ['development', 'staging', 'production'].contains(environment)) {
      throw StateError('Set APP_ENV to development, staging, or production.');
    }
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty || uri.userInfo.isNotEmpty ||
        uri.hasQuery || uri.hasFragment || (uri.path.isNotEmpty && uri.path != '/')) {
      throw StateError('API_BASE_URL must be a valid HTTP(S) origin.');
    }
    final local = const ['localhost', '127.0.0.1', '::1', '10.0.2.2'].contains(uri.host);
    if (uri.scheme != 'https' && !(environment == 'development' && local && uri.scheme == 'http')) {
      throw StateError('API_BASE_URL must use HTTPS except for local development.');
    }
    if (productionOrigin.isNotEmpty) {
      final production = Uri.tryParse(productionOrigin);
      if (production == null || production.scheme != 'https' || production.host.isEmpty || production.userInfo.isNotEmpty ||
          production.hasQuery || production.hasFragment || (production.path.isNotEmpty && production.path != '/')) {
        throw StateError('PRODUCTION_API_ORIGIN must be an HTTPS origin.');
      }
      if (environment != 'production' && production.origin == uri.origin) {
        throw StateError('A nonproduction build cannot use the production API.');
      }
    }
    return uri.origin;
  }
}
