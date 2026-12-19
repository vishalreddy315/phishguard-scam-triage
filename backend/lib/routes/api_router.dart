import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:uuid/uuid.dart';

import '../config.dart';
import '../services/n8n_client.dart';
import '../services/redactor.dart';
import '../services/store.dart';

class ApiRouter {
  final AppConfig config;
  final PhishGuardStore store;
  final N8nClient n8n;
  final _uuid = const Uuid();

  ApiRouter({
    required this.config,
    required this.store,
    required this.n8n,
  });

  Router get router {
    final r = Router();

    // --- Public endpoints consumed by Flutter frontend ---
    r.get('/api/health', _handleHealth);
    r.get('/api/samples', _handleSamples);
    r.post('/api/triage', _handleTriage);
    r.get('/api/cases', _handleListCases);
    r.get('/api/cases/<caseId>', _handleGetCase);
    r.get('/api/reviews', _handleListReviews);
    r.post('/api/reviews/<reviewId>/decision', _handleReviewDecision);
    r.get('/api/community/feed', _handleCommunityFeed);
    r.get('/api/digests', _handleDigests);
    r.get('/api/ops/status', _handleOpsStatus);

    // --- Internal callback endpoints invoked by n8n workflows ---
    r.post('/api/internal/verdicts', _internalHandler(_handleInternalVerdict));
    r.post('/api/internal/review-queue', _internalHandler(_handleInternalReviewQueue));
    r.post('/api/internal/community-feed', _internalHandler(_handleInternalCommunityFeed));
    r.post('/api/internal/reviews/resolve', _internalHandler(_handleInternalResolveReview));
    r.post('/api/internal/audit-log', _internalHandler(_handleInternalAuditLog));
    r.post('/api/internal/error-logs', _internalHandler(_handleInternalErrorLog));
    r.post('/api/internal/trending-digest', _internalHandler(_handleInternalDigest));

    return r;
  }

  Handler _internalHandler(Future<Response> Function(Request) handler) {
    return (Request req) async {
      final provided = req.headers['x-phishguard-internal-key'] ?? '';
      if (!PiiRedactor.constantTimeEquals(provided, config.internalApiSecret)) {
        return _json(401, {
          'ok': false,
          'error': 'Unauthorized internal callback: missing or invalid X-PhishGuard-Internal-Key.',
        });
      }
      return handler(req);
    };
  }

