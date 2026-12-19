import 'package:flutter/material.dart';

import '../models/triage_models.dart';
import '../theme/phishguard_theme.dart';

class ApprovalDecisionResult {
  final String reviewerNote;
  final bool humanConfirmed;

  const ApprovalDecisionResult({
    required this.reviewerNote,
    required this.humanConfirmed,
  });
}

/// Explicit Human-in-the-Loop confirmation modal required before n8n Workflow 02
/// performs risky or hard-to-undo actions (publishing publicly or blocking a domain).
Future<ApprovalDecisionResult?> showHumanApprovalDialog({
  required BuildContext context,
  required ReviewItem item,
  required String actionTitle,
  required String warningText,
  required String confirmButtonLabel,
  required bool isHighImpact,
}) {
  return showDialog<ApprovalDecisionResult>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _HumanApprovalDialog(
      item: item,
      actionTitle: actionTitle,
      warningText: warningText,
      confirmButtonLabel: confirmButtonLabel,
      isHighImpact: isHighImpact,
    ),
  );
}

class _HumanApprovalDialog extends StatefulWidget {
  final ReviewItem item;
  final String actionTitle;
  final String warningText;
  final String confirmButtonLabel;
  final bool isHighImpact;

  const _HumanApprovalDialog({
    required this.item,
    required this.actionTitle,
    required this.warningText,
    required this.confirmButtonLabel,
    required this.isHighImpact,
  });

  @override
  State<_HumanApprovalDialog> createState() => _HumanApprovalDialogState();
}

class _HumanApprovalDialogState extends State<_HumanApprovalDialog> {
  final _noteController = TextEditingController();
  bool _confirmed = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.isHighImpact
        ? PhishGuardTheme.scam
        : PhishGuardTheme.accentBlue;

    return AlertDialog(
      title: Row(
        children: [
          Icon(
            widget.isHighImpact
                ? Icons.gavel_rounded
                : Icons.verified_user_outlined,
            color: accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.actionTitle,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: widget.isHighImpact
                      ? PhishGuardTheme.scamBg
                      : PhishGuardTheme.accentBlueBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: widget.isHighImpact
                        ? PhishGuardTheme.scamBorder
                        : PhishGuardTheme.border,
                  ),
                ),
                child: Text(
                  widget.warningText,
                  style: TextStyle(
                    fontSize: 13,
                    color: widget.isHighImpact
                        ? PhishGuardTheme.scam
                        : PhishGuardTheme.navy,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Case: ${widget.item.caseId} • ${widget.item.category} (${widget.item.riskScore}/100)',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: PhishGuardTheme.slate,
                ),
              ),
              if (widget.item.indicators.domains.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Domains: ${widget.item.indicators.domains.map((d) => d.replaceAll('.', '[.]')).join(', ')}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontFamily: 'monospace',
                    color: PhishGuardTheme.mutedText,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Analyst review note',
                  hintText: 'Brief reason for this decision (recorded in audit log)',
                ),
              ),
              if (widget.isHighImpact) ...[
                const SizedBox(height: 10),
                CheckboxListTile(
                  value: _confirmed,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    'I have verified this report contains no real personal data and approve executing this action via n8n.',
                    style: TextStyle(fontSize: 12.5, color: PhishGuardTheme.navy),
                  ),
                  onChanged: (v) => setState(() => _confirmed = v ?? false),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: accent),
          onPressed: (!widget.isHighImpact || _confirmed)
              ? () => Navigator.of(context).pop(
                    ApprovalDecisionResult(
                      reviewerNote: _noteController.text.trim(),
                      humanConfirmed: widget.isHighImpact ? _confirmed : true,
                    ),
                  )
              : null,
          child: Text(widget.confirmButtonLabel),
        ),
      ],
    );
  }
}
