import 'dart:io';

import 'package:phishguard_backend/config.dart';
import 'package:phishguard_backend/routes/api_router.dart';
import 'package:phishguard_backend/services/n8n_client.dart';
import 'package:phishguard_backend/services/store.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_cors_headers/shelf_cors_headers.dart';

Future<void> main() async {
  final config = AppConfig.load();
  final store = PhishGuardStore(config.dataDir);
  await store.init();

  final n8nClient = N8nClient(config);
  final apiRouter = ApiRouter(config: config, store: store, n8n: n8nClient);

  final handler = const Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(
        corsHeaders(
          headers: {
            ACCESS_CONTROL_ALLOW_ORIGIN: '*',
            ACCESS_CONTROL_ALLOW_METHODS: 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
            ACCESS_CONTROL_ALLOW_HEADERS:
                'Origin, Content-Type, Accept, Authorization, X-PhishGuard-Internal-Key',
          },
        ),
      )
      .addHandler(apiRouter.router.call);

  final server = await io.serve(handler, config.host, config.port);
  stdout.writeln(
    'PhishGuard Dart backend listening on http://${server.address.host}:${server.port}',
  );
  stdout.writeln('Forwarding core triage logic to n8n: ${config.n8nTriageWebhookUrl}');
  stdout.writeln('Forwarding review approvals to n8n: ${config.n8nReviewApprovalWebhookUrl}');

  ProcessSignal.sigint.watch().listen((_) async {
    stdout.writeln('\nShutting down PhishGuard backend...');
    n8nClient.close();
    await server.close(force: true);
    exit(0);
  });
}
