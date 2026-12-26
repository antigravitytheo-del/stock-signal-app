import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stock_signal_app/data/repositories/settings_repository.dart';
import 'package:stock_signal_app/data/repositories/stock_repository.dart';
import 'package:stock_signal_app/data/services/local_storage_service.dart';
import 'package:stock_signal_app/data/services/offline_market_data_service.dart';
import 'package:stock_signal_app/domain/backtest/backtest_engine.dart';
import 'package:stock_signal_app/domain/indicators/technical_analysis_engine.dart';
import 'package:stock_signal_app/domain/models/analysis_models.dart';
import 'package:stock_signal_app/domain/models/backtest_models.dart';
import 'package:stock_signal_app/domain/models/market_models.dart';
import 'package:stock_signal_app/domain/signals/signal_scoring_engine.dart';
import 'package:stock_signal_app/main.dart';
import 'package:stock_signal_app/ui/core/app_controller.dart';

class _InMemoryStorageService extends LocalStorageService {
  Map<String, dynamic>? _data;

  @override
  Future<Map<String, dynamic>?> readJson() async => _data;

  @override
  Future<void> writeJson(Map<String, dynamic> data) async {
    _data = Map<String, dynamic>.from(data);
  }
}

void main() {
  group('Technical Analysis & Backtest Engine', () {
    test('normalizes HK and US stock symbols', () {
      expect(StockInfo.normalizeSymbol('700'), '0700.HK');
      expect(StockInfo.normalizeSymbol('5'), '0005.HK');
      expect(StockInfo.normalizeSymbol('nvda'), 'NVDA');
    });

    test('computes all 24 technical indicator signals and valid backtest', () async {
      final repo = StockRepository(preferOffline: true);
      final series = await repo.getStockSeries(
        OfflineMarketDataService.findInfo('0700.HK'),
      );
      const ta = TechnicalAnalysisEngine();
      const scorer = SignalScoringEngine();
      const bt = BacktestEngine();

      final snap = ta.compute(series.candles);
      final strategy = StrategyConfig.fromPreset(StrategyPreset.balanced);
      final analysis = scorer.evaluateAt(snap, strategy);
      expect(analysis.signals.length, IndicatorId.values.length);
      expect(analysis.compositeScore, inInclusiveRange(-100.0, 100.0));
      expect(analysis.tradePlan.stopLoss, lessThan(analysis.closePrice));

      final result = bt.run(
        snapshot: snap,
        strategy: strategy,
        config: const BacktestConfig(),
      );
      expect(result.equityCurve, isNotEmpty);
      expect(result.maxDrawdownPct, inInclusiveRange(0.0, 100.0));
    });
  });

  group('StockSignalApp Widget Smoke Test', () {
    testWidgets('renders Watchlist and switches to Analysis tab', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = AppController(
        stockRepository: StockRepository(preferOffline: true),
        settingsRepository: SettingsRepository(
          storage: _InMemoryStorageService(),
        ),
      );
      await controller.initialize();

      await tester.pumpWidget(StockSignalApp(controller: controller));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('智析股訊・自選監控'), findsOneWidget);
      expect(find.text('0700.HK'), findsWidgets);

      await tester.tap(find.text('技術分析'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.textContaining('綜合評分'), findsOneWidget);
    });
  });
}
