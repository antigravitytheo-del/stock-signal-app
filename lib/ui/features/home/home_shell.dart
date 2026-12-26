import 'package:flutter/material.dart';

import '../../core/app_controller.dart';
import '../../core/app_theme.dart';
import '../analysis/analysis_view.dart';
import '../backtest/backtest_view.dart';
import '../strategy/strategy_view.dart';
import '../watchlist/watchlist_view.dart';

/// Adaptive root shell using NavigationBar on phones (<= 680dp) and
/// NavigationRail on tablets / landscape displays.
/// Automatically refreshes live quotes whenever the app returns to foreground.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.appController});

  final AppController appController;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  static const double _largeScreenBreakpoint = 680.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.appController.triggerGlobalRefresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final appController = widget.appController;
    return ListenableBuilder(
      listenable: appController,
      builder: (context, _) {
        final pages = [
          WatchlistView(appController: appController),
          AnalysisView(appController: appController),
          BacktestView(appController: appController),
          StrategyView(appController: appController),
        ];

        final activeIndex = appController.activeTabIndex;

        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth > _largeScreenBreakpoint) {
              return Scaffold(
                body: Row(
                  children: [
                    NavigationRail(
                      backgroundColor: AppColors.surface,
                      selectedIndex: activeIndex,
                      onDestinationSelected: appController.setTab,
                      labelType: NavigationRailLabelType.all,
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.list_alt_outlined),
                          selectedIcon: Icon(Icons.list_alt),
                          label: Text('自選股'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.candlestick_chart_outlined),
                          selectedIcon: Icon(Icons.candlestick_chart),
                          label: Text('技術分析'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.analytics_outlined),
                          selectedIcon: Icon(Icons.analytics),
                          label: Text('歷史回測'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.tune_outlined),
                          selectedIcon: Icon(Icons.tune),
                          label: Text('策略設定'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: IndexedStack(index: activeIndex, children: pages),
                    ),
                  ],
                ),
              );
            }

            return Scaffold(
              body: IndexedStack(index: activeIndex, children: pages),
              bottomNavigationBar: NavigationBar(
                selectedIndex: activeIndex,
                onDestinationSelected: appController.setTab,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.list_alt_outlined),
                    selectedIcon: Icon(Icons.list_alt),
                    label: '自選股',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.candlestick_chart_outlined),
                    selectedIcon: Icon(Icons.candlestick_chart),
                    label: '技術分析',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.analytics_outlined),
                    selectedIcon: Icon(Icons.analytics),
                    label: '歷史回測',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.tune_outlined),
                    selectedIcon: Icon(Icons.tune),
                    label: '策略設定',
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
