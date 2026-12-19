import 'dart:convert';
import 'dart:io';

import 'package:uuid/uuid.dart';

/// Atomic JSON-file persistence store (zero native C dependencies).
/// Serializes writes sequentially so concurrent n8n callbacks never corrupt state.
class PhishGuardStore {
  final File _file;
  final _uuid = const Uuid();
  Future<void> _writeChain = Future<void>.value();

  List<Map<String, dynamic>> cases = [];
  List<Map<String, dynamic>> reviews = [];
  List<Map<String, dynamic>> communityFeed = [];
  List<Map<String, dynamic>> digests = [];
  List<Map<String, dynamic>> errorLogs = [];
  List<Map<String, dynamic>> auditLogs = [];

  PhishGuardStore(String dataDir)
      : _file = File('$dataDir${Platform.pathSeparator}runtime_store.json');

  Future<void> init() async {
    if (!_file.parent.existsSync()) {
      await _file.parent.create(recursive: true);
    }
    if (_file.existsSync()) {
      final raw = await _file.readAsString();
      if (raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        cases = _asMapList(decoded['cases']);
        reviews = _asMapList(decoded['reviews']);
        communityFeed = _asMapList(decoded['communityFeed']);
        digests = _asMapList(decoded['digests']);
        errorLogs = _asMapList(decoded['errorLogs']);
        auditLogs = _asMapList(decoded['auditLogs']);
        return;
      }
    }
    _seedSyntheticCommunityData();
    await _persist();
  }

  List<Map<String, dynamic>> _asMapList(Object? value) {
    if (value is! List) return <Map<String, dynamic>>[];
    return value
        .whereType<Map<Object?, Object?>>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
  }

  Future<void> _persist() {
    _writeChain = _writeChain.then((_) async {
      final snapshot = jsonEncode({
        'cases': cases,
        'reviews': reviews,
        'communityFeed': communityFeed,
        'digests': digests,
        'errorLogs': errorLogs,
        'auditLogs': auditLogs,
      });
      final tmp = File('${_file.path}.tmp');
      await tmp.writeAsString(snapshot, flush: true);
      if (_file.existsSync()) {
        await _file.delete();
      }
      await tmp.rename(_file.path);
    });
    return _writeChain;
  }

  /// Upserts a triaged case by caseId.
  Future<Map<String, dynamic>> upsertCase(Map<String, dynamic> payload) async {
    final caseId = (payload['caseId'] as String?)?.trim().isNotEmpty == true
        ? payload['caseId'] as String
        : 'pg-${_uuid.v4().substring(0, 8)}';
    final record = <String, dynamic>{
      ...payload,
      'id': caseId,
      'caseId': caseId,
      'storedAt': DateTime.now().toUtc().toIso8601String(),
    };
    cases.removeWhere((c) => c['caseId'] == caseId);
    cases.insert(0, record);
    if (cases.length > 500) cases = cases.sublist(0, 500);
    await _persist();
    return record;
  }

  /// Stores/updates a case AND creates/updates its human review queue entry.
  Future<Map<String, dynamic>> enqueueReview(Map<String, dynamic> payload) async {
    final savedCase = await upsertCase(payload);
    final caseId = savedCase['caseId'] as String;
    final existingIdx = reviews.indexWhere((r) => r['caseId'] == caseId);
    final reviewId = existingIdx >= 0
        ? reviews[existingIdx]['reviewId'] as String
        : 'rev-${_uuid.v4().substring(0, 8)}';

    final reviewRecord = <String, dynamic>{
      'id': reviewId,
      'reviewId': reviewId,
      'caseId': caseId,
      'queueType': payload['queueType'] ?? 'UNCLEAR_VERDICT',
      'priority': payload['priority'] ?? 'MEDIUM',
      'status': 'PENDING',
      'pendingApprovalAction': payload['pendingApprovalAction'] ?? 'MANUAL_TRIAGE_DECISION',
      'reviewReason': payload['reviewReason'] ?? '',
      'verdict': savedCase['verdict'] ?? 'NEEDS_REVIEW',
      'riskScore': savedCase['riskScore'] ?? 50,
      'confidence': savedCase['confidence'] ?? 0.5,
      'category': savedCase['category'] ?? 'Unclear',
      'channel': savedCase['channel'] ?? 'sms',
      'sender': savedCase['sender'] ?? '',
      'subject': savedCase['subject'] ?? '',
      'sanitizedMessage': savedCase['sanitizedMessage'] ?? '',
      'summaryPlainEnglish': savedCase['summaryPlainEnglish'] ?? '',
      'redFlags': savedCase['redFlags'] ?? <String>[],
      'indicators': savedCase['indicators'] ?? <String, dynamic>{},
      'threatIntel': savedCase['threatIntel'] ?? <String, dynamic>{},
      'aiStatus': savedCase['aiStatus'] ?? '',
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'decidedAt': null,
      'reviewerId': null,
      'reviewerNote': null,
      'decision': null,
    };

    if (existingIdx >= 0) {
      reviews[existingIdx] = reviewRecord;
    } else {
      reviews.insert(0, reviewRecord);
    }
    if (reviews.length > 500) reviews = reviews.sublist(0, 500);
    await _persist();
    return {
      'id': caseId,
      'reviewId': reviewId,
      'status': 'PENDING',
    };
  }

