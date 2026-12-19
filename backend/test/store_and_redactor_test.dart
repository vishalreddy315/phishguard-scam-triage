import 'dart:io';

import 'package:phishguard_backend/services/redactor.dart';
import 'package:phishguard_backend/services/store.dart';
import 'package:test/test.dart';

void main() {
  group('PiiRedactor', () {
    test('redacts card-like numbers and inline OTP/PIN secrets', () {
      const sample = 'Card 4111 2222 3333 4444 with OTP: 984321 and PIN=4455';
      final cleaned = PiiRedactor.redact(sample);
      expect(cleaned, contains('[REDACTED_CARD_NUMBER]'));
      expect(cleaned, contains('OTP: [REDACTED]'));
      expect(cleaned, contains('PIN: [REDACTED]'));
      expect(cleaned, isNot(contains('984321')));
    });

    test('defangs domains safely', () {
      expect(
        PiiRedactor.defangDomain('aurorabank-kyc-update.invalid'),
        equals('aurorabank-kyc-update[.]invalid'),
      );
    });

    test('compares internal keys cleanly', () {
      expect(PiiRedactor.constantTimeEquals('secret-1', 'secret-1'), isTrue);
      expect(PiiRedactor.constantTimeEquals('secret-1', 'secret-2'), isFalse);
      expect(PiiRedactor.constantTimeEquals('short', 'longer'), isFalse);
    });
  });

  group('PhishGuardStore', () {
    late Directory tempDir;
    late PhishGuardStore store;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('phishguard_store_test');
      store = PhishGuardStore(tempDir.path);
      await store.init();
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('seeds synthetic community feed on first launch', () {
      expect(store.communityFeed, isNotEmpty);
      expect(store.digests, isNotEmpty);
      expect(store.topCategories(), isNotEmpty);
    });

    test('enqueues review, publishes anonymized scam, and records audit event', () async {
      final enqueued = await store.enqueueReview({
        'caseId': 'pg-test-1',
        'queueType': 'APPROVAL_TO_PUBLISH',
        'priority': 'HIGH',
        'verdict': 'SCAM',
        'riskScore': 92,
        'category': 'Fake Job Offer',
        'channel': 'email',
        'sanitizedMessage': 'Pay a deposit for remote role.',
      });

      final reviewId = enqueued['reviewId'] as String;
      expect(store.reviews.first['status'], equals('PENDING'));

      await store.publishCommunityScam({
        'caseId': 'pg-test-1',
        'reviewId': reviewId,
        'category': 'Fake Job Offer',
        'channel': 'email',
        'riskScore': 92,
        'defangedDomains': ['fake-jobs-demo[.]invalid'],
        'reviewerId': 'analyst-alex',
        'reviewerNote': 'Confirmed phishing pattern.',
      });

      expect(store.findReview(reviewId)?['status'], equals('RESOLVED_SCAM'));
      expect(store.auditLogs.first['event'], equals('COMMUNITY_SCAM_PUBLISHED'));
    });
  });
}
