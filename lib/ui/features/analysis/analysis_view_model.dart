import 'package:flutter/foundation.dart';

import '../../../domain/indicators/technical_analysis_engine.dart';
import '../../../domain/models/analysis_models.dart';
import '../../../domain/models/market_models.dart';
import '../../../domain/signals/signal_scoring_engine.dart';
import '../../core/app_controller.dart';

class AnalysisViewModel extends ChangeNotifier {
  AnalysisViewModel({
    required this.appController,
    this.taEngine = const TechnicalAnalysisEngine(),
    this.scoringEngine = const SignalScoringEngine(),
  }) {
    appController.addListener(_onAppChanged);
  }

  final AppController appController;
  final TechnicalAnalysisEngine taEngine;
  final SignalScoringEngine scoringEngine;

  StockSeries? _series;
  TechnicalIndicatorSnapshot? _snapshot;
  CompositeAnalysis? _analysis;
  List<HistoricalSignalMarker> _markers = const [];

  ChartRange _range = ChartRange.oneYear;
  ChartInterval _interval = ChartInterval.daily;
  IndicatorCategory? _selectedCategory;
  bool _isLoading = false;
  String? _error;
  String? _lastSymbolLoaded;
  StrategyConfig? _lastStrategyUsed;
  int _lastRefreshVersion = -1;

  StockSeries? get series => _series;
  TechnicalIndicatorSnapshot? get snapshot => _snapshot;
  CompositeAnalysis? get analysis => _analysis;
  List<HistoricalSignalMarker> get markers => _markers;
  ChartRange get range => _range;
  ChartInterval get interval => _interval;
  IndicatorCategory? get selectedCategory => _selectedCategory;
  bool get isLoading => _isLoading;
  String? get error => _error;

  List<IndicatorSignal> get filteredSignals {
    final all = _analysis?.signals ?? const [];
    if (_selectedCategory == null) return all;
    return all.where((s) => s.category == _selectedCategory).toList();
  }

  void setCategoryFilter(IndicatorCategory? category) {
    _selectedCategory = category;
    notifyListeners();
  }

  Future<void> setRange(ChartRange newRange) async {
    if (_range == newRange) return;
    _range = newRange;
    await loadCurrentStock(forceRefresh: false);
  }

  Future<void> setInterval(ChartInterval newInterval) async {
    if (_interval == newInterval) return;
    _interval = newInterval;
    await loadCurrentStock(forceRefresh: false);
  }

  void _onAppChanged() {
    final currentSym = appController.selectedStock.symbol;
    final refreshRequested = appController.refreshVersion != _lastRefreshVersion;
    _lastRefreshVersion = appController.refreshVersion;
    if (refreshRequested || currentSym != _lastSymbolLoaded) {
      loadCurrentStock(forceRefresh: refreshRequested);
    } else if (_snapshot != null && appController.strategy != _lastStrategyUsed) {
      _recomputeSignals();
    }
  }

  Future<void> loadCurrentStock({bool forceRefresh = false}) async {
    final target = appController.selectedStock;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final fetched = await appController.stockRepository.getStockSeries(
        target,
        range: _range,
        interval: _interval,
        forceRefresh: forceRefresh,
      );
      _series = fetched;
      _lastSymbolLoaded = target.symbol;
      _snapshot = taEngine.compute(fetched.candles);
      _recomputeSignals();
    } catch (e) {
      _error = '無法載入 ${target.symbol} 數據：$e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _recomputeSignals() {
    final snap = _snapshot;
    if (snap == null) return;
    final strategy = appController.strategy;
    _lastStrategyUsed = strategy;
    _analysis = scoringEngine.evaluateAt(snap, strategy);
    _markers = scoringEngine.generateHistoricalMarkers(snap, strategy);
    notifyListeners();
  }

  @override
  void dispose() {
    appController.removeListener(_onAppChanged);
    super.dispose();
  }
}
