import 'package:flutter/foundation.dart';

import '../../../domain/indicators/technical_analysis_engine.dart';
import '../../../domain/models/analysis_models.dart';
import '../../../domain/models/market_models.dart';
import '../../../domain/signals/signal_scoring_engine.dart';
import '../../core/app_controller.dart';

class WatchlistRowData {
  const WatchlistRowData({
    required this.series,
    required this.analysis,
  });

  final StockSeries series;
  final CompositeAnalysis analysis;
}

class WatchlistViewModel extends ChangeNotifier {
  WatchlistViewModel({
    required this.appController,
    this.taEngine = const TechnicalAnalysisEngine(),
    this.scoringEngine = const SignalScoringEngine(),
  }) {
    appController.addListener(_onAppStateChanged);
  }

  final AppController appController;
  final TechnicalAnalysisEngine taEngine;
  final SignalScoringEngine scoringEngine;

  List<WatchlistRowData> _rows = const [];
  bool _isLoading = false;
  StockMarket? _marketFilter;
  String? _error;
  int _lastRefreshVersion = -1;

  List<WatchlistRowData> get rows {
    if (_marketFilter == null) return _rows;
    return _rows.where((r) => r.series.info.market == _marketFilter).toList();
  }

  bool get isLoading => _isLoading;
  StockMarket? get marketFilter => _marketFilter;
  String? get error => _error;

  void setMarketFilter(StockMarket? market) {
    _marketFilter = market;
    notifyListeners();
  }

  void _onAppStateChanged() {
    final force = appController.refreshVersion != _lastRefreshVersion;
    _lastRefreshVersion = appController.refreshVersion;
    loadWatchlist(forceRefresh: force);
  }

  Future<void> loadWatchlist({bool forceRefresh = false}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final list = appController.watchlist;
      final strategy = appController.strategy;
      final loaded = <WatchlistRowData>[];

      for (final info in list) {
        final series = await appController.stockRepository.getStockSeries(
          info,
          range: ChartRange.oneYear,
          interval: ChartInterval.daily,
          forceRefresh: forceRefresh,
        );
        final snap = taEngine.compute(series.candles);
        final analysis = scoringEngine.evaluateAt(snap, strategy);
        loaded.add(WatchlistRowData(series: series, analysis: analysis));
      }
      _rows = loaded;
    } catch (e) {
      _error = '載入自選股失敗：$e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<StockInfo>> search(String query) {
    return appController.stockRepository.searchStocks(query);
  }

  @override
  void dispose() {
    appController.removeListener(_onAppStateChanged);
    super.dispose();
  }
}
