import 'package:flutter/material.dart';

import 'models/triage_models.dart';
import 'screens/community_feed_screen.dart';
import 'screens/history_screen.dart';
import 'screens/ops_screen.dart';
import 'screens/review_queue_screen.dart';
import 'screens/triage_screen.dart';
import 'services/api_service.dart';
import 'theme/phishguard_theme.dart';

void main() {
  runApp(PhishGuardApp());
}

class PhishGuardApp extends StatelessWidget {
  final PhishGuardApiService api;

  PhishGuardApp({super.key, PhishGuardApiService? api})
      : api = api ?? PhishGuardApiService();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PhishGuard — Scam Message Triage',
      debugShowCheckedModeBanner: false,
      theme: PhishGuardTheme.buildLightTheme(),
      home: PhishGuardShell(api: api),
    );
  }
}

class PhishGuardShell extends StatefulWidget {
  final PhishGuardApiService api;

  const PhishGuardShell({super.key, required this.api});

  @override
  State<PhishGuardShell> createState() => _PhishGuardShellState();
}

class _PhishGuardShellState extends State<PhishGuardShell> {
  int _selectedIndex = 0;
  HealthStatus? _health;
  int _refreshToken = 0;

  @override
  void initState() {
    super.initState();
    _refreshHealth();
  }

  Future<void> _refreshHealth() async {
    try {
      final health = await widget.api.fetchHealth();
      if (!mounted) return;
      setState(() => _health = health);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _health = const HealthStatus(
          backendOnline: false,
          n8nReachable: false,
          n8nBaseUrl: '',
          totalCases: 0,
          pendingReviews: 0,
          communityReports: 0,
          errorLogs: 0,
        );
      });
    }
  }

  void _notifyStateChanged() {
    setState(() => _refreshToken++);
    _refreshHealth();
  }

  Widget _buildActiveScreen() {
    switch (_selectedIndex) {
      case 0:
        return TriageScreen(
          api: widget.api,
          health: _health,
          onCaseSubmitted: _notifyStateChanged,
          onOpenReviewQueue: () => setState(() => _selectedIndex = 2),
        );
      case 1:
        return HistoryScreen(
          key: ValueKey('history-$_refreshToken'),
          api: widget.api,
        );
      case 2:
        return ReviewQueueScreen(
          key: ValueKey('reviews-$_refreshToken'),
          api: widget.api,
          onReviewUpdated: _notifyStateChanged,
        );
      case 3:
        return CommunityFeedScreen(
          key: ValueKey('community-$_refreshToken'),
          api: widget.api,
        );
      case 4:
      default:
        return OpsScreen(
          key: ValueKey('ops-$_refreshToken'),
          api: widget.api,
        );
    }
  }

  Widget _reviewIcon(IconData icon) {
    final pending = _health?.pendingReviews ?? 0;
    if (pending <= 0) return Icon(icon);
    return Badge(
      label: Text('$pending'),
      child: Icon(icon),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= 860;
        final body = _buildActiveScreen();

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: const Row(
              children: [
                Icon(Icons.shield_rounded, color: PhishGuardTheme.accentBlue, size: 24),
                SizedBox(width: 10),
                Text(
                  'PhishGuard',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                    color: PhishGuardTheme.navy,
                  ),
                ),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Scam Triage • n8n + Dart + Flutter',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: PhishGuardTheme.mutedText,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Check backend & n8n status',
                onPressed: _refreshHealth,
                icon: const Icon(Icons.sync_rounded),
              ),
              const SizedBox(width: 8),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: PhishGuardTheme.border),
            ),
          ),
          body: useRail
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: (i) {
                        setState(() => _selectedIndex = i);
                        _refreshHealth();
                      },
                      labelType: NavigationRailLabelType.all,
                      backgroundColor: PhishGuardTheme.surface,
                      destinations: [
                        const NavigationRailDestination(
                          icon: Icon(Icons.radar_outlined),
                          selectedIcon: Icon(Icons.radar_rounded),
                          label: Text('Triage'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.history_outlined),
                          selectedIcon: Icon(Icons.history_rounded),
                          label: Text('History'),
                        ),
                        NavigationRailDestination(
                          icon: _reviewIcon(Icons.how_to_reg_outlined),
                          selectedIcon: _reviewIcon(Icons.how_to_reg_rounded),
                          label: const Text('Review'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.public_outlined),
                          selectedIcon: Icon(Icons.public_rounded),
                          label: Text('Community'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.monitor_heart_outlined),
                          selectedIcon: Icon(Icons.monitor_heart_rounded),
                          label: Text('n8n Ops'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1, color: PhishGuardTheme.border),
                    Expanded(child: body),
                  ],
                )
              : body,
          bottomNavigationBar: useRail
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (i) {
                    setState(() => _selectedIndex = i);
                    _refreshHealth();
                  },
                  destinations: [
                    const NavigationDestination(
                      icon: Icon(Icons.radar_outlined),
                      selectedIcon: Icon(Icons.radar_rounded),
                      label: 'Triage',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.history_outlined),
                      selectedIcon: Icon(Icons.history_rounded),
                      label: 'History',
                    ),
                    NavigationDestination(
                      icon: _reviewIcon(Icons.how_to_reg_outlined),
                      selectedIcon: _reviewIcon(Icons.how_to_reg_rounded),
                      label: 'Review',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.public_outlined),
                      selectedIcon: Icon(Icons.public_rounded),
                      label: 'Feed',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.monitor_heart_outlined),
                      selectedIcon: Icon(Icons.monitor_heart_rounded),
                      label: 'Ops',
                    ),
                  ],
                ),
        );
      },
    );
  }
}
