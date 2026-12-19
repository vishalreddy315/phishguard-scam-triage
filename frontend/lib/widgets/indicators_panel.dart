import 'package:flutter/material.dart';

import '../models/triage_models.dart';
import '../theme/phishguard_theme.dart';
import 'verdict_badge.dart';

class IndicatorsPanel extends StatelessWidget {
  final ExtractedIndicators indicators;
  final List<ThreatIntelItem> threatIntelReports;
  final List<String> redFlags;
  final List<String> safeSignals;

  const IndicatorsPanel({
    super.key,
    required this.indicators,
    required this.threatIntelReports,
    required this.redFlags,
    this.safeSignals = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (redFlags.isNotEmpty) ...[
          _SectionCard(
            title: 'Why It Looks Risky',
            icon: Icons.flag_outlined,
            iconColor: PhishGuardTheme.scam,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: redFlags
                  .map(
                    (flag) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 3),
                            child: Icon(
                              Icons.error_outline_rounded,
                              size: 16,
                              color: PhishGuardTheme.scam,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              flag,
                              style: const TextStyle(
                                color: PhishGuardTheme.navy,
                                fontSize: 13.5,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (safeSignals.isNotEmpty) ...[
          _SectionCard(
            title: 'Low-Risk Signals',
            icon: Icons.check_circle_outline_rounded,
            iconColor: PhishGuardTheme.safe,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: safeSignals
                  .map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: PhishGuardTheme.safe,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s,
                              style: const TextStyle(
                                color: PhishGuardTheme.slate,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
        ],
        _SectionCard(
          title: 'Extracted Sender & Links (Defanged for Safety)',
          icon: Icons.link_off_rounded,
          iconColor: PhishGuardTheme.accentBlue,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (indicators.senderEmail.isEmpty &&
                  indicators.urlsDefanged.isEmpty &&
                  indicators.phoneNumbers.isEmpty &&
                  indicators.upiHandles.isEmpty)
                const Text(
                  'No external URLs, emails, phone numbers, or payment handles were found.',
                  style: TextStyle(color: PhishGuardTheme.mutedText, fontSize: 13),
                ),
              if (indicators.senderEmail.isNotEmpty)
                _IndicatorRow(label: 'Sender Email', values: [indicators.senderEmail]),
              if (indicators.urlsDefanged.isNotEmpty)
                _IndicatorRow(
                  label: 'Links (Disabled)',
                  values: indicators.urlsDefanged,
                  monospace: true,
                ),
              if (indicators.domains.isNotEmpty)
                _IndicatorRow(
                  label: 'Domains',
                  values: indicators.domains.map((d) => d.replaceAll('.', '[.]')).toList(),
                  monospace: true,
                ),
              if (indicators.phoneNumbers.isNotEmpty)
                _IndicatorRow(label: 'Phone Numbers', values: indicators.phoneNumbers),
              if (indicators.upiHandles.isNotEmpty)
                _IndicatorRow(
                  label: 'Payment / UPI Handles',
                  values: indicators.upiHandles,
                  monospace: true,
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (threatIntelReports.isNotEmpty)
          _SectionCard(
            title: 'Threat Intelligence Checks (via n8n)',
            icon: Icons.radar_rounded,
            iconColor: PhishGuardTheme.slate,
            child: Column(
              children: threatIntelReports.map((ti) {
                final Color fg;
                final Color bg;
                if (ti.status == 'malicious') {
                  fg = PhishGuardTheme.scam;
                  bg = PhishGuardTheme.scamBg;
                } else if (ti.status == 'suspicious') {
                  fg = PhishGuardTheme.review;
                  bg = PhishGuardTheme.reviewBg;
                } else if (ti.status == 'clean') {
                  fg = PhishGuardTheme.safe;
                  bg = PhishGuardTheme.safeBg;
                } else {
                  fg = PhishGuardTheme.mutedText;
                  bg = const Color(0xFFF1F5F9);
                }

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: PhishGuardTheme.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  _prettyService(ti.service),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: PhishGuardTheme.navy,
                                    fontSize: 13,
                                  ),
                                ),
                                SmallTag(
                                  text: ti.status.toUpperCase(),
                                  color: fg,
                                  background: bg,
                                ),
                                if (ti.degraded)
                                  const SmallTag(
                                    text: 'FALLBACK',
                                    color: PhishGuardTheme.review,
                                    background: PhishGuardTheme.reviewBg,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              ti.summary,
                              style: const TextStyle(
                                color: PhishGuardTheme.slate,
                                fontSize: 12.5,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  String _prettyService(String raw) {
    switch (raw) {
      case 'urlhaus':
        return 'URLhaus (abuse.ch)';
      case 'virustotal':
        return 'VirusTotal v3';
      case 'rdap_domain_age':
        return 'RDAP Domain Age';
      case 'synthetic_demo_ti':
        return 'Synthetic Demo TI Feed';
      case 'threat_intel_skipped':
        return 'URL Enrichment';
      default:
        return raw;
    }
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: PhishGuardTheme.panelDecoration(radius: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: PhishGuardTheme.navy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _IndicatorRow extends StatelessWidget {
  final String label;
  final List<String> values;
  final bool monospace;

  const _IndicatorRow({
    required this.label,
    required this.values,
    this.monospace = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: PhishGuardTheme.mutedText,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: values
                .map(
                  (v) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      v,
                      style: TextStyle(
                        fontSize: 12,
                        color: PhishGuardTheme.navy,
                        fontFamily: monospace ? 'monospace' : null,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}
