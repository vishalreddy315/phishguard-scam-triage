class SyntheticSample {
  final String id;
  final String label;
  final String category;
  final String channel;
  final String expectedVerdict;
  final String sender;
  final String subject;
  final String message;

  const SyntheticSample({
    required this.id,
    required this.label,
    required this.category,
    required this.channel,
    required this.expectedVerdict,
    required this.sender,
    required this.subject,
    required this.message,
  });

  factory SyntheticSample.fromJson(Map<String, dynamic> json) {
    return SyntheticSample(
      id: (json['id'] as String?) ?? '',
      label: (json['label'] as String?) ?? 'Sample',
      category: (json['category'] as String?) ?? '',
      channel: (json['channel'] as String?) ?? 'sms',
      expectedVerdict: (json['expectedVerdict'] as String?) ?? '',
      sender: (json['sender'] as String?) ?? '',
      subject: (json['subject'] as String?) ?? '',
      message: (json['message'] as String?) ?? '',
    );
  }
}

class ThreatIntelItem {
  final String service;
  final String status;
  final bool liveCalled;
  final bool degraded;
  final int scoreContribution;
  final String summary;
  final String target;

  const ThreatIntelItem({
    required this.service,
    required this.status,
    required this.liveCalled,
    required this.degraded,
    required this.scoreContribution,
    required this.summary,
    required this.target,
  });

  factory ThreatIntelItem.fromJson(Map<String, dynamic> json) {
    return ThreatIntelItem(
      service: (json['service'] as String?) ?? 'unknown',
      status: (json['status'] as String?) ?? 'unknown',
      liveCalled: json['liveCalled'] == true,
      degraded: json['degraded'] == true,
      scoreContribution: ((json['scoreContribution'] as num?) ?? 0).toInt(),
      summary: (json['summary'] as String?) ?? '',
      target: (json['target'] as String?) ?? '',
    );
  }
}

class ExtractedIndicators {
  final List<String> urlsDefanged;
  final List<String> domains;
  final String senderEmail;
  final String senderDomain;
  final List<String> phoneNumbers;
  final List<String> upiHandles;

  const ExtractedIndicators({
    required this.urlsDefanged,
    required this.domains,
    required this.senderEmail,
    required this.senderDomain,
    required this.phoneNumbers,
    required this.upiHandles,
  });

  factory ExtractedIndicators.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const ExtractedIndicators(
        urlsDefanged: [],
        domains: [],
        senderEmail: '',
        senderDomain: '',
        phoneNumbers: [],
        upiHandles: [],
      );
    }
    return ExtractedIndicators(
      urlsDefanged: _toStringList(json['urlsDefanged']),
      domains: _toStringList(json['domains']),
      senderEmail: (json['senderEmail'] as String?) ?? '',
      senderDomain: (json['senderDomain'] as String?) ?? '',
      phoneNumbers: _toStringList(json['phoneNumbers']),
      upiHandles: _toStringList(json['upiHandles']),
    );
  }
}

class TriageResult {
  final String caseId;
  final String processedAt;
  final String channel;
  final String sender;
  final String subject;
  final String sanitizedMessage;
  final String verdict;
  final int riskScore;
  final double confidence;
  final String category;
  final String summaryPlainEnglish;
  final List<String> redFlags;
  final List<String> safeSignals;
  final List<String> recommendedActions;
  final ExtractedIndicators indicators;
  final String threatIntelMode;
  final List<ThreatIntelItem> threatIntelReports;
  final List<String> degradedServices;
  final String aiStatus;
  final String reviewReason;
  final bool needsHumanReview;
  final String pendingApprovalAction;
  final String? reviewQueueId;
  final String persistenceStatus;
  final String analystStatus;

  const TriageResult({
    required this.caseId,
    required this.processedAt,
    required this.channel,
    required this.sender,
    required this.subject,
    required this.sanitizedMessage,
    required this.verdict,
    required this.riskScore,
    required this.confidence,
    required this.category,
    required this.summaryPlainEnglish,
    required this.redFlags,
    required this.safeSignals,
    required this.recommendedActions,
    required this.indicators,
    required this.threatIntelMode,
    required this.threatIntelReports,
    required this.degradedServices,
    required this.aiStatus,
    required this.reviewReason,
    required this.needsHumanReview,
    required this.pendingApprovalAction,
    this.reviewQueueId,
    required this.persistenceStatus,
    required this.analystStatus,
  });

