import 'package:flutter/material.dart';

import '../models/triage_models.dart';
import '../services/api_service.dart';
import '../theme/phishguard_theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/indicators_panel.dart';
import '../widgets/verdict_badge.dart';

class TriageScreen extends StatefulWidget {
  final PhishGuardApiService api;
  final HealthStatus? health;
  final VoidCallback onCaseSubmitted;
  final VoidCallback onOpenReviewQueue;

  const TriageScreen({
    super.key,
    required this.api,
    required this.health,
    required this.onCaseSubmitted,
    required this.onOpenReviewQueue,
  });

  @override
  State<TriageScreen> createState() => _TriageScreenState();
}

class _TriageScreenState extends State<TriageScreen> {
  final _senderController = TextEditingController();
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();

  String _channel = 'sms';
  bool _submitting = false;
  String? _error;
  TriageResult? _result;
  List<SyntheticSample> _samples = _defaultSamples;

  static const _defaultSamples = <SyntheticSample>[
    SyntheticSample(
      id: 'sample-bank-kyc',
      label: 'Fake Bank KYC SMS',
      category: 'Bank Impersonation',
      channel: 'sms',
      expectedVerdict: 'SCAM',
      sender: 'AURORA-ALERT <alerts@aurorabank-verify-kyc.invalid>',
      subject: 'Urgent: Account Suspended in 2 Hours',
      message:
          'DEAR CUSTOMER, Your AuroraBank netbanking will be BLOCKED today due to expired KYC. Update immediately at hxxp://aurorabank-kyc-update.invalid/login?id=99182 or call +1-555-0194. Do not share OTP except inside our portal.',
    ),
    SyntheticSample(
      id: 'sample-fake-job',
      label: 'Fake Remote Job Offer',
      category: 'Fake Job Offer',
      channel: 'email',
      expectedVerdict: 'SCAM',
      sender: 'HR Recruiter <talent.desk@cresthire-careers.invalid>',
      subject: 'Congrats! Remote Data Analyst — \$450/day, No Interview',
      message:
          'Hello Candidate, You are pre-selected for a work-from-home role paying \$450/day for 2 hours daily! To release your starter laptop kit, pay a refundable \$99 registration deposit via UPI: cresthire.kit@novapay.invalid or click https://tinyurl.example.invalid/cresthire-onboarding within 24 hours.',
    ),
    SyntheticSample(
      id: 'sample-ambiguous-recruiter',
      label: 'Unclear Recruiter Outreach',
      category: 'Ambiguous',
      channel: 'email',
      expectedVerdict: 'NEEDS_REVIEW',
      sender: 'Maya Patel (External) <maya.patel@northstar-staffing.example>',
      subject: 'Following up on Backend Developer opening',
      message:
          'Hi Alex, I noticed your public Dart portfolio and thought of a contract role with a fintech client in Austin. Details are at https://northstar-staffing.example/roles/dart-402 — let me know if Tuesday works. No fee or payment is requested.',
    ),
    SyntheticSample(
      id: 'sample-legit-newsletter',
      label: 'Legitimate Digest',
      category: 'Legitimate',
      channel: 'email',
      expectedVerdict: 'LIKELY_SAFE',
      sender: 'Engineering Digest <digest@example.org>',
      subject: 'Weekly Open Source Release Notes',
      message:
          'Hi team, Here is this week\'s summary of package updates and changelogs from our internal engineering forum. No action is required. You can read the notes anytime on our regular intranet portal or unsubscribe in your account preferences.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadSamples();
  }

  @override
  void dispose() {
    _senderController.dispose();
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadSamples() async {
    try {
      final fetched = await widget.api.fetchSamples();
      if (mounted && fetched.isNotEmpty) {
        setState(() => _samples = fetched);
      }
    } catch (_) {
      // Keep built-in synthetic samples if backend is still starting.
    }
  }

  void _applySample(SyntheticSample sample) {
    setState(() {
      _channel = sample.channel;
      _senderController.text = sample.sender;
      _subjectController.text = sample.subject;
      _messageController.text = sample.message;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final msg = _messageController.text.trim();
    if (msg.length < 5) {
      setState(() {
        _error = 'Paste at least 5 characters of a suspicious message or tap a synthetic sample above.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final res = await widget.api.submitTriage(
        channel: _channel,
        sender: _senderController.text.trim(),
        subject: _subjectController.text.trim(),
        message: msg,
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _submitting = false;
      });
      widget.onCaseSubmitted();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _submitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unexpected error while analyzing message: $e';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 980;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1260),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSafetyBanner(),
                  const SizedBox(height: 16),
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 5, child: _buildComposerCard()),
                        const SizedBox(width: 20),
                        Expanded(flex: 6, child: _buildResultColumn()),
                      ],
                    )
                  else ...[
                    _buildComposerCard(),
                    const SizedBox(height: 16),
                    _buildResultColumn(),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSafetyBanner() {
    final health = widget.health;
    final online = health != null && health.backendOnline && health.n8nReachable;
    final color = online ? PhishGuardTheme.safe : PhishGuardTheme.review;
    final bg = online ? PhishGuardTheme.safeBg : PhishGuardTheme.reviewBg;
    final border = online ? PhishGuardTheme.safeBorder : PhishGuardTheme.reviewBorder;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: PhishGuardTheme.accentBlueBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.science_outlined, size: 18, color: PhishGuardTheme.accentBlue),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Synthetic demo data only — never submit real passwords, OTPs, or personal data. Core logic runs inside n8n.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: PhishGuardTheme.navy,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  online ? Icons.check_circle_rounded : Icons.cloud_off_rounded,
                  size: 14,
                  color: color,
                ),
                const SizedBox(width: 6),
                Text(
                  health == null
                      ? 'Checking n8n...'
                      : (online ? 'n8n Connected' : 'n8n / Backend Offline'),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComposerCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: PhishGuardTheme.panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Forward Suspicious Message',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: PhishGuardTheme.navy,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Paste an SMS, email, WhatsApp, or job offer message. n8n extracts links and sender clues, runs threat intelligence + AI analysis, and queues unclear cases for human review.',
            style: TextStyle(
              fontSize: 13,
              color: PhishGuardTheme.mutedText,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Quick synthetic samples',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: PhishGuardTheme.slate,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _samples
                .map(
                  (sample) => ActionChip(
                    label: Text(sample.label, style: const TextStyle(fontSize: 12)),
                    avatar: Icon(
                      sample.expectedVerdict == 'SCAM'
                          ? Icons.warning_amber_rounded
                          : sample.expectedVerdict == 'NEEDS_REVIEW'
                              ? Icons.help_outline_rounded
                              : Icons.verified_outlined,
                      size: 16,
                      color: PhishGuardTheme.verdictColor(sample.expectedVerdict),
                    ),
                    onPressed: _submitting ? null : () => _applySample(sample),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          const Text(
            'Channel',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: PhishGuardTheme.slate,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: ['sms', 'email', 'whatsapp', 'social', 'other'].map((ch) {
              final selected = _channel == ch;
              return ChoiceChip(
                label: Text(ch.toUpperCase()),
                selected: selected,
                onSelected: _submitting ? null : (_) => setState(() => _channel = ch),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _senderController,
            enabled: !_submitting,
            decoration: const InputDecoration(
              labelText: 'Sender (optional)',
              hintText: 'e.g. alerts@aurorabank-verify-kyc.invalid or +1-555-0194',
              prefixIcon: Icon(Icons.alternate_email_rounded, size: 18),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _subjectController,
            enabled: !_submitting,
            decoration: const InputDecoration(
              labelText: 'Subject / Header (optional)',
              hintText: 'e.g. Urgent: Account Suspended',
              prefixIcon: Icon(Icons.subject_rounded, size: 18),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _messageController,
            enabled: !_submitting,
            minLines: 6,
            maxLines: 10,
            decoration: const InputDecoration(
              labelText: 'Message body *',
              hintText: 'Paste the forwarded message here (use synthetic examples only)...',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 14),
          if (_error != null) ...[
            ErrorBanner(message: _error!, onRetry: _submit),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.radar_rounded),
                  label: Text(
                    _submitting ? 'Running n8n Triage Pipeline...' : 'Analyze via n8n',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: _submitting
                    ? null
                    : () => setState(() {
                          _senderController.clear();
                          _subjectController.clear();
                          _messageController.clear();
                          _error = null;
                        }),
                child: const Text('Clear'),
              ),
            ],
          ),
          if (_submitting) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: PhishGuardTheme.border),
              ),
              child: const Text(
                'Pipeline: Redact PII -> Extract links/sender -> URLhaus + VirusTotal + RDAP -> Gemini AI / fallback -> Verdict branch & human-review queue.',
                style: TextStyle(fontSize: 12, color: PhishGuardTheme.mutedText),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResultColumn() {
    final result = _result;
    if (result == null) {
      return const EmptyStatePanel(
        icon: Icons.shield_outlined,
        title: 'Ready to Triage a Message',
        subtitle:
            'Choose a synthetic sample on the left or paste a suspicious message, then press "Analyze via n8n" to inspect the risk score, plain-English explanation, and threat intelligence checks.',
      );
    }

    final isScamOrReview =
        result.verdict == 'SCAM' || result.verdict == 'NEEDS_REVIEW';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: PhishGuardTheme.panelDecoration(
            borderColor: PhishGuardTheme.verdictBorder(result.verdict),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  RiskScoreGauge(
                    score: result.riskScore,
                    verdict: result.verdict,
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        VerdictBadge(verdict: result.verdict),
                        const SizedBox(height: 8),
                        Text(
                          result.category,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: PhishGuardTheme.navy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            SmallTag(
                              text: 'Confidence ${(result.confidence * 100).round()}%',
                              icon: Icons.insights_rounded,
                            ),
                            SmallTag(
                              text: 'TI: ${result.threatIntelMode}',
                              icon: Icons.hub_outlined,
                            ),
                            SmallTag(
                              text: result.aiStatus == 'live_gemini'
                                  ? 'AI: Live Gemini'
                                  : 'AI: Fallback Rules',
                              color: result.aiStatus == 'live_gemini'
                                  ? PhishGuardTheme.accentBlue
                                  : PhishGuardTheme.review,
                              background: result.aiStatus == 'live_gemini'
                                  ? PhishGuardTheme.accentBlueBg
                                  : PhishGuardTheme.reviewBg,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Plain-English Explanation',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: PhishGuardTheme.mutedText,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                result.summaryPlainEnglish,
                style: const TextStyle(
                  fontSize: 14.5,
                  color: PhishGuardTheme.navy,
                  height: 1.48,
                ),
              ),
              if (result.recommendedActions.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(
                  'What You Should Do Next',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: PhishGuardTheme.mutedText,
                  ),
                ),
                const SizedBox(height: 8),
                ...result.recommendedActions.map(
                  (action) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.arrow_right_rounded,
                          size: 20,
                          color: PhishGuardTheme.accentBlue,
                        ),
                        Expanded(
                          child: Text(
                            action,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: PhishGuardTheme.slate,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (isScamOrReview) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: PhishGuardTheme.reviewBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: PhishGuardTheme.reviewBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.how_to_reg_rounded,
                        color: PhishGuardTheme.review,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              result.verdict == 'SCAM'
                                  ? 'Human Approval Required Before Publishing or Blocking'
                                  : 'Queued for Human Analyst Review',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: PhishGuardTheme.navy,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              result.reviewReason.isNotEmpty
                                  ? result.reviewReason
                                  : 'Risky or public actions never execute automatically.',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: PhishGuardTheme.slate,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: widget.onOpenReviewQueue,
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 32),
                              ),
                              icon: const Icon(Icons.open_in_new_rounded, size: 16),
                              label: const Text('Open Review Queue'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        IndicatorsPanel(
          indicators: result.indicators,
          threatIntelReports: result.threatIntelReports,
          redFlags: result.redFlags,
          safeSignals: result.safeSignals,
        ),
      ],
    );
  }
}
