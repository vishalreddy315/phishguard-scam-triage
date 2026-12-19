import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/phishguard_theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/verdict_badge.dart';

class OpsScreen extends StatefulWidget {
  final PhishGuardApiService api;

  const OpsScreen({super.key, required this.api});

  @override
  State<OpsScreen> createState() => _OpsScreenState();
}

class _OpsScreenState extends State<OpsScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _ops;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.api.fetchOpsStatus();
      if (!mounted) return;
      setState(() {
        _ops = data;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'n8n Pipeline Health & Audit Monitor',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: PhishGuardTheme.navy,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_error != null) ...[
                ErrorBanner(message: _error!, onRetry: _load),
                const SizedBox(height: 12),
              ],
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_ops != null) ...[
                _buildConnectionCard(_ops!),
                const SizedBox(height: 14),
                _buildWorkflowList(_ops!),
                const SizedBox(height: 14),
                _buildAuditCard(_ops!),
                const SizedBox(height: 14),
                _buildErrorLogsCard(_ops!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConnectionCard(Map<String, dynamic> ops) {
    final reachable = ops['n8nReachable'] == true;
    final counts = ops['counts'] is Map
        ? Map<String, dynamic>.from(ops['counts'] as Map)
        : <String, dynamic>{};

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: PhishGuardTheme.panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SmallTag(
                text: reachable ? 'n8n Reachable' : 'n8n Offline',
                color: reachable ? PhishGuardTheme.safe : PhishGuardTheme.scam,
                background: reachable ? PhishGuardTheme.safeBg : PhishGuardTheme.scamBg,
                icon: reachable ? Icons.check_circle_rounded : Icons.error_outline_rounded,
              ),
              Text(
                'Base URL: ${ops['n8nBaseUrl'] ?? 'unknown'}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontFamily: 'monospace',
                  color: PhishGuardTheme.slate,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _MetricTile(label: 'Cases', value: '${counts['cases'] ?? 0}'),
              _MetricTile(label: 'Pending Reviews', value: '${counts['pendingReviews'] ?? 0}'),
              _MetricTile(label: 'Community Alerts', value: '${counts['communityReports'] ?? 0}'),
              _MetricTile(label: 'Audit Events', value: '${counts['auditEvents'] ?? 0}'),
              _MetricTile(label: 'Workflow Errors', value: '${counts['errors'] ?? 0}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWorkflowList(Map<String, dynamic> ops) {
    final workflows = ops['workflows'] is List ? ops['workflows'] as List : [];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: PhishGuardTheme.panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Exported n8n Workflows (Credential-Free)',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: PhishGuardTheme.navy,
            ),
          ),
          const SizedBox(height: 10),
          ...workflows.whereType<Map>().map(
                (w) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SmallTag(
                        text: 'WF ${w['id']}',
                        color: PhishGuardTheme.accentBlue,
                        background: PhishGuardTheme.accentBlueBg,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${w['name']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: PhishGuardTheme.navy,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              'Trigger: ${w['trigger']}',
                              style: const TextStyle(
                                color: PhishGuardTheme.mutedText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildAuditCard(Map<String, dynamic> ops) {
    final audits = ops['auditLogs'] is List ? ops['auditLogs'] as List : [];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: PhishGuardTheme.panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Human-Approval Audit Log',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: PhishGuardTheme.navy,
            ),
          ),
          const SizedBox(height: 10),
          if (audits.isEmpty)
            const Text(
              'No human-approval actions recorded yet.',
              style: TextStyle(fontSize: 13, color: PhishGuardTheme.mutedText),
            )
          else
            ...audits.take(15).whereType<Map>().map(
                  (a) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '• ${a['event']} — by ${a['approvedBy'] ?? 'system'} (case ${a['caseId'] ?? '-'})  ${a['note'] ?? ''}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: PhishGuardTheme.slate,
                      ),
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildErrorLogsCard(Map<String, dynamic> ops) {
    final errors = ops['errorLogs'] is List ? ops['errorLogs'] as List : [];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: PhishGuardTheme.panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'n8n Error Monitor (Workflow 03)',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: PhishGuardTheme.navy,
            ),
          ),
          const SizedBox(height: 10),
          if (errors.isEmpty)
            const Text(
              'No uncaught workflow crashes recorded.',
              style: TextStyle(fontSize: 13, color: PhishGuardTheme.safe),
            )
          else
            ...errors.take(10).whereType<Map>().map(
                  (e) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: PhishGuardTheme.scamBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: PhishGuardTheme.scamBorder),
                    ),
                    child: Text(
                      '[${e['severity']}] ${e['workflowName']} (${e['lastNodeExecuted']}): ${e['errorMessage']}',
                      style: const TextStyle(fontSize: 12.5, color: PhishGuardTheme.scam),
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _MetricTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 140),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PhishGuardTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: PhishGuardTheme.navy,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: PhishGuardTheme.mutedText,
            ),
          ),
        ],
      ),
    );
  }
}
