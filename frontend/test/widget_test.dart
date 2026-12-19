import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:phishguard_app/main.dart';
import 'package:phishguard_app/services/api_service.dart';
import 'package:phishguard_app/widgets/verdict_badge.dart';

void main() {
  testWidgets('PhishGuard renders primary triage workspace', (tester) async {
    final mockClient = MockClient((req) async {
      if (req.url.path == '/api/health') {
        return http.Response(
          jsonEncode({
            'ok': true,
            'n8nReachable': true,
            'n8nBaseUrl': 'http://localhost:5678',
            'counts': {
              'totalCases': 2,
              'pendingReviews': 1,
              'communityReports': 3,
              'errorLogs': 0,
            },
          }),
          200,
        );
      }
      if (req.url.path == '/api/samples') {
        return http.Response(jsonEncode([]), 200);
      }
      return http.Response('{}', 200);
    });

    await tester.pumpWidget(
      PhishGuardApp(
        api: PhishGuardApiService(
          baseUrl: 'http://localhost:8080',
          client: mockClient,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PhishGuard'), findsOneWidget);
    expect(find.text('Forward Suspicious Message'), findsOneWidget);
    expect(find.text('Analyze via n8n'), findsOneWidget);
    expect(find.text('n8n Connected'), findsOneWidget);
  });

  testWidgets('VerdictBadge maps verdict labels cleanly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: VerdictBadge(verdict: 'SCAM'),
        ),
      ),
    );
    expect(find.text('Likely Scam'), findsOneWidget);
  });
}