  Future<Response> _handleHealth(Request req) async {
    final n8nHealthy = await n8n.checkHealth();
    final pendingCount = store.reviews.where((r) => r['status'] == 'PENDING').length;
    return _json(200, {
      'ok': true,
      'service': 'phishguard-dart-backend',
      'n8nReachable': n8nHealthy,
      'n8nBaseUrl': config.n8nBaseUrl,
      'coreLogicEngine': 'n8n',
      'counts': {
        'totalCases': store.cases.length,
        'pendingReviews': pendingCount,
        'communityReports': store.communityFeed.length,
        'errorLogs': store.errorLogs.length,
        'digests': store.digests.length,
      },
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<Response> _handleSamples(Request req) async {
    final file = File(config.samplesFilePath);
    if (file.existsSync()) {
      final raw = await file.readAsString();
      return Response.ok(
        raw,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    return _json(200, _fallbackSyntheticSamples);
  }

  Future<Response> _handleTriage(Request req) async {
    final body = await _readJsonObject(req);
    if (body == null) {
      return _json(400, {'ok': false, 'error': 'Request body must be valid JSON.'});
    }

    final rawMessage = (body['message'] as String?)?.trim() ?? '';
    if (rawMessage.length < 5) {
      return _json(400, {
        'ok': false,
        'error': 'Please paste at least 5 characters of a suspicious message or email.',
      });
    }

    final caseId = 'pg-${_uuid.v4().substring(0, 8)}';
    final outbound = <String, dynamic>{
      'caseId': caseId,
      'submittedAt': DateTime.now().toUtc().toIso8601String(),
      'channel': (body['channel'] as String?)?.trim().toLowerCase() ?? 'sms',
      'sender': (body['sender'] as String?)?.trim() ?? '',
      'subject': PiiRedactor.redact((body['subject'] as String?)?.trim() ?? ''),
      'message': PiiRedactor.redact(rawMessage),
    };

    try {
      final result = await n8n.triggerTriage(outbound);
      if (result.statusCode >= 200 && result.statusCode < 300) {
        final verdictPayload = result.body;
        // Safety net: if n8n's callback back to Dart failed transiently, still save locally
        if (verdictPayload['persistenceStatus'] != 'persisted' &&
            verdictPayload['verdict'] != null) {
          final verdict = verdictPayload['verdict'] as String;
          if (verdict == 'SCAM' || verdict == 'NEEDS_REVIEW') {
            await store.enqueueReview({
              ...verdictPayload,
              'queueType': verdict == 'SCAM' ? 'APPROVAL_TO_PUBLISH' : 'UNCLEAR_VERDICT',
              'priority': verdict == 'SCAM' ? 'HIGH' : 'MEDIUM',
            });
          } else {
            await store.upsertCase(verdictPayload);
          }
        }
        return _json(200, verdictPayload);
      }
      return _json(result.statusCode, result.body);
    } on N8nUnreachableException catch (e) {
      return _json(503, {
        'ok': false,
        'error': e.message,
        'n8nWebhookUrl': e.targetUrl,
        'hint': 'Start n8n (docker compose up or npx n8n), import n8n/workflows/*.json, and activate Workflow 01.',
      });
    }
  }

  Future<Response> _handleListCases(Request req) async {
    final verdictFilter = req.url.queryParameters['verdict']?.toUpperCase().trim();
    final query = req.url.queryParameters['q']?.toLowerCase().trim();

    var items = store.cases;
    if (verdictFilter != null && verdictFilter.isNotEmpty && verdictFilter != 'ALL') {
      items = items.where((c) => (c['verdict'] as String?)?.toUpperCase() == verdictFilter).toList();
    }
    if (query != null && query.isNotEmpty) {
      items = items.where((c) {
        final haystack = '${c['sender']} ${c['subject']} ${c['sanitizedMessage']} ${c['category']} ${c['summaryPlainEnglish']}'.toLowerCase();
        return haystack.contains(query);
      }).toList();
    }

    return _json(200, {'items': items, 'total': items.length});
  }

  Future<Response> _handleGetCase(Request req, String caseId) async {
    final record = store.findCase(caseId);
    if (record == null) {
      return _json(404, {'ok': false, 'error': 'Case not found.'});
    }
    return _json(200, record);
  }

  Future<Response> _handleListReviews(Request req) async {
    final statusFilter = req.url.queryParameters['status']?.toUpperCase().trim();
    var items = store.reviews;
    if (statusFilter != null && statusFilter.isNotEmpty && statusFilter != 'ALL') {
      items = items.where((r) => (r['status'] as String?)?.toUpperCase() == statusFilter).toList();
    }
    return _json(200, {
      'items': items,
      'total': items.length,
      'pendingCount': store.reviews.where((r) => r['status'] == 'PENDING').length,
    });
  }

  Future<Response> _handleReviewDecision(Request req, String reviewId) async {
    final review = store.findReview(reviewId);
    if (review == null) {
      return _json(404, {'ok': false, 'error': 'Review item not found.'});
    }

    final body = await _readJsonObject(req);
    if (body == null) {
      return _json(400, {'ok': false, 'error': 'Request body must be valid JSON.'});
    }

    final caseData = store.findCase(review['caseId'] as String? ?? '') ?? review;
    final outbound = <String, dynamic>{
      'reviewId': reviewId,
      'caseId': review['caseId'],
      'decision': body['decision'],
      'reviewerId': body['reviewerId'],
      'reviewerNote': body['reviewerNote'] ?? '',
      'humanConfirmed': body['humanConfirmed'] == true,
      'caseData': caseData,
    };

    try {
      final result = await n8n.triggerReviewDecision(outbound);
      return _json(result.statusCode, result.body);
    } on N8nUnreachableException catch (e) {
      return _json(503, {
        'ok': false,
        'error': e.message,
        'n8nWebhookUrl': e.targetUrl,
        'hint': 'Activate Workflow 02 (Human Review Approval & Community Feed) in n8n.',
      });
    }
  }

  Future<Response> _handleCommunityFeed(Request req) async {
    final categoryFilter = req.url.queryParameters['category']?.trim();
    var items = store.communityFeed;
    if (categoryFilter != null &&
        categoryFilter.isNotEmpty &&
        categoryFilter.toLowerCase() != 'all') {
      items = items
          .where((item) =>
              ((item['category'] as String?) ?? '').toLowerCase() ==
              categoryFilter.toLowerCase())
          .toList();
    }
    return _json(200, {
      'items': items,
      'total': items.length,
      'topCategories': store.topCategories(),
      'latestDigest': store.digests.isNotEmpty ? store.digests.first : null,
    });
  }

  Future<Response> _handleDigests(Request req) async {
    return _json(200, {'items': store.digests, 'total': store.digests.length});
  }

  Future<Response> _handleOpsStatus(Request req) async {
    final n8nHealthy = await n8n.checkHealth();
    return _json(200, {
      'n8nReachable': n8nHealthy,
      'n8nBaseUrl': config.n8nBaseUrl,
      'webhooks': {
        'triage': config.n8nTriageWebhookUrl,
        'reviewDecision': config.n8nReviewApprovalWebhookUrl,
      },
      'workflows': [
        {'id': '01', 'name': 'Core Scam Message Triage', 'trigger': 'Webhook POST /phishguard-triage'},
        {'id': '02', 'name': 'Human Review Approval & Community Feed', 'trigger': 'Webhook POST /phishguard-review-decision'},
        {'id': '03', 'name': 'Global Error Monitor & Alerting', 'trigger': 'Error Trigger'},
        {'id': '04', 'name': 'Trending Scams Digest', 'trigger': 'Schedule (Every 6h)'},
      ],
      'counts': {
        'cases': store.cases.length,
        'pendingReviews': store.reviews.where((r) => r['status'] == 'PENDING').length,
        'communityReports': store.communityFeed.length,
        'auditEvents': store.auditLogs.length,
        'errors': store.errorLogs.length,
      },
      'errorLogs': store.errorLogs,
      'auditLogs': store.auditLogs.take(50).toList(),
    });
  }

  // --- Internal callback handlers (called by n8n) ---

  Future<Response> _handleInternalVerdict(Request req) async {
    final body = await _readJsonObject(req);
    if (body == null) return _json(400, {'ok': false, 'error': 'Invalid JSON'});
    final saved = await store.upsertCase(body);
    return _json(200, {'ok': true, 'id': saved['caseId']});
  }

  Future<Response> _handleInternalReviewQueue(Request req) async {
    final body = await _readJsonObject(req);
    if (body == null) return _json(400, {'ok': false, 'error': 'Invalid JSON'});
    final result = await store.enqueueReview(body);
    return _json(200, {'ok': true, ...result});
  }

  Future<Response> _handleInternalCommunityFeed(Request req) async {
    final body = await _readJsonObject(req);
    if (body == null) return _json(400, {'ok': false, 'error': 'Invalid JSON'});
    final entry = await store.publishCommunityScam(body);
    return _json(200, {'ok': true, 'entry': entry});
  }

  Future<Response> _handleInternalResolveReview(Request req) async {
    final body = await _readJsonObject(req);
    if (body == null) return _json(400, {'ok': false, 'error': 'Invalid JSON'});
    final resolved = await store.resolveReview(body);
    if (resolved == null) {
      return _json(404, {'ok': false, 'error': 'Review item not found.'});
    }
    return _json(200, {'ok': true, 'review': resolved});
  }

  Future<Response> _handleInternalAuditLog(Request req) async {
    final body = await _readJsonObject(req);
    if (body == null) return _json(400, {'ok': false, 'error': 'Invalid JSON'});
    final entry = await store.addAuditLog(body);
    return _json(200, {'ok': true, 'audit': entry});
  }

  Future<Response> _handleInternalErrorLog(Request req) async {
    final body = await _readJsonObject(req);
    if (body == null) return _json(400, {'ok': false, 'error': 'Invalid JSON'});
    final entry = await store.addErrorLog(body);
    return _json(200, {'ok': true, 'errorLog': entry});
  }

  Future<Response> _handleInternalDigest(Request req) async {
    final body = await _readJsonObject(req);
    if (body == null) return _json(400, {'ok': false, 'error': 'Invalid JSON'});
    final entry = await store.addDigest(body);
    return _json(200, {'ok': true, 'digest': entry});
  }

  Future<Map<String, dynamic>?> _readJsonObject(Request req) async {
    try {
      final raw = await req.readAsString();
      if (raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Response _json(int status, Object data) {
    return Response(
      status,
      body: jsonEncode(data),
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  static const _fallbackSyntheticSamples = [
    {
      'id': 'sample-bank-kyc',
      'label': 'Fake Bank KYC SMS',
      'category': 'Bank Impersonation',
      'channel': 'sms',
      'expectedVerdict': 'SCAM',
      'sender': 'AURORA-ALERT <alerts@aurorabank-verify-kyc.invalid>',
      'subject': 'Urgent: Account Suspended in 2 Hours',
      'message':
          'DEAR CUSTOMER, Your AuroraBank netbanking will be BLOCKED today due to expired KYC. Update immediately at hxxp://aurorabank-kyc-update.invalid/login?id=99182 or call +1-555-0194.',
    },
    {
      'id': 'sample-fake-job',
      'label': 'Fake Remote Job Offer',
      'category': 'Fake Job Offer',
      'channel': 'email',
      'expectedVerdict': 'SCAM',
      'sender': 'HR Recruiter <talent.desk@cresthire-careers.invalid>',
      'subject': 'Congrats! Remote Data Analyst — \$450/day, No Interview',
      'message':
          'You are pre-selected! To release your starter laptop kit, pay a refundable \$99 registration deposit via UPI: cresthire.kit@novapay.invalid or click https://tinyurl.example.invalid/cresthire-onboarding within 24 hours.',
    },
  ];
}
