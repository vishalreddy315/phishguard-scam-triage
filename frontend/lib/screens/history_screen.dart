import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/triage_models.dart';
import '../services/api_service.dart';
import '../theme/phishguard_theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/indicators_panel.dart';
import '../widgets/verdict_badge.dart';

class HistoryScreen extends StatefulWidget {
  final PhishGuardApiService api;

  const HistoryScreen({super.key, required this.api});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchController = TextEditingController();
  String _verdictFilter = 'ALL';
  bool _loading = true;
  String? _error;
  List<TriageResult> _cases = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.api.fetchCases(
        verdict: _verdictFilter,
        query: _searchController.text,
      );
      if (!mounted) return;
      setState(() {
        _cases = data;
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

  void _showDetail(TriageResult item) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680, maxHeight: 720),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    VerdictBadge(verdict: item.verdict, compact: true),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.category,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: PhishGuardTheme.navy,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.summaryPlainEnglish,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.45,
                            color: PhishGuardTheme.navy,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: PhishGuardTheme.border),
                          ),
                          child: SelectableText(
                            item.sanitizedMessage,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: PhishGuardTheme.slate,
                              height: 1.4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        IndicatorsPanel(
                          indicators: item.indicators,
                          threatIntelReports: item.threatIntelReports,
                          redFlags: item.redFlags,
                          safeSignals: item.safeSignals,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  const Text(
                    'Triaged Message History',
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onSubmitted: (_) => _load(),
                      decoration: InputDecoration(
                        hintText: 'Search sender, subject, message, or category...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.arrow_forward_rounded),
                          onPressed: _load,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: ['ALL', 'SCAM', 'NEEDS_REVIEW', 'LIKELY_SAFE'].map((v) {
                  return ChoiceChip(
                    label: Text(v == 'ALL' ? 'All' : PhishGuardTheme.verdictLabel(v)),
                    selected: _verdictFilter == v,
                    onSelected: (_) {
                      setState(() => _verdictFilter = v);
                      _load();
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              if (_error != null) ...[
                ErrorBanner(message: _error!, onRetry: _load),
                const SizedBox(height: 12),
              ],
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _cases.isEmpty
                        ? EmptyStatePanel(
                            icon: Icons.history_rounded,
                            title: 'No triaged messages yet',
                            subtitle:
                                'Submit a synthetic message in the Triage tab to see n8n verdicts stored here.',
                            actionLabel: 'Reload',
                            onAction: _load,
                          )
                        : ListView.separated(
                            itemCount: _cases.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (ctx, i) {
                              final c = _cases[i];
                              return InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _showDetail(c),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: PhishGuardTheme.panelDecoration(radius: 14),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      RiskScoreGauge(
                                        score: c.riskScore,
                                        verdict: c.verdict,
                                        size: 62,
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 6,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                VerdictBadge(
                                                  verdict: c.verdict,
                                                  compact: true,
                                                ),
                                                SmallTag(text: c.channel.toUpperCase()),
                                                SmallTag(text: c.category),
                                                if (c.analystStatus.isNotEmpty)
                                                  SmallTag(
                                                    text: 'Analyst: ${c.analystStatus}',
                                                    color: PhishGuardTheme.accentBlue,
                                                    background: PhishGuardTheme.accentBlueBg,
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              c.summaryPlainEnglish,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                color: PhishGuardTheme.navy,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${c.sender.isNotEmpty ? c.sender : "(no sender)"} • ${_formatTime(c.processedAt)}',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: PhishGuardTheme.mutedText,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: PhishGuardTheme.mutedText,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return DateFormat('MMM d, HH:mm').format(dt);
  }
}
