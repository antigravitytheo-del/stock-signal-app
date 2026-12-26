/// Domain models for historical strategy backtesting.

class BacktestConfig {
  const BacktestConfig({
    this.initialCapital = 100000.0,
    this.commissionRate = 0.001, // 0.1% per side
    this.useAtrStopLoss = true,
    this.atrStopMultiplier = 2.0,
    this.useAtrTakeProfit = false,
    this.atrTakeProfitMultiplier = 3.5,
  });

  final double initialCapital;
  final double commissionRate;
  final bool useAtrStopLoss;
  final double atrStopMultiplier;
  final bool useAtrTakeProfit;
  final double atrTakeProfitMultiplier;

  BacktestConfig copyWith({
    double? initialCapital,
    double? commissionRate,
    bool? useAtrStopLoss,
    double? atrStopMultiplier,
    bool? useAtrTakeProfit,
    double? atrTakeProfitMultiplier,
  }) {
    return BacktestConfig(
      initialCapital: initialCapital ?? this.initialCapital,
      commissionRate: commissionRate ?? this.commissionRate,
      useAtrStopLoss: useAtrStopLoss ?? this.useAtrStopLoss,
      atrStopMultiplier: atrStopMultiplier ?? this.atrStopMultiplier,
      useAtrTakeProfit: useAtrTakeProfit ?? this.useAtrTakeProfit,
      atrTakeProfitMultiplier:
          atrTakeProfitMultiplier ?? this.atrTakeProfitMultiplier,
    );
  }
}

class TradeRecord {
  const TradeRecord({
    required this.entryIndex,
    required this.exitIndex,
    required this.entryDate,
    required this.exitDate,
    required this.entryPrice,
    required this.exitPrice,
    required this.shares,
    required this.pnl,
    required this.returnPct,
    required this.holdingDays,
    required this.entryReason,
    required this.exitReason,
    this.isOpen = false,
  });

  final int entryIndex;
  final int exitIndex;
  final DateTime entryDate;
  final DateTime exitDate;
  final double entryPrice;
  final double exitPrice;
  final double shares;
  final double pnl;
  final double returnPct;
  final int holdingDays;
  final String entryReason;
  final String exitReason;
  final bool isOpen;
}

class EquityPoint {
  const EquityPoint({
    required this.index,
    required this.timestamp,
    required this.strategyEquity,
    required this.buyHoldEquity,
  });

  final int index;
  final DateTime timestamp;
  final double strategyEquity;
  final double buyHoldEquity;
}

class BacktestResult {
  const BacktestResult({
    required this.config,
    required this.trades,
    required this.equityCurve,
    required this.totalReturnPct,
    required this.buyHoldReturnPct,
    required this.annualizedReturnPct,
    required this.winRatePct,
    required this.profitFactor,
    required this.maxDrawdownPct,
    required this.sharpeRatio,
    required this.totalTrades,
    required this.winningTrades,
    required this.losingTrades,
    required this.avgHoldingDays,
    required this.finalEquity,
  });

  final BacktestConfig config;
  final List<TradeRecord> trades;
  final List<EquityPoint> equityCurve;
  final double totalReturnPct;
  final double buyHoldReturnPct;
  final double annualizedReturnPct;
  final double winRatePct;
  final double profitFactor;
  final double maxDrawdownPct;
  final double sharpeRatio;
  final int totalTrades;
  final int winningTrades;
  final int losingTrades;
  final double avgHoldingDays;
  final double finalEquity;
}
