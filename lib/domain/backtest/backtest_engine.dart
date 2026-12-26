import 'dart:math' as math;
import '../indicators/technical_analysis_engine.dart';
import '../models/analysis_models.dart';
import '../models/backtest_models.dart';
import '../signals/signal_scoring_engine.dart';

/// Look-ahead-free bar-by-bar historical strategy backtesting engine.
/// Evaluates signals at bar `t` close and executes orders at bar `t+1` open.
class BacktestEngine {
  const BacktestEngine({
    this.scoringEngine = const SignalScoringEngine(),
  });

  final SignalScoringEngine scoringEngine;

  BacktestResult run({
    required TechnicalIndicatorSnapshot snapshot,
    required StrategyConfig strategy,
    required BacktestConfig config,
    int warmupBars = 40,
  }) {
    final candles = snapshot.candles;
    final n = candles.length;
    if (n <= warmupBars + 2) {
      return BacktestResult(
        config: config,
        trades: const [],
        equityCurve: const [],
        totalReturnPct: 0,
        buyHoldReturnPct: 0,
        annualizedReturnPct: 0,
        winRatePct: 0,
        profitFactor: 0,
        maxDrawdownPct: 0,
        sharpeRatio: 0,
        totalTrades: 0,
        winningTrades: 0,
        losingTrades: 0,
        avgHoldingDays: 0,
        finalEquity: config.initialCapital,
      );
    }

    double cash = config.initialCapital;
    double shares = 0.0;
    double entryPrice = 0.0;
    int entryIndex = -1;
    String entryReason = '';
    double? activeStopLoss;
    double? activeTakeProfit;

    bool pendingBuy = false;
    bool pendingSell = false;
    String pendingReason = '';

    final trades = <TradeRecord>[];
    final equityCurve = <EquityPoint>[];
    final buyHoldStartPrice = candles[warmupBars].close;

    for (int i = warmupBars; i < n; i++) {
      final c = candles[i];

      // 1. Execute pending orders from previous bar's close signal at today's open (no look-ahead).
      if (pendingBuy && shares == 0.0 && c.open > 0) {
        final execPrice = c.open;
        final investable = cash / (1.0 + config.commissionRate);
        shares = investable / execPrice;
        cash = 0.0;
        entryPrice = execPrice;
        entryIndex = i;
        entryReason = pendingReason;
        final atr = snapshot.atr14[i - 1] ?? (execPrice * 0.025);
        activeStopLoss = config.useAtrStopLoss
            ? math.max(0.01, execPrice - config.atrStopMultiplier * atr)
            : null;
        activeTakeProfit = config.useAtrTakeProfit
            ? execPrice + config.atrTakeProfitMultiplier * atr
            : null;
      } else if (pendingSell && shares > 0.0 && c.open > 0) {
        final execPrice = c.open;
        final grossProceeds = shares * execPrice;
        final commission = grossProceeds * config.commissionRate;
        final netProceeds = grossProceeds - commission;
        final costBasis = shares * entryPrice * (1.0 + config.commissionRate);
        final pnl = netProceeds - costBasis;
        final retPct = costBasis > 0 ? (pnl / costBasis) * 100.0 : 0.0;

        trades.add(TradeRecord(
          entryIndex: entryIndex,
          exitIndex: i,
          entryDate: candles[entryIndex].timestamp,
          exitDate: c.timestamp,
          entryPrice: entryPrice,
          exitPrice: execPrice,
          shares: shares,
          pnl: pnl,
          returnPct: retPct,
          holdingDays: math.max(1, i - entryIndex),
          entryReason: entryReason,
          exitReason: pendingReason,
        ));
        cash = netProceeds;
        shares = 0.0;
        activeStopLoss = null;
        activeTakeProfit = null;
      }
      pendingBuy = false;
      pendingSell = false;

      // 2. Intraday ATR Stop-Loss / Take-Profit check if holding a position.
      if (shares > 0.0) {
        double? exitPrice;
        String? riskExitReason;
        if (activeStopLoss != null && c.low <= activeStopLoss) {
          exitPrice = math.min(c.open, activeStopLoss);
          riskExitReason = '觸及 ATR 止蝕保護';
        } else if (activeTakeProfit != null && c.high >= activeTakeProfit) {
          exitPrice = math.max(c.open, activeTakeProfit);
          riskExitReason = '觸及 ATR 止賺目標';
        }
        if (exitPrice != null && riskExitReason != null) {
          final grossProceeds = shares * exitPrice;
          final commission = grossProceeds * config.commissionRate;
          final netProceeds = grossProceeds - commission;
          final costBasis = shares * entryPrice * (1.0 + config.commissionRate);
          final pnl = netProceeds - costBasis;
          final retPct = costBasis > 0 ? (pnl / costBasis) * 100.0 : 0.0;
          trades.add(TradeRecord(
            entryIndex: entryIndex,
            exitIndex: i,
            entryDate: candles[entryIndex].timestamp,
            exitDate: c.timestamp,
            entryPrice: entryPrice,
            exitPrice: exitPrice,
            shares: shares,
            pnl: pnl,
            returnPct: retPct,
            holdingDays: math.max(1, i - entryIndex),
            entryReason: entryReason,
            exitReason: riskExitReason,
          ));
          cash = netProceeds;
          shares = 0.0;
          activeStopLoss = null;
          activeTakeProfit = null;
        }
      }

      // 3. Record end-of-day mark-to-market equity.
      final strategyEq = cash + shares * c.close;
      final buyHoldEq = buyHoldStartPrice > 0
          ? config.initialCapital * (c.close / buyHoldStartPrice)
          : config.initialCapital;
      equityCurve.add(EquityPoint(
        index: i,
        timestamp: c.timestamp,
        strategyEquity: strategyEq,
        buyHoldEquity: buyHoldEq,
      ));

      // 4. Evaluate signal at bar `i` close for execution on bar `i+1` open.
      if (i < n - 1) {
        final analysis = scoringEngine.evaluateAt(snapshot, strategy, index: i);
        if (shares == 0.0 && analysis.compositeScore >= strategy.buyThreshold) {
          pendingBuy = true;
          pendingReason =
              '${analysis.action.label}（評分 +${analysis.compositeScore.toStringAsFixed(0)}）';
        } else if (shares > 0.0 &&
            analysis.compositeScore <= strategy.sellThreshold) {
          pendingSell = true;
          pendingReason =
              '${analysis.action.label}（評分 ${analysis.compositeScore.toStringAsFixed(0)}）';
        }
      }
    }

    // Include open position mark-to-market summary if still invested at end.
    if (shares > 0.0) {
      final last = candles.last;
      final grossVal = shares * last.close;
      final costBasis = shares * entryPrice * (1.0 + config.commissionRate);
      final pnl = grossVal - costBasis;
      final retPct = costBasis > 0 ? (pnl / costBasis) * 100.0 : 0.0;
      trades.add(TradeRecord(
        entryIndex: entryIndex,
        exitIndex: n - 1,
        entryDate: candles[entryIndex].timestamp,
        exitDate: last.timestamp,
        entryPrice: entryPrice,
        exitPrice: last.close,
        shares: shares,
        pnl: pnl,
        returnPct: retPct,
        holdingDays: math.max(1, (n - 1) - entryIndex),
        entryReason: entryReason,
        exitReason: '持倉中（按最新收市價計算）',
        isOpen: true,
      ));
    }

    final finalEq = equityCurve.isNotEmpty
        ? equityCurve.last.strategyEquity
        : config.initialCapital;
    final finalBuyHold = equityCurve.isNotEmpty
        ? equityCurve.last.buyHoldEquity
        : config.initialCapital;

    final totalReturnPct =
        ((finalEq - config.initialCapital) / config.initialCapital) * 100.0;
    final buyHoldReturnPct =
        ((finalBuyHold - config.initialCapital) / config.initialCapital) * 100.0;

    final tradingBars = equityCurve.length;
    final years = math.max(0.05, tradingBars / 252.0);
    final growthRatio = math.max(0.0001, finalEq / config.initialCapital);
    final annualizedReturnPct = (math.pow(growthRatio, 1.0 / years) - 1.0) * 100.0;

    // Max drawdown & Sharpe ratio from equity curve
    double peak = config.initialCapital;
    double maxDd = 0.0;
    final dailyReturns = <double>[];
    for (int k = 0; k < equityCurve.length; k++) {
      final eq = equityCurve[k].strategyEquity;
      if (eq > peak) peak = eq;
      if (peak > 0) {
        final dd = ((peak - eq) / peak) * 100.0;
        if (dd > maxDd) maxDd = dd;
      }
      if (k > 0 && equityCurve[k - 1].strategyEquity > 0) {
        dailyReturns.add(
          (eq - equityCurve[k - 1].strategyEquity) /
              equityCurve[k - 1].strategyEquity,
        );
      }
    }

    double sharpe = 0.0;
    if (dailyReturns.length > 5) {
      final mean = dailyReturns.reduce((a, b) => a + b) / dailyReturns.length;
      double variance = 0.0;
      for (final r in dailyReturns) {
        final d = r - mean;
        variance += d * d;
      }
      final std = math.sqrt(variance / dailyReturns.length);
      if (std > 1e-9) {
        sharpe = (mean / std) * math.sqrt(252.0);
      }
    }

    final winningTrades = trades.where((t) => t.pnl > 0).length;
    final losingTrades = trades.where((t) => t.pnl <= 0).length;
    final winRatePct =
        trades.isNotEmpty ? (winningTrades / trades.length) * 100.0 : 0.0;

    double grossProfit = 0.0;
    double grossLoss = 0.0;
    int totalHold = 0;
    for (final t in trades) {
      totalHold += t.holdingDays;
      if (t.pnl > 0) {
        grossProfit += t.pnl;
      } else {
        grossLoss += t.pnl.abs();
      }
    }
    final profitFactor = grossLoss > 0
        ? grossProfit / grossLoss
        : (grossProfit > 0 ? 9.99 : 0.0);
    final avgHold = trades.isNotEmpty ? totalHold / trades.length : 0.0;

    return BacktestResult(
      config: config,
      trades: trades.reversed.toList(), // Most recent first for UI
      equityCurve: equityCurve,
      totalReturnPct: totalReturnPct,
      buyHoldReturnPct: buyHoldReturnPct,
      annualizedReturnPct: annualizedReturnPct,
      winRatePct: winRatePct,
      profitFactor: profitFactor,
      maxDrawdownPct: maxDd,
      sharpeRatio: sharpe,
      totalTrades: trades.length,
      winningTrades: winningTrades,
      losingTrades: losingTrades,
      avgHoldingDays: avgHold,
      finalEquity: finalEq,
    );
  }
}
