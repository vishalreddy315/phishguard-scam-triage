import 'package:flutter/material.dart';

import '../models/triage_models.dart';
import '../services/api_service.dart';
import '../theme/phishguard_theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/verdict_badge.dart';

class CommunityFeedScreen extends StatefulWidget {
  final PhishGuardApiService api;

  const CommunityFeedScreen({super.key, required this.api});

  @override
  State<CommunityFeedScreen> createState() => _CommunityFeedScreenState();
}

class _CommunityFeedScreenState extends State<CommunityFeedScreen> {
  String _selectedCategory = 'All';
  bool _loading = true;
  String? _error;
  List<CommunityScam> _items = [];
  List<Map<String, dynamic>> _topCategories = [];
  TrendingDigest? _digest;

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
      final data = await widget.api.fetchCommunityFeed(category: _selectedCategory);
      if (!mounted) return;
      setState(() {
        _items = data.items;
        _topCategories = data.topCategories;
        _digest = data.latestDigest;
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
    final categories = <String>[
      'All',
      ..._topCategories.map((e) => (e['category'] as String?) ?? '').where((s) => s.isNotEmpty),
    ];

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
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Community Feed: Trending Scams',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: PhishGuardTheme.navy,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Every alert below is anonymized, defanged, and explicitly approved by a human reviewer via n8n Workflow 02.',
                        style: TextStyle(fontSize: 12.5, color: PhishGuardTheme.mutedText),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_digest != null) ...[
                _buildDigestBanner(_digest!),
                const SizedBox(height: 14),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: categories
                    .map(
                      (cat) => ChoiceChip(
                        label: Text(cat),
                        selected: _selectedCategory == cat,
                        onSelected: (_) {
                          setState(() => _selectedCategory = cat);
                          _load();
                        },
                      ),
                    )
                    .toList(),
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
                            icon: Icons.public_rounded,
                            title: 'No approved alerts in this category yet',
                            subtitle:
                                'Approve a scam report in the Human Review Queue to publish it here via n8n Workflow 02.',
                            actionLabel: 'Reload Feed',
                            onAction: _load,
                          )
                        : ListView.separated(
                            itemCount: _items.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (ctx, i) => _buildScamCard(_items[i]),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDigestBanner(TrendingDigest digest) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(36),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'n8n Workflow 04 Advisory',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(24),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${digest.totalReports} reports • ${digest.windowLabel}',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            digest.headline,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            digest.advisory,
            style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.4),
          ),
          if (digest.topTip.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.tips_and_updates_rounded, size: 16, color: Color(0xFFFDE68A)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Safety tip: ${digest.topTip}',
                    style: const TextStyle(
                      color: Color(0xFFFEF3C7),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildScamCard(CommunityScam item) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: PhishGuardTheme.panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SmallTag(
                text: '${item.reportCount} report${item.reportCount == 1 ? '' : 's'}',
                color: PhishGuardTheme.scam,
                background: PhishGuardTheme.scamBg,
                icon: Icons.trending_up_rounded,
              ),
              SmallTag(text: item.category),
              SmallTag(text: item.channel.toUpperCase()),
              SmallTag(text: 'Risk ${item.riskScore}/100'),
              SmallTag(
                text: 'Verified by ${item.verifiedBy}',
                color: PhishGuardTheme.safe,
                background: PhishGuardTheme.safeBg,
                icon: Icons.verified_rounded,
              ),
              if (item.synthetic)
                const SmallTag(
                  text: 'Synthetic',
                  color: PhishGuardTheme.accentBlue,
                  background: PhishGuardTheme.accentBlueBg,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: PhishGuardTheme.navy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.summaryPlainEnglish,
            style: const TextStyle(
              fontSize: 13.5,
              color: PhishGuardTheme.slate,
              height: 1.4,
            ),
          ),
          if (item.redFlags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: item.redFlags
                  .take(3)
                  .map(
                    (flag) => SmallTag(
                      text: flag,
                      color: PhishGuardTheme.slate,
                      background: const Color(0xFFF8FAFC),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (item.defangedDomains.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: item.defangedDomains
                  .map(
                    (d) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: PhishGuardTheme.scamBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: PhishGuardTheme.scamBorder),
                      ),
                      child: SelectableText(
                        d,
                        style: const TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          color: PhishGuardTheme.scam,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