  factory TriageResult.fromJson(Map<String, dynamic> json) {
    final tiMap = json['threatIntel'] is Map
        ? Map<String, dynamic>.from(json['threatIntel'] as Map)
        : <String, dynamic>{};
    final rawReports = tiMap['reports'] is List ? tiMap['reports'] as List : [];

    return TriageResult(
      caseId: (json['caseId'] as String?) ?? (json['id'] as String?) ?? '',
      processedAt: (json['processedAt'] as String?) ??
          (json['storedAt'] as String?) ??
          '',
      channel: (json['channel'] as String?) ?? 'sms',
      sender: (json['sender'] as String?) ?? '',
      subject: (json['subject'] as String?) ?? '',
      sanitizedMessage: (json['sanitizedMessage'] as String?) ?? '',
      verdict: (json['verdict'] as String?) ?? 'NEEDS_REVIEW',
      riskScore: ((json['riskScore'] as num?) ?? 0).toInt(),
      confidence: ((json['confidence'] as num?) ?? 0.5).toDouble(),
      category: (json['category'] as String?) ?? 'Unclear',
      summaryPlainEnglish: (json['summaryPlainEnglish'] as String?) ?? '',
      redFlags: _toStringList(json['redFlags']),
      safeSignals: _toStringList(json['safeSignals']),
      recommendedActions: _toStringList(json['recommendedActions']),
      indicators: ExtractedIndicators.fromJson(
        json['indicators'] is Map
            ? Map<String, dynamic>.from(json['indicators'] as Map)
            : null,
      ),
      threatIntelMode: (tiMap['mode'] as String?) ?? 'unknown',
      threatIntelReports: rawReports
          .whereType<Map>()
          .map((m) => ThreatIntelItem.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      degradedServices: _toStringList(tiMap['degradedServices']),
      aiStatus: (json['aiStatus'] as String?) ?? 'unknown',
      reviewReason: (json['reviewReason'] as String?) ?? '',
      needsHumanReview: json['needsHumanReview'] == true,
      pendingApprovalAction: (json['pendingApprovalAction'] as String?) ?? 'NONE',
      reviewQueueId: json['reviewQueueId'] as String?,
      persistenceStatus: (json['persistenceStatus'] as String?) ?? 'persisted',
      analystStatus: (json['analystStatus'] as String?) ?? '',
    );
  }
}

class ReviewItem {
  final String reviewId;
  final String caseId;
  final String queueType;
  final String priority;
  final String status;
  final String pendingApprovalAction;
  final String reviewReason;
  final String verdict;
  final int riskScore;
  final double confidence;
  final String category;
  final String channel;
  final String sender;
  final String subject;
  final String sanitizedMessage;
  final String summaryPlainEnglish;
  final List<String> redFlags;
  final ExtractedIndicators indicators;
  final List<ThreatIntelItem> threatIntelReports;
  final String createdAt;
  final String? reviewerId;
  final String? reviewerNote;
  final String? decision;

  const ReviewItem({
    required this.reviewId,
    required this.caseId,
    required this.queueType,
    required this.priority,
    required this.status,
    required this.pendingApprovalAction,
    required this.reviewReason,
    required this.verdict,
    required this.riskScore,
    required this.confidence,
    required this.category,
    required this.channel,
    required this.sender,
    required this.subject,
    required this.sanitizedMessage,
    required this.summaryPlainEnglish,
    required this.redFlags,
    required this.indicators,
    required this.threatIntelReports,
    required this.createdAt,
    this.reviewerId,
    this.reviewerNote,
    this.decision,
  });

  factory ReviewItem.fromJson(Map<String, dynamic> json) {
    final tiMap = json['threatIntel'] is Map
        ? Map<String, dynamic>.from(json['threatIntel'] as Map)
        : <String, dynamic>{};
    final rawReports = tiMap['reports'] is List ? tiMap['reports'] as List : [];

    return ReviewItem(
      reviewId: (json['reviewId'] as String?) ?? (json['id'] as String?) ?? '',
      caseId: (json['caseId'] as String?) ?? '',
      queueType: (json['queueType'] as String?) ?? 'UNCLEAR_VERDICT',
      priority: (json['priority'] as String?) ?? 'MEDIUM',
      status: (json['status'] as String?) ?? 'PENDING',
      pendingApprovalAction:
          (json['pendingApprovalAction'] as String?) ?? 'MANUAL_TRIAGE_DECISION',
      reviewReason: (json['reviewReason'] as String?) ?? '',
      verdict: (json['verdict'] as String?) ?? 'NEEDS_REVIEW',
      riskScore: ((json['riskScore'] as num?) ?? 50).toInt(),
      confidence: ((json['confidence'] as num?) ?? 0.5).toDouble(),
      category: (json['category'] as String?) ?? 'Unclear',
      channel: (json['channel'] as String?) ?? 'sms',
      sender: (json['sender'] as String?) ?? '',
      subject: (json['subject'] as String?) ?? '',
      sanitizedMessage: (json['sanitizedMessage'] as String?) ?? '',
      summaryPlainEnglish: (json['summaryPlainEnglish'] as String?) ?? '',
      redFlags: _toStringList(json['redFlags']),
      indicators: ExtractedIndicators.fromJson(
        json['indicators'] is Map
            ? Map<String, dynamic>.from(json['indicators'] as Map)
            : null,
      ),
      threatIntelReports: rawReports
          .whereType<Map>()
          .map((m) => ThreatIntelItem.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      createdAt: (json['createdAt'] as String?) ?? '',
      reviewerId: json['reviewerId'] as String?,
      reviewerNote: json['reviewerNote'] as String?,
      decision: json['decision'] as String?,
    );
  }
}

class CommunityScam {
  final String id;
  final String title;
  final String category;
  final String channel;
  final int riskScore;
  final String summaryPlainEnglish;
  final List<String> redFlags;
  final List<String> defangedDomains;
  final String verifiedBy;
  final String publishedAt;
  final int reportCount;
  final bool synthetic;

