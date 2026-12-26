import 'dart:io';

import '../lib/data/repositories/stock_repository.dart';
import '../lib/data/services/offline_market_data_service.dart';
import '../lib/domain/backtest/backtest_engine.dart';
import '../lib/domain/indicators/momentum_indicators.dart';
import '../lib/domain/indicators/technical_analysis_engine.dart';
import '../lib/domain/indicators/trend_indicators.dart';
import '../lib/domain/indicators/volatility_volume_indicators.dart';
import '../lib/domain/models/analysis_models.dart';
import '../lib/domain/models/backtest_models.dart';
import '../lib/domain/models/market_models.dart';
import '../lib/domain/signals/signal_scoring_engine.dart';

int _passed = 0;
int _failed = 0;

void _expect(bool condition, String message) {
  if (condition) {
    _passed++;
  } else {
    _failed++;
    stderr.writeln('FAIL: $message');
  }
}

void _expectNear(double actual, double expected, double tol, String message) {
  final ok = (actual - expected).abs() <= tol;
  _expect(ok, '$message (expected $expected ± $tol, got $actual)');
}

List<Candle> _makeTrendSeries({
  required int count,
  required double startPrice,
  required double dailyMultiplier,
  double volume = 1000000,
}) {
  final list = <Candle>[];
  double p = startPrice;
  for (int i = 0; i < count; i++) {
    final open = p;
    final close = p * dailyMultiplier;
    final high = (open > close ? open : close) * 1.01;
    final low = (open < close ? open : close) * 0.99;
    list.add(Candle(
      timestamp: DateTime(2025, 1, 1).add(Duration(days: i)),
      open: open,
      high: high,
      low: low,
      close: close,
      volume: volume,
    ));
    p = close;
  }
  return list;
}

