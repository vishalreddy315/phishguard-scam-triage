import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';

class N8nCallResult {
  final int statusCode;
  final Map<String, dynamic> body;

  const N8nCallResult({required this.statusCode, required this.body});
}

class N8nUnreachableException implements Exception {
  final String message;
  final String targetUrl;

  const N8nUnreachableException(this.message, this.targetUrl);

  @override
  String toString() => 'N8nUnreachableException($targetUrl): $message';
}

/// Thin HTTP bridge that delegates all core triage and human-approval logic to n8n.
class N8nClient {
  final AppConfig config;
  final http.Client _http;

  N8nClient(this.config, {http.Client? client})
      : _http = client ?? http.Client();

  Future<bool> checkHealth() async {
    try {
      final res = await _http
          .get(Uri.parse('${config.n8nBaseUrl}/healthz'))
          .timeout(const Duration(seconds: 3));
      return res.statusCode >= 200 && res.statusCode < 500;
    } catch (_) {
      return false;
    }
  }

  Future<N8nCallResult> triggerTriage(Map<String, dynamic> payload) {
    return _postJson(config.n8nTriageWebhookUrl, payload);
  }

  Future<N8nCallResult> triggerReviewDecision(Map<String, dynamic> payload) {
    return _postJson(config.n8nReviewApprovalWebhookUrl, payload);
  }

  Future<N8nCallResult> _postJson(
    String url,
    Map<String, dynamic> payload,
  ) async {
    try {
      final res = await _http
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(config.n8nTimeout);

      Map<String, dynamic> decoded;
      try {
        final raw = jsonDecode(res.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        } else if (raw is List && raw.isNotEmpty && raw.first is Map) {
          decoded = Map<String, dynamic>.from(raw.first as Map);
        } else {
          decoded = {'raw': res.body};
        }
      } catch (_) {
        decoded = {
          'error': 'n8n returned non-JSON response (HTTP ${res.statusCode}). Ensure the workflow is Active and uses Respond to Webhook.',
          'rawBody': res.body.length > 400 ? res.body.substring(0, 400) : res.body,
        };
      }

      return N8nCallResult(statusCode: res.statusCode, body: decoded);
    } on TimeoutException {
      throw N8nUnreachableException(
        'Request to n8n timed out after ${config.n8nTimeout.inSeconds}s.',
        url,
      );
    } catch (e) {
      throw N8nUnreachableException(
        'Could not reach n8n webhook ($e). Start n8n and activate PhishGuard workflows.',
        url,
      );
    }
  }

  void close() => _http.close();
}