  const CommunityScam({
    required this.id,
    required this.title,
    required this.category,
    required this.channel,
    required this.riskScore,
    required this.summaryPlainEnglish,
    required this.redFlags,
    required this.defangedDomains,
    required this.verifiedBy,
    required this.publishedAt,
    required this.reportCount,
    required this.synthetic,
  });

  factory CommunityScam.fromJson(Map<String, dynamic> json) {
    return CommunityScam(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Verified Scam Pattern',
      category: (json['category'] as String?) ?? 'Other',
      channel: (json['channel'] as String?) ?? 'sms',
      riskScore: ((json['riskScore'] as num?) ?? 75).toInt(),
      summaryPlainEnglish: (json['summaryPlainEnglish'] as String?) ?? '',
      redFlags: _toStringList(json['redFlags']),
      defangedDomains: _toStringList(json['defangedDomains']),
      verifiedBy: (json['verifiedBy'] as String?) ?? 'analyst',
      publishedAt: (json['publishedAt'] as String?) ?? '',
      reportCount: ((json['reportCount'] as num?) ?? 1).toInt(),
      synthetic: json['synthetic'] == true,
    );
  }
}

class TrendingDigest {
  final String id;
  final String headline;
  final String advisory;
  final String topTip;
  final String windowLabel;
  final int totalReports;
  final String topCategory;
  final String sourceMode;
  final String generatedAt;

  const TrendingDigest({
    required this.id,
    required this.headline,
    required this.advisory,
    required this.topTip,
    required this.windowLabel,
    required this.totalReports,
    required this.topCategory,
    required this.sourceMode,
    required this.generatedAt,
  });

  factory TrendingDigest.fromJson(Map<String, dynamic> json) {
    return TrendingDigest(
      id: (json['id'] as String?) ?? '',
      headline: (json['headline'] as String?) ?? 'Trending Scam Advisory',
      advisory: (json['advisory'] as String?) ?? '',
      topTip: (json['topTip'] as String?) ?? '',
      windowLabel: (json['windowLabel'] as String?) ?? 'Last 7 Days',
      totalReports: ((json['totalReports'] as num?) ?? 0).toInt(),
      topCategory: (json['topCategory'] as String?) ?? 'None',
      sourceMode: (json['sourceMode'] as String?) ?? 'template',
      generatedAt: (json['generatedAt'] as String?) ?? '',
    );
  }
}

class HealthStatus {
  final bool backendOnline;
  final bool n8nReachable;
  final String n8nBaseUrl;
  final int totalCases;
  final int pendingReviews;
  final int communityReports;
  final int errorLogs;

  const HealthStatus({
    required this.backendOnline,
    required this.n8nReachable,
    required this.n8nBaseUrl,
    required this.totalCases,
    required this.pendingReviews,
    required this.communityReports,
    required this.errorLogs,
  });

  factory HealthStatus.fromJson(Map<String, dynamic> json) {
    final counts = json['counts'] is Map
        ? Map<String, dynamic>.from(json['counts'] as Map)
        : <String, dynamic>{};
    return HealthStatus(
      backendOnline: json['ok'] == true,
      n8nReachable: json['n8nReachable'] == true,
      n8nBaseUrl: (json['n8nBaseUrl'] as String?) ?? '',
      totalCases: ((counts['totalCases'] as num?) ?? 0).toInt(),
      pendingReviews: ((counts['pendingReviews'] as num?) ?? 0).toInt(),
      communityReports: ((counts['communityReports'] as num?) ?? 0).toInt(),
      errorLogs: ((counts['errorLogs'] as num?) ?? 0).toInt(),
    );
  }
}

List<String> _toStringList(Object? value) {
  if (value is! List) return const [];
  return value.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
}