Future<void> main() async {
  stdout.writeln('=== Stock Signal App Engine Verification Suite ===');

  // 1. Symbol normalization
  _expect(StockInfo.normalizeSymbol('700') == '0700.HK', 'Normalize 700 -> 0700.HK');
  _expect(StockInfo.normalizeSymbol('5') == '0005.HK', 'Normalize 5 -> 0005.HK');
  _expect(StockInfo.normalizeSymbol('9988.hk') == '9988.HK', 'Normalize 9988.hk -> 9988.HK');
  _expect(StockInfo.normalizeSymbol(' nvda ') == 'NVDA', 'Normalize nvda -> NVDA');
  _expect(StockInfo.inferMarket('0700.HK') == StockMarket.hk, 'Infer HK market');
  _expect(StockInfo.inferMarket('AAPL') == StockMarket.us, 'Infer US market');

  // 2. Core Indicator Math Verification
  final linearCloses = [10.0, 20.0, 30.0, 40.0, 50.0];
  final sma3 = TrendIndicators.sma(linearCloses, 3);
  _expect(sma3[0] == null && sma3[1] == null, 'SMA warmup nulls');
  _expectNear(sma3[2]!, 20.0, 1e-9, 'SMA(3)[2] == 20');
  _expectNear(sma3[4]!, 40.0, 1e-9, 'SMA(3)[4] == 40');

  final ema3 = TrendIndicators.ema(linearCloses, 3);
  _expectNear(ema3[2]!, 20.0, 1e-9, 'EMA(3) seed == SMA(3)');
  _expectNear(ema3[3]!, 30.0, 1e-9, 'EMA(3)[3] == 30');
  _expectNear(ema3[4]!, 40.0, 1e-9, 'EMA(3)[4] == 40');

  final wma3 = TrendIndicators.wma(linearCloses, 3);
  // (10*1 + 20*2 + 30*3) / 6 = 140 / 6 = 23.3333
  _expectNear(wma3[2]!, 140.0 / 6.0, 1e-6, 'WMA(3)[2]');

  // Flat prices edge case -> no NaN or Infinity
  final flatCandles = _makeTrendSeries(
    count: 80,
    startPrice: 100.0,
    dailyMultiplier: 1.0,
    volume: 0.0,
  );
  const taEngine = TechnicalAnalysisEngine();
  const scoringEngine = SignalScoringEngine();
  final flatSnap = taEngine.compute(flatCandles);
  final flatAnalysis = scoringEngine.evaluateAt(
    flatSnap,
    StrategyConfig.fromPreset(StrategyPreset.balanced),
  );
  _expect(flatAnalysis.compositeScore.isFinite, 'Flat series score is finite');
  _expect(flatAnalysis.confidence.isFinite, 'Flat series confidence is finite');
  _expect(flatAnalysis.tradePlan.stopLoss.isFinite, 'Flat series stopLoss is finite');
  for (final sig in flatAnalysis.signals) {
    _expect(sig.score.isFinite && sig.score >= -1.0 && sig.score <= 1.0,
        'Flat indicator ${sig.id.name} score finite & bounded');
  }

  // Short series edge case (5 candles)
  final shortCandles = _makeTrendSeries(
    count: 5,
    startPrice: 50.0,
    dailyMultiplier: 1.01,
  );
  final shortSnap = taEngine.compute(shortCandles);
  final shortAnalysis = scoringEngine.evaluateAt(
    shortSnap,
    StrategyConfig.fromPreset(StrategyPreset.balanced),
  );
  _expect(shortAnalysis.compositeScore.isFinite, 'Short series score is finite');

  // 3. Strong Uptrend vs. Strong Downtrend Signal Verification
  final upCandles = _makeTrendSeries(
    count: 240,
    startPrice: 100.0,
    dailyMultiplier: 1.004,
  );
  final upSnap = taEngine.compute(upCandles);
  final upRsi = upSnap.rsi14.last!;
  _expect(upRsi > 70.0, 'Pure uptrend RSI > 70 (got $upRsi)');

  final upAnalysis = scoringEngine.evaluateAt(
    upSnap,
    StrategyConfig.fromPreset(StrategyPreset.longTermTrend),
  );
  _expect(
    upAnalysis.compositeScore > 20.0 && upAnalysis.action.isBullish,
    'Strong uptrend yields bullish long-term signal (score=${upAnalysis.compositeScore.toStringAsFixed(1)}, action=${upAnalysis.action.label})',
  );
  _expect(
    upAnalysis.tradePlan.stopLoss < upAnalysis.closePrice &&
        upAnalysis.tradePlan.takeProfit1 > upAnalysis.closePrice &&
        upAnalysis.tradePlan.takeProfit2 > upAnalysis.tradePlan.takeProfit1,
    'ATR trade plan ordering: SL < Close < TP1 < TP2',
  );

  final downCandles = _makeTrendSeries(
    count: 240,
    startPrice: 300.0,
    dailyMultiplier: 0.996,
  );
  final downSnap = taEngine.compute(downCandles);
  final downAnalysis = scoringEngine.evaluateAt(
    downSnap,
    StrategyConfig.fromPreset(StrategyPreset.longTermTrend),
  );
  _expect(
    downAnalysis.compositeScore < -20.0 && downAnalysis.action.isBearish,
    'Strong downtrend yields bearish signal (score=${downAnalysis.compositeScore.toStringAsFixed(1)}, action=${downAnalysis.action.label})',
  );

  // 4. All 24 indicator IDs present when all enabled on 260+ bars
  final fullAnalysis = scoringEngine.evaluateAt(
    upSnap,
    StrategyConfig.fromPreset(StrategyPreset.balanced),
  );
  _expect(
    fullAnalysis.signals.length == IndicatorId.values.length,
    'All ${IndicatorId.values.length} indicator signals computed (got ${fullAnalysis.signals.length})',
  );

  // 5. Strategy config serialization round-trip & custom indicator toggling
  final customCfg = StrategyConfig.fromPreset(StrategyPreset.shortTermSwing).copyWith(
    preset: StrategyPreset.custom,
    buyThreshold: 28.0,
    enabledIndicators: {IndicatorId.macd, IndicatorId.rsi, IndicatorId.kdj},
  );
  final restoredCfg = StrategyConfig.fromJson(customCfg.toJson());
  _expect(restoredCfg.enabledIndicators.length == 3, 'StrategyConfig JSON round-trip enabledIndicators');
  _expectNear(restoredCfg.buyThreshold, 28.0, 1e-9, 'StrategyConfig JSON round-trip buyThreshold');

  final customAnalysis = scoringEngine.evaluateAt(upSnap, restoredCfg);
  _expect(customAnalysis.signals.length == 3, 'Only 3 enabled indicators evaluated');

  // 6. Candlestick pattern detection (Bullish Engulfing)
  final engulfingCandles = [
    Candle(timestamp: DateTime(2026, 1, 1), open: 105, high: 106, low: 101, close: 102, volume: 1000),
    Candle(timestamp: DateTime(2026, 1, 2), open: 102, high: 103, low: 98, close: 99, volume: 1200),
    Candle(timestamp: DateTime(2026, 1, 3), open: 98, high: 105, low: 97.5, close: 104, volume: 2200),
  ];
  final detected = CandlestickPatternDetector.detectAt(engulfingCandles, 2);
  _expect(
    detected.any((p) => p.name.contains('陽吞噬')),
    'Detects Bullish Engulfing pattern',
  );

  // 7. Repository offline fallback + Backtest across all 14 built-in HK & US stocks
  final repo = StockRepository(preferOffline: true);
  const btEngine = BacktestEngine();
  final catalog = OfflineMarketDataService.catalog;
  _expect(catalog.length == 14, 'Built-in catalog has 14 HK/US stocks');

  for (final stock in catalog) {
    final series = await repo.getStockSeries(stock, range: ChartRange.twoYears);
    _expect(series.candles.length == 380, '${stock.symbol} has 380 daily candles');
    final weekly = series.toWeekly();
    _expect(weekly.candles.length >= 60 && weekly.candles.length < 100,
        '${stock.symbol} weekly aggregation valid (${weekly.candles.length} weeks)');

    final snap = taEngine.compute(series.candles);
    final analysis = scoringEngine.evaluateAt(
      snap,
      StrategyConfig.fromPreset(StrategyPreset.balanced),
    );
    _expect(analysis.signals.length == 24, '${stock.symbol} produces all 24 signals');

    final bt = btEngine.run(
      snapshot: snap,
      strategy: StrategyConfig.fromPreset(StrategyPreset.balanced),
      config: const BacktestConfig(),
    );
    _expect(bt.equityCurve.isNotEmpty, '${stock.symbol} backtest equity curve non-empty');
    _expect(bt.maxDrawdownPct >= 0 && bt.maxDrawdownPct <= 100,
        '${stock.symbol} max drawdown bounded (${bt.maxDrawdownPct.toStringAsFixed(2)}%)');
    _expect(bt.winRatePct >= 0 && bt.winRatePct <= 100,
        '${stock.symbol} win rate bounded');
    _expect(bt.finalEquity > 0 && bt.finalEquity.isFinite,
        '${stock.symbol} final equity positive & finite');

    stdout.writeln(
      '  [${stock.symbol.padRight(7)}] ${stock.displayName.padRight(8)} '
      'Close=${series.latestClose.toStringAsFixed(2).padLeft(7)} | '
      'Signal=${analysis.action.label} (${analysis.compositeScore >= 0 ? "+" : ""}${analysis.compositeScore.toStringAsFixed(1)}) | '
      'BT Return=${bt.totalReturnPct >= 0 ? "+" : ""}${bt.totalReturnPct.toStringAsFixed(1)}% '
      '(Trades=${bt.totalTrades}, MDD=-${bt.maxDrawdownPct.toStringAsFixed(1)}%)',
    );
  }

  // 8. Momentum indicator sanity bounds
  final sampleSeries = await repo.getStockSeries(OfflineMarketDataService.findInfo('0700.HK'));
  final wr = MomentumIndicators.williamsR(sampleSeries.candles);
  final lastWr = wr.last!;
  _expect(lastWr >= -100.0 && lastWr <= 0.0, 'Williams %R bounded in [-100, 0]');
  final mfi = MomentumIndicators.mfi(sampleSeries.candles);
  final lastMfi = mfi.last!;
  _expect(lastMfi >= 0.0 && lastMfi <= 100.0, 'MFI bounded in [0, 100]');
  final cmf = VolatilityVolumeIndicators.cmf(sampleSeries.candles);
  final lastCmf = cmf.last!;
  _expect(lastCmf >= -1.0 && lastCmf <= 1.0, 'CMF bounded in [-1, 1]');

  stdout.writeln('\nSummary: $_passed passed, $_failed failed.');
  if (_failed > 0) {
    exitCode = 1;
  }
}
