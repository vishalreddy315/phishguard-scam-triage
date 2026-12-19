import 'package:flutter/material.dart';

import '../theme/phishguard_theme.dart';

class VerdictBadge extends StatelessWidget {
  final String verdict;
  final bool compact;

  const VerdictBadge({
    super.key,
    required this.verdict,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = PhishGuardTheme.verdictColor(verdict);
    final bg = PhishGuardTheme.verdictBg(verdict);
    final border = PhishGuardTheme.verdictBorder(verdict);
    final icon = PhishGuardTheme.verdictIcon(verdict);
    final label = PhishGuardTheme.verdictLabel(verdict);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: compact ? 5 : 8,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 15 : 18, color: fg),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w700,
              fontSize: compact ? 12 : 13,
            ),
          ),
        ],
      ),
    );
  }
}

class RiskScoreGauge extends StatelessWidget {
  final int score;
  final String verdict;
  final double size;

  const RiskScoreGauge({
    super.key,
    required this.score,
    required this.verdict,
    this.size = 86,
  });

  @override
  Widget build(BuildContext context) {
    final color = PhishGuardTheme.verdictColor(verdict);
    final progress = (score.clamp(0, 100)) / 100.0;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 8,
              backgroundColor: PhishGuardTheme.border,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              strokeCap: StrokeCap.round,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$score',
                style: TextStyle(
                  fontSize: size * 0.28,
                  fontWeight: FontWeight.w800,
                  color: color,
                  height: 1.0,
                ),
              ),
              const Text(
                '/ 100',
                style: TextStyle(
                  fontSize: 11,
                  color: PhishGuardTheme.mutedText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class SmallTag extends StatelessWidget {
  final String text;
  final Color color;
  final Color background;
  final IconData? icon;

  const SmallTag({
    super.key,
    required this.text,
    this.color = PhishGuardTheme.slate,
    this.background = const Color(0xFFF1F5F9),
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
