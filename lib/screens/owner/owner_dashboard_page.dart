import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../models/insights/insight.dart';
import '../../models/owner/owner_analytics_snapshot.dart';
import '../../runtime/runtime.dart';
import '../../services/configuration/configuration_service.dart';
import '../../services/insights/ai_analytics_service.dart';
import '../../services/insights/ai_insights_client.dart';
import '../../services/owner/owner_analytics_client.dart';
import '../../services/owner/owner_analytics_service.dart';
import '../../widgets/counter/dashboard/dashboard_header.dart';
import '../../widgets/counter/dashboard/dashboard_panel.dart';

/// How the owner dashboard loads ledger analytics.
enum OwnerDashboardDataMode {
  /// Same device / shared SQLite as the billing master.
  local,

  /// LAN GET `/api/owner/analytics` (+ optional insights) from the billing master.
  remote,
}

/// Read-only owner dashboard composed via [DashboardRuntime].
///
/// Does not subscribe to OrderService and never opens billing/kitchen flows.
class OwnerDashboardPage extends StatefulWidget {
  const OwnerDashboardPage({
    super.key,
    this.mode = OwnerDashboardDataMode.local,
    this.analyticsService,
    this.analyticsClient,
    this.insightsService,
    this.insightsClient,
    this.refreshInterval = const Duration(seconds: 45),
  });

  final OwnerDashboardDataMode mode;
  final OwnerAnalyticsService? analyticsService;
  final OwnerAnalyticsClient? analyticsClient;
  final AiAnalyticsService? insightsService;
  final AiInsightsClient? insightsClient;
  final Duration refreshInterval;

  @override
  State<OwnerDashboardPage> createState() => _OwnerDashboardPageState();
}

class _OwnerDashboardPageState extends State<OwnerDashboardPage> {
  late final OwnerAnalyticsService _local =
      widget.analyticsService ?? OwnerAnalyticsService();
  late final AiAnalyticsService _localInsights =
      widget.insightsService ?? AiAnalyticsService();
  OwnerAnalyticsClient? _remote;
  AiInsightsClient? _remoteInsights;
  Timer? _refreshTimer;
  OwnerAnalyticsSnapshot _analytics = OwnerAnalyticsSnapshot.empty();
  AiInsightsSnapshot _insights = AiInsightsSnapshot.empty();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    RuntimeBootstrap.ensureInitialized();
    if (widget.mode == OwnerDashboardDataMode.remote) {
      _remote = widget.analyticsClient ?? OwnerAnalyticsClient();
      _remoteInsights = widget.insightsClient ?? AiInsightsClient();
    }
    unawaited(_reload());
    _refreshTimer = Timer.periodic(widget.refreshInterval, (_) {
      unawaited(_reload(silent: true));
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    if (widget.analyticsClient == null) {
      _remote?.close();
    }
    if (widget.insightsClient == null) {
      _remoteInsights?.close();
    }
    super.dispose();
  }

  Future<void> _reload({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      late OwnerAnalyticsSnapshot next;
      var nextInsights = AiInsightsSnapshot.empty();
      final insightsOn = ConfigurationService.instance.features.isEnabled(
        'aiInsights',
      );

      if (widget.mode == OwnerDashboardDataMode.remote) {
        final fetched = await _remote!.fetchAnalytics();
        if (fetched == null) {
          throw StateError('Owner analytics unavailable from master');
        }
        next = fetched;
        if (insightsOn) {
          nextInsights =
              await _remoteInsights!.fetchInsights() ??
              AiInsightsSnapshot.empty();
        }
      } else {
        next = await _local.load();
        if (insightsOn) {
          nextInsights = await _localInsights.load();
        }
      }
      if (!mounted) return;
      setState(() {
        _analytics = next;
        _insights = nextInsights;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  DashboardConfiguration _ownerLayout({
    required DashboardConfiguration surface,
    required bool insightsOn,
  }) {
    if (insightsOn) return surface;
    return surface.copyWith(
      layout: [
        for (final c in surface.layout)
          if (c.componentId == 'dashboard.insights')
            c.copyWith(visible: false)
          else
            c,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = ConfigurationService.instance;

    return ListenableBuilder(
      listenable: config,
      builder: (context, _) {
        final enabled =
            config.features.isEnabled('ownerDashboard') ||
            config.features.isEnabled('salesModule') ||
            config.features.isEnabled('reportsModule');

        if (!enabled) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Owner dashboard is disabled. Enable Owner Dashboard, '
                'Sales, or Reports in Studio features.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final insightsOn = config.features.isEnabled('aiInsights');
        final media = MediaQuery.sizeOf(context);
        final extra = <String, dynamic>{'ownerAnalytics': _analytics};
        if (insightsOn) {
          extra['aiInsights'] = _insights;
        }

        final renderContext = RenderContext(
          snapshot: config.snapshot,
          theme: Theme.of(context),
          screenSize: media,
          platform: defaultTargetPlatform,
          locale: Localizations.maybeLocaleOf(context),
          extra: extra,
        );

        final ownerConfig = _ownerLayout(
          surface: config.dashboard.ownerSurface,
          insightsOn: insightsOn,
        );
        final body = RuntimeBootstrap.engine.dashboard.buildBody(
          renderContext,
          ownerConfig,
        );

        return RefreshIndicator(
          onRefresh: () => _reload(),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                sliver: SliverToBoxAdapter(
                  child: DashboardHeader(
                    now: _analytics.asOf,
                    systemOnline: _error == null,
                    titleOverride: 'Owner Overview',
                    subtitleOverride:
                        widget.mode == OwnerDashboardDataMode.remote
                        ? 'Remote · ledger analytics'
                        : 'Local · ledger analytics',
                    statusOnlineLabel: 'Ledger online',
                    statusOfflineLabel: 'Ledger offline',
                  ),
                ),
              ),
              if (_loading)
                const SliverPadding(
                  padding: EdgeInsets.all(24),
                  sliver: SliverToBoxAdapter(
                    child: Center(child: CircularProgressIndicator()),
                  ),
                )
              else if (_error != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  sliver: SliverToBoxAdapter(
                    child: DashboardPanel(
                      title: 'Unable to load analytics',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_error!),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () => _reload(),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  sliver: SliverToBoxAdapter(child: body),
                ),
            ],
          ),
        );
      },
    );
  }
}