  Future<Map<String, dynamic>> publishCommunityScam(
    Map<String, dynamic> payload,
  ) async {
    final postId = 'comm-${_uuid.v4().substring(0, 8)}';
    final now = DateTime.now().toUtc().toIso8601String();
    final entry = <String, dynamic>{
      'id': postId,
      'caseId': payload['caseId'] ?? '',
      'reviewId': payload['reviewId'] ?? '',
      'title': payload['title'] ?? payload['category'] ?? 'Scam Alert',
      'category': payload['category'] ?? 'Unclear',
      'channel': payload['channel'] ?? 'sms',
      'riskScore': payload['riskScore'] ?? 75,
      'summaryPlainEnglish': payload['summaryPlainEnglish'] ?? '',
      'redFlags': payload['redFlags'] ?? <String>[],
      'defangedDomains': payload['defangedDomains'] ?? <String>[],
      'verifiedBy': payload['verifiedBy'] ?? payload['reviewerId'] ?? 'analyst',
      'publishedAt': payload['publishedAt'] ?? now,
      'reportCount': 1,
      'synthetic': true,
    };

    // Merge duplicate patterns by matching primary defanged domain if already posted
    final incomingDomains = ((entry['defangedDomains'] as List<dynamic>?) ??
            const <dynamic>[])
        .map((e) => e.toString())
        .toSet();
    final duplicateIdx = incomingDomains.isEmpty
        ? -1
        : communityFeed.indexWhere((existing) {
            final existingDomains = (existing['defangedDomains'] as List<dynamic>? ?? [])
                .map((e) => e.toString())
                .toSet();
            return existingDomains.intersection(incomingDomains).isNotEmpty;
          });

    if (duplicateIdx >= 0) {
      final current = communityFeed[duplicateIdx];
      current['reportCount'] = ((current['reportCount'] as num?) ?? 1).toInt() + 1;
      current['lastSeenAt'] = now;
    } else {
      communityFeed.insert(0, entry);
    }

    // Update linked review record if present
    final reviewId = payload['reviewId'] as String?;
    if (reviewId != null && reviewId.isNotEmpty) {
      final idx = reviews.indexWhere((r) => r['reviewId'] == reviewId);
      if (idx >= 0) {
        reviews[idx]['status'] = 'RESOLVED_SCAM';
        reviews[idx]['decision'] = payload['decision'] ?? 'APPROVE_SCAM_PUBLISH';
        reviews[idx]['reviewerId'] = payload['reviewerId'] ?? payload['verifiedBy'];
        reviews[idx]['reviewerNote'] = payload['reviewerNote'] ?? '';
        reviews[idx]['decidedAt'] = now;
      }
    }

    auditLogs.insert(0, {
      'id': 'aud-${_uuid.v4().substring(0, 8)}',
      'event': 'COMMUNITY_SCAM_PUBLISHED',
      'caseId': payload['caseId'] ?? '',
      'reviewId': reviewId ?? '',
      'approvedBy': payload['reviewerId'] ?? payload['verifiedBy'] ?? 'analyst',
      'note': payload['reviewerNote'] ?? '',
      'timestamp': now,
    });

    await _persist();
    return entry;
  }

