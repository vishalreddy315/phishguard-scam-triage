import 'package:flutter/material.dart';

import '../models/triage_models.dart';
import '../services/api_service.dart';
import '../theme/phishguard_theme.dart';
import '../widgets/approval_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/verdict_badge.dart';

class ReviewQueueScreen extends StatefulWidget {
  final PhishGuardApiService api;
  final VoidCallback onReviewUpdated;

  const ReviewQueueScreen({
    super.key,
    required this.api,
    required this.onReviewUpdated,
  });

  @override
  State<ReviewQueueScreen> createState() => _ReviewQueueScreenState();
}

class _ReviewQueueScreenState extends State<ReviewQueueScreen> {
  final _reviewerController = TextEditingController(text: 'analyst-demo');
  String _statusFilter = 'PENDING';
  bool _loading = true;
  String? _busyReviewId;
  String? _error;
  List<ReviewItem> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reviewerController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.api.fetchReviews(status: _statusFilter);
      if (!mounted) return;
      setState(() {
        _items = list;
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

  Future<void> _runDecision({
    required ReviewItem item,
    required String decision,
    required String actionTitle,
    required String warningText,
    required String confirmLabel,
    required bool isHighImpact,
  }) async {
    final reviewerId = _reviewerController.text.trim();
    if (reviewerId.length < 2) {
      setState(() => _error = 'Enter your Analyst Reviewer ID before deciding.');
      return;
    }

    final result = await showHumanApprovalDialog(
      context: context,
      item: item,
      actionTitle: actionTitle,
      warningText: warningText,
      confirmButtonLabel: confirmLabel,
      isHighImpact: isHighImpact,
    );
    if (result == null) return;

    setState(() {
      _busyReviewId = item.reviewId;
      _error = null;
    });

    try {
      await widget.api.submitReviewDecision(
        reviewId: item.reviewId,
        decision: decision,
        reviewerId: reviewerId,
        reviewerNote: result.reviewerNote,
        humanConfirmed: result.humanConfirmed,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Human decision "$decision" executed via n8n Workflow 02.'),
          backgroundColor: PhishGuardTheme.navy,
        ),
      );
      setState(() => _busyReviewId = null);
      widget.onReviewUpdated();
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _busyReviewId = null;
      });
    }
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
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Human-in-the-Loop Review Queue',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: PhishGuardTheme.navy,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Unclear cases and high-impact actions (publishing publicly or blocking domains) wait here until a human approves them via n8n Workflow 02.',
                        style: TextStyle(fontSize: 12.5, color: PhishGuardTheme.mutedText),
                      ),
                    ],
                  ),
                  SizedBox(
                    width: 220,
                    child: TextField(
                      controller: _reviewerController,
                      decoration: const InputDecoration(
                        labelText: 'Reviewer ID',
                        prefixIcon: Icon(Icons.badge_outlined, size: 18),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ...['PENDING', 'RESOLVED_SCAM', 'BLOCK_APPROVED', 'RESOLVED_SAFE', 'ESCALATED', 'ALL']
                      .map(
                    (s) => ChoiceChip(
                      label: Text(s.replaceAll('_', ' ')),
                      selected: _statusFilter == s,
                      onSelected: (_) {
                        setState(() => _statusFilter = s);
                        _load();
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh queue',
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_error != null) ...[
                ErrorBanner(message: _error!, onRetry: _load),
                const SizedBox(height: 12),
              ],
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _items.isEmpty
                        ? EmptyStatePanel(
                            icon: Icons.task_alt_rounded,
                            title: _statusFilter == 'PENDING'
                                ? 'Review queue is clear'
                                : 'No items with status $_statusFilter',
                            subtitle:
                                'Submit a high-risk scam or unclear message in Triage to watch n8n stage it here for human approval.',
                            actionLabel: 'Refresh Queue',
                            onAction: _load,
                          )
                        : ListView.separated(
                            itemCount: _items.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (ctx, i) => _buildReviewCard(_items[i]),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReviewCard(ReviewItem item) {
    final busy = _busyReviewId == item.reviewId;
    final isPending = item.status == 'PENDING';
    final isPublishApproval = item.queueType == 'APPROVAL_TO_PUBLISH';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: PhishGuardTheme.panelDecoration(
        borderColor: isPending && isPublishApproval
            ? PhishGuardTheme.scamBorder
            : PhishGuardTheme.border,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              VerdictBadge(verdict: item.verdict, compact: true),
              SmallTag(
                text: isPublishApproval ? 'APPROVAL TO PUBLISH' : 'UNCLEAR VERDICT',
                color: isPublishApproval
                    ? PhishGuardTheme.scam
                    : PhishGuardTheme.review,
                background: isPublishApproval
                    ? PhishGuardTheme.scamBg
                    : PhishGuardTheme.reviewBg,
                icon: isPublishApproval ? Icons.gavel_rounded : Icons.help_outline_rounded,
              ),
              SmallTag(text: 'Risk ${item.riskScore}/100'),
              SmallTag(text: item.category),
              SmallTag(text: 'Status: ${item.status}'),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.summaryPlainEnglish,
            style: const TextStyle(
              fontSize: 14,
              color: PhishGuardTheme.navy,
              height: 1.4,
            ),
          ),
          if (item.reviewReason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Queue reason: ${item.reviewReason}',
              style: const TextStyle(
                fontSize: 12.5,
                color: PhishGuardTheme.review,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: PhishGuardTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sender: ${item.sender.isNotEmpty ? item.sender : "(none)"}  •  Channel: ${item.channel.toUpperCase()}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: PhishGuardTheme.mutedText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  item.sanitizedMessage,
                  maxLines: 4,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: PhishGuardTheme.slate,
                    height: 1.35,
                  ),
                ),
                if (item.indicators.domains.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Domains (defanged): ${item.indicators.domains.map((d) => d.replaceAll('.', '[.]')).join(', ')}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontFamily: 'monospace',
                      color: PhishGuardTheme.navy,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!isPending && item.reviewerId != null) ...[
            const SizedBox(height: 10),
            Text(
              'Decided by ${item.reviewerId} (${item.decision ?? item.status})'
              '${item.reviewerNote != null && item.reviewerNote!.isNotEmpty ? ' — "${item.reviewerNote}"' : ''}',
              style: const TextStyle(
                fontSize: 12.5,
                color: PhishGuardTheme.accentBlue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (isPending) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: PhishGuardTheme.scam,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  onPressed: busy
                      ? null
                      : () => _runDecision(
                            item: item,
                            decision: 'APPROVE_SCAM_PUBLISH',
                            actionTitle: 'Approve & Publish to Community Feed',
                            warningText:
                                'Publishing adds this anonymized scam alert to the public Community Feed. Because public alerts can impact reputations if wrong, explicit human approval is required.',
                            confirmLabel: 'Approve & Publish',
                            isHighImpact: true,
                          ),
                  icon: const Icon(Icons.campaign_rounded, size: 17),
                  label: const Text('Approve & Publish'),
                ),
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () => _runDecision(
                            item: item,
                            decision: 'APPROVE_BLOCK_DOMAIN',
                            actionTitle: 'Approve External Blocklist Report',
                            warningText:
                                'This dispatches an external blocklist/abuse report request via n8n Workflow 02 (hard to undo). Only approve verified malicious domains.',
                            confirmLabel: 'Approve Blocklist',
                            isHighImpact: true,
                          ),
                  icon: const Icon(Icons.block_rounded, size: 17),
                  label: const Text('Block Domain'),
                ),
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () => _runDecision(
                            item: item,
                            decision: 'MARK_SAFE_FALSE_POSITIVE',
                            actionTitle: 'Confirm Safe / False Positive',
                            warningText:
                                'This marks the case as safe and records analyst feedback so it is not published to the Community Feed.',
                            confirmLabel: 'Mark Safe',
                            isHighImpact: false,
                          ),
                  icon: const Icon(Icons.verified_user_outlined, size: 17),
                  label: const Text('Mark Safe'),
                ),
                TextButton.icon(
                  onPressed: busy
                      ? null
                      : () => _runDecision(
                            item: item,
                            decision: 'ESCALATE_INVESTIGATION',
                            actionTitle: 'Escalate Priority',
                            warningText:
                                'Flags this case as HIGH priority for senior analyst investigation.',
                            confirmLabel: 'Escalate',
                            isHighImpact: false,
                          ),
                  icon: const Icon(Icons.priority_high_rounded, size: 17),
                  label: const Text('Escalate'),
                ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
