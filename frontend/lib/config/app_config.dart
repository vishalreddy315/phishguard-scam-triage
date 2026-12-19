/// Runtime configuration injected via `--dart-define=API_BASE_URL=...`
class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  static String get normalizedBaseUrl =>
      apiBaseUrl.replaceAll(RegExp(r'/+$'), '');
}