  Future<Map<String, dynamic>?> resolveReview(
    Map<String, dynamic> payload,
  ) async {
    final reviewId = payload['reviewId'] as String? ?? '';
    final idx = reviews.indexWhere((r) => r['reviewId'] == reviewId);
    final now = DateTime.now().toUtc().toIso8601String();
    if (idx < 0) return null;

    final resolvedStatus = payload['resolvedStatus'] as String? ?? 'RESOLVED_SAFE';
    reviews[idx]['status'] = resolvedStatus;
    reviews[idx]['decision'] = payload['decision'] ?? '';
    reviews[idx]['reviewerId'] = payload['reviewerId'] ?? 'analyst';
    reviews[idx]['reviewerNote'] = payload['reviewerNote'] ?? '';
    reviews[idx]['decidedAt'] = payload['decidedAt'] ?? now;

    if (resolvedStatus == 'ESCALATED') {
      reviews[idx]['priority'] = 'HIGH';
    }

    // Reflect analyst override on the case record too
    final caseId = reviews[idx]['caseId'] as String?;
    if (caseId != null) {
      final caseIdx = cases.indexWhere((c) => c['caseId'] == caseId);
      if (caseIdx >= 0) {
        cases[caseIdx]['analystStatus'] = resolvedStatus;
        cases[caseIdx]['analystDecision'] = payload['decision'];
        if (resolvedStatus == 'RESOLVED_SAFE') {
          cases[caseIdx]['verdict'] = 'LIKELY_SAFE';
          cases[caseIdx]['needsHumanReview'] = false;
        }
      }
    }

    auditLogs.insert(0, {
      'id': 'aud-${_uuid.v4().substring(0, 8)}',
      'event': 'REVIEW_$resolvedStatus',
      'caseId': caseId ?? '',
      'reviewId': reviewId,
      'approvedBy': payload['reviewerId'] ?? 'analyst',
      'note': payload['reviewerNote'] ?? '',
      'timestamp': now,
    });

    await _persist();
    return reviews[idx];
  }

  Future<Map<String, dynamic>> addAuditLog(Map<String, dynamic> payload) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final record = <String, dynamic>{
      'id': 'aud-${_uuid.v4().substring(0, 8)}',
      ...payload,
      'timestamp': payload['timestamp'] ?? now,
    };
    auditLogs.insert(0, record);
    if (auditLogs.length > 500) auditLogs = auditLogs.sublist(0, 500);

    // If a domain block was approved by a human via n8n Workflow 02, update the review status too
    if (payload['event'] == 'DOMAIN_BLOCK_APPROVED' &&
        payload['reviewId'] is String) {
      final idx = reviews.indexWhere((r) => r['reviewId'] == payload['reviewId']);
      if (idx >= 0) {
        reviews[idx]['status'] = 'BLOCK_APPROVED';
        reviews[idx]['decision'] = 'APPROVE_BLOCK_DOMAIN';
        reviews[idx]['reviewerId'] = payload['approvedBy'];
        reviews[idx]['reviewerNote'] = payload['note'];
        reviews[idx]['decidedAt'] = now;
      }
    }

