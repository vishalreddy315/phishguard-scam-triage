import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/triage_models.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? hint;

  const ApiException(this.message, {this.statusCode, this.hint});

  @override
  String toString() => hint != null ? '$message\n$hint' : message;
}

class PhishGuardApiService {
  final String baseUrl;
  final http.Client _client;

  PhishGuardApiService({String? baseUrl, http.Client? client})
      : baseUrl = (baseUrl ?? AppConfig.normalizedBaseUrl)
            .replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client();

  Uri _uri(String path, [Map<String, String>? query]) {
    return Uri.parse('$baseUrl$path').replace(queryParameters: query);
  }

  Future<HealthStatus> fetchHealth() async {
    final res = await _getJson(_uri('/api/health'));
    return HealthStatus.fromJson(res);
  }

  Future<List<SyntheticSample>> fetchSamples() async {
    final res = await _client
        .get(_uri('/api/samples'))
        .timeout(const Duration(seconds: 8));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final decoded = jsonDecode(res.body);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => SyntheticSample.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    }
    throw _errorFromResponse(res);
  }

  Future<TriageResult> submitTriage({
    required String channel,
    required String sender,
    required String subject,
    required String message,
  }) async {
    final res = await _client
        .post(
          _uri('/api/triage'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'channel': channel,
            'sender': sender,
            'subject': subject,
            'message': message,
          }),
        )
        .timeout(const Duration(seconds: 50));

    final map = _decodeObjectOrThrow(res);
    return TriageResult.fromJson(map);
  }

  Future<List<TriageResult>> fetchCases({String? verdict, String? query}) async {
    final q = <String, String>{};
    if (verdict != null && verdict != 'ALL') q['verdict'] = verdict;
    if (query != null && query.trim().isNotEmpty) q['q'] = query.trim();

    final map = await _getJson(_uri('/api/cases', q.isEmpty ? null : q));
    final items = map['items'] is List ? map['items'] as List : [];
    return items
        .whereType<Map>()
        .map((m) => TriageResult.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<List<ReviewItem>> fetchReviews({String status = 'PENDING'}) async {
    final map = await _getJson(_uri('/api/reviews', {'status': status}));
    final items = map['items'] is List ? map['items'] as List : [];
    return items
        .whereType<Map>()
        .map((m) => ReviewItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<Map<String, dynamic>> submitReviewDecision({
    required String reviewId,
    required String decision,
    required String reviewerId,
    required String reviewerNote,
    required bool humanConfirmed,
  }) async {
    final res = await _client
        .post(
          _uri('/api/reviews/$reviewId/decision'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'decision': decision,
            'reviewerId': reviewerId,
            'reviewerNote': reviewerNote,
            'humanConfirmed': humanConfirmed,
          }),
        )
        .timeout(const Duration(seconds: 30));

    return _decodeObjectOrThrow(res);
  }

  Future<({
    List<CommunityScam> items,
    List<Map<String, dynamic>> topCategories,
    TrendingDigest? latestDigest,
  })> fetchCommunityFeed({String? category}) async {
    final q = category != null && category != 'All'
        ? {'category': category}
        : null;
    final map = await _getJson(_uri('/api/community/feed', q));
    final rawItems = map['items'] is List ? map['items'] as List : [];
    final rawCats =
        map['topCategories'] is List ? map['topCategories'] as List : [];
    final rawDigest = map['latestDigest'];

    return (
      items: rawItems
          .whereType<Map>()
          .map((m) => CommunityScam.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      topCategories: rawCats
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList(),
      latestDigest: rawDigest is Map
          ? TrendingDigest.fromJson(Map<String, dynamic>.from(rawDigest))
          : null,
    );
  }

  Future<Map<String, dynamic>> fetchOpsStatus() {
    return _getJson(_uri('/api/ops/status'));
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    try {
      final res = await _client.get(uri).timeout(const Duration(seconds: 10));
      return _decodeObjectOrThrow(res);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(
        'Cannot reach Dart backend at $baseUrl ($e).',
        hint: 'Run `dart run bin/server.dart` inside backend/ or start via Docker Compose.',
      );
    }
  }

  Map<String, dynamic> _decodeObjectOrThrow(http.Response res) {
    Map<String, dynamic> map;
    try {
      final decoded = jsonDecode(res.body);
      map = decoded is Map<String, dynamic> ? decoded : {'data': decoded};
    } catch (_) {
      throw ApiException(
        'Unexpected non-JSON response (HTTP ${res.statusCode}).',
        statusCode: res.statusCode,
      );
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return map;
    }
    throw _errorFromResponse(res, parsed: map);
  }

  ApiException _errorFromResponse(
    http.Response res, {
    Map<String, dynamic>? parsed,
  }) {
    final map = parsed ?? <String, dynamic>{};
    final msg = (map['error'] as String?) ??
        'Request failed with HTTP ${res.statusCode}.';
    final hint = map['hint'] as String?;
    return ApiException(msg, statusCode: res.statusCode, hint: hint);
  }
}
