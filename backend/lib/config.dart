import 'dart:io';

/// Loads runtime configuration from process environment variables and an
/// optional local `.env` file (without overriding existing OS environment keys).
class AppConfig {
  final String host;
  final int port;
  final String dataDir;
  final String samplesFilePath;
  final String internalApiSecret;
  final String n8nBaseUrl;
  final String n8nTriageWebhookUrl;
  final String n8nReviewApprovalWebhookUrl;
  final Duration n8nTimeout;

  const AppConfig({
    required this.host,
    required this.port,
    required this.dataDir,
    required this.samplesFilePath,
    required this.internalApiSecret,
    required this.n8nBaseUrl,
    required this.n8nTriageWebhookUrl,
    required this.n8nReviewApprovalWebhookUrl,
    required this.n8nTimeout,
  });

  factory AppConfig.load() {
    final envFile = _readDotEnv(File('.env').existsSync()
        ? File('.env')
        : File('../.env'));
    String read(String key, String fallback) {
      final osVal = Platform.environment[key];
      if (osVal != null && osVal.trim().isNotEmpty) return osVal.trim();
      final fileVal = envFile[key];
      if (fileVal != null && fileVal.trim().isNotEmpty) return fileVal.trim();
      return fallback;
    }

    final n8nBase = read('N8N_BASE_URL', 'http://localhost:5678')
        .replaceAll(RegExp(r'/+$'), '');
    final defaultSamples = File('../data/synthetic_samples.json').existsSync()
        ? '../data/synthetic_samples.json'
        : 'data/synthetic_samples.json';

    return AppConfig(
      host: read('HOST', '0.0.0.0'),
      port: int.tryParse(read('PORT', '8080')) ?? 8080,
      dataDir: read('DATA_DIR', './data'),
      samplesFilePath: read('SAMPLES_FILE', defaultSamples),
      internalApiSecret: read(
        'INTERNAL_API_SECRET',
        'phishguard-local-dev-secret-change-me',
      ),
      n8nBaseUrl: n8nBase,
      n8nTriageWebhookUrl: read(
        'N8N_TRIAGE_WEBHOOK_URL',
        '$n8nBase/webhook/phishguard-triage',
      ),
      n8nReviewApprovalWebhookUrl: read(
        'N8N_REVIEW_APPROVAL_WEBHOOK_URL',
        '$n8nBase/webhook/phishguard-review-decision',
      ),
      n8nTimeout: Duration(
        seconds: int.tryParse(read('N8N_REQUEST_TIMEOUT_SECONDS', '45')) ?? 45,
      ),
    );
  }

  static Map<String, String> _readDotEnv(File file) {
    final result = <String, String>{};
    if (!file.existsSync()) return result;
    for (final rawLine in file.readAsLinesSync()) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final idx = line.indexOf('=');
      if (idx <= 0) continue;
      final key = line.substring(0, idx).trim();
      var value = line.substring(idx + 1).trim();
      if (value.length >= 2 &&
          ((value.startsWith('"') && value.endsWith('"')) ||
              (value.startsWith("'") && value.endsWith("'")))) {
        value = value.substring(1, value.length - 1);
      }
      result[key] = value;
    }
    return result;
  }
}