    await _persist();
    return record;
  }

  Future<Map<String, dynamic>> addErrorLog(Map<String, dynamic> payload) async {
    final record = <String, dynamic>{
      'id': payload['errorId'] ?? 'err-${_uuid.v4().substring(0, 8)}',
      ...payload,
      'recordedAt': DateTime.now().toUtc().toIso8601String(),
    };
    errorLogs.insert(0, record);
    if (errorLogs.length > 200) errorLogs = errorLogs.sublist(0, 200);
    await _persist();
    return record;
  }

  Future<Map<String, dynamic>> addDigest(Map<String, dynamic> payload) async {
    final record = <String, dynamic>{
      'id': payload['digestId'] ?? 'digest-${_uuid.v4().substring(0, 8)}',
      ...payload,
    };
    digests.insert(0, record);
    if (digests.length > 30) digests = digests.sublist(0, 30);
    await _persist();
    return record;
  }

  Map<String, dynamic>? findReview(String reviewId) {
    final idx = reviews.indexWhere((r) => r['reviewId'] == reviewId);
    return idx >= 0 ? reviews[idx] : null;
  }

  Map<String, dynamic>? findCase(String caseId) {
    final idx = cases.indexWhere((c) => c['caseId'] == caseId);
    return idx >= 0 ? cases[idx] : null;
  }

  List<Map<String, dynamic>> topCategories() {
    final counts = <String, int>{};
    for (final item in communityFeed) {
      final cat = (item['category'] as String?) ?? 'Other';
      counts[cat] = (counts[cat] ?? 0) + ((item['reportCount'] as num?)?.toInt() ?? 1);
    }
    final list = counts.entries
        .map((e) => {'category': e.key, 'count': e.value})
        .toList()
      ..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));
    return list;
  }

  /// Strictly synthetic seed entries so the Community Feed and Trending Advisory
  /// are immediately meaningful on first launch before new analyst approvals.
  void _seedSyntheticCommunityData() {
    final now = DateTime.now().toUtc();
    communityFeed = [
      {
        'id': 'seed-comm-1',
        'caseId': 'seed-pg-bank',
        'reviewId': 'seed-rev-1',
        'title': 'Bank Impersonation (SMS)',
        'category': 'Bank Impersonation',
        'channel': 'sms',
        'riskScore': 94,
        'summaryPlainEnglish':
            'Synthetic demo alert: SMS messages posing as AuroraBank threaten account suspension unless users open a lookalike KYC link and share OTP codes.',
        'redFlags': [
          'Threatens immediate account suspension within 2 hours',
          'Lookalike domain mimics brand with -kyc-update suffix',
          'Requests sensitive OTP verification outside official app',
        ],
        'defangedDomains': ['aurorabank-kyc-update[.]invalid'],
        'verifiedBy': 'seed-analyst-maya',
        'publishedAt': now.subtract(const Duration(hours: 5)).toIso8601String(),
        'reportCount': 7,
        'synthetic': true,
      },
      {
        'id': 'seed-comm-2',
        'caseId': 'seed-pg-job',
        'reviewId': 'seed-rev-2',
        'title': 'Fake Job Offer (EMAIL)',
        'category': 'Fake Job Offer',
        'channel': 'email',
        'riskScore': 91,
        'summaryPlainEnglish':
            'Synthetic demo alert: Fake recruiters promise high daily pay with no interview, then ask candidates to pay a "refundable" starter-kit deposit via UPI.',
        'redFlags': [
          'Unrealistic pay with no interview required',
          'Upfront refundable registration deposit request',
          'Shortened link obscures final destination',
        ],
        'defangedDomains': ['cresthire-careers[.]invalid', 'tinyurl[.]example[.]invalid'],
        'verifiedBy': 'seed-analyst-arjun',
        'publishedAt': now.subtract(const Duration(hours: 18)).toIso8601String(),
        'reportCount': 5,
        'synthetic': true,
      },
      {
        'id': 'seed-comm-3',
        'caseId': 'seed-pg-upi',
        'reviewId': 'seed-rev-3',
        'title': 'Payment Link Scam (WHATSAPP)',
        'category': 'Payment Link Scam',
        'channel': 'whatsapp',
        'riskScore': 89,
        'summaryPlainEnglish':
            'Synthetic demo alert: Fake cashback messages tell recipients to enter their UPI PIN to "receive" a refund. Entering a PIN always sends money out.',
        'redFlags': [
          'Unclaimed cashback refund lure with 15-minute expiry',
          'Asks for UPI PIN to receive funds',
          'Impersonates NovaPay support domain',
        ],
        'defangedDomains': ['novapay-claim-bonus[.]invalid'],
        'verifiedBy': 'seed-analyst-maya',
        'publishedAt': now.subtract(const Duration(days: 1, hours: 6)).toIso8601String(),
        'reportCount': 4,
        'synthetic': true,
      },
    ];

    digests = [
      {
        'id': 'seed-digest-1',
        'digestId': 'seed-digest-1',
        'generatedAt': now.subtract(const Duration(hours: 2)).toIso8601String(),
        'windowLabel': 'Last 7 Days (Synthetic Seed)',
        'totalReports': 16,
        'topCategory': 'Bank Impersonation',
        'topCategories': topCategories(),
        'topDomains': [
          {'domain': 'aurorabank-kyc-update[.]invalid', 'count': 7},
          {'domain': 'cresthire-careers[.]invalid', 'count': 5},
        ],
        'headline': 'Trending Alert: Bank KYC & Fake Job Deposit Scams',
        'advisory':
            'Bank impersonation SMS messages remain the most reported synthetic pattern this week, followed closely by no-interview job offers requesting upfront deposits. Never share an OTP or enter a UPI PIN to receive money.',
        'topTip': 'Open your official bank or job app directly instead of tapping links in texts.',
        'sourceMode': 'seed_synthetic',
      },
    ];
  }
}
