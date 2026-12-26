import 'package:flutter/foundation.dart';

import '../../../domain/backtest/backtest_engine.dart';
import '../../../domain/indicators/technical_analysis_engine.dart';
import '../../../domain/models/backtest_models.dart';
import '../../../domain/models/market_models.dart';
import '../../core/app_controller.dart';

class BacktestViewModel extends ChangeNotifier {
  BacktestViewModel({
    required this.appController,
    this.taEngine = const TechnicalAnalysisEngine(),
    this.backtestEngine = const BacktestEngine(),
  }) {
    appController.addListener(_onAppChanged);
  }

  final AppController appController;
  final TechnicalAnalysisEngine taEngine;
  final BacktestEngine backtestEngine;

  BacktestConfig _config = const BacktestConfig();
  BacktestResult? _result;
  StockSeries? _series;
  bool _isLoading = false;
  String? _error;

  BacktestConfig get config => _config;
  BacktestResult? get result => _result;
  StockSeries? get series => _series;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void updateConfig(BacktestConfig newConfig) {
    _config = newConfig;
    runBacktest(forceReloadData: false);
  }

  void _onAppChanged() {
    runBacktest(forceReloadData: false);
  }

  Future<void> runBacktest({bool forceReloadData = false}) async {
    final stock = appController.selectedStock;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final fetched = await appController.stockRepository.getStockSeries(
        stock,
        range: ChartRange.twoYears,
        interval: ChartInterval.daily,
        forceRefresh: forceReloadData,
      );
      _series = fetched;
      final snap = taEngine.compute(fetched.candles);
      _result = backtestEngine.run(
        snapshot: snap,
        strategy: appController.strategy,
        config: _config,
      );
    } catch (e) {
      _error = '回測執行失敗：$e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    appController.removeListener(_onAppChanged);
    super.dispose();
  }
}
