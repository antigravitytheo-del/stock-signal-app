/// Domain models for technical analysis indicators, signals, and strategies.

enum IndicatorCategory {
  trend,
  momentum,
  volatility,
  volume,
}

extension IndicatorCategoryX on IndicatorCategory {
  String get label {
    switch (this) {
      case IndicatorCategory.trend:
        return '趨勢指標';
      case IndicatorCategory.momentum:
        return '動能震盪';
      case IndicatorCategory.volatility:
        return '波動通道';
      case IndicatorCategory.volume:
        return '成交量能';
    }
  }
}

enum IndicatorId {
  // Trend (8)
  smaCross,
  emaTrend,
  wmaHma,
  macd,
  adxDmi,
  parabolicSar,
  ichimoku,
  superTrend,
  // Momentum (7)
  rsi,
  kdj,
  williamsR,
  cci,
  roc,
  awesomeOscillator,
  mfi,
  // Volatility (4)
  bollingerBands,
  atrVolatility,
  keltnerSqueeze,
  donchianChannel,
  // Volume (4)
  volumeRatio,
  obv,
  vwap,
  cmf,
  // Pattern confirmation (1)
  candlestickPatterns,
}

extension IndicatorIdX on IndicatorId {
  String get label {
    switch (this) {
      case IndicatorId.smaCross:
        return 'SMA 均線排列 (20/50/200)';
      case IndicatorId.emaTrend:
        return 'EMA 指數均線 (12/26/50)';
      case IndicatorId.wmaHma:
        return 'HMA / WMA 赫爾均線';
      case IndicatorId.macd:
        return 'MACD (12, 26, 9)';
      case IndicatorId.adxDmi:
        return 'ADX / DMI 趨勢強度 (14)';
      case IndicatorId.parabolicSar:
        return 'Parabolic SAR 拋物線轉向';
      case IndicatorId.ichimoku:
        return 'Ichimoku 一目均衡表';
      case IndicatorId.superTrend:
        return 'SuperTrend 超級趨勢';
      case IndicatorId.rsi:
        return 'RSI 相對強弱 (14)';
      case IndicatorId.kdj:
        return 'Stochastic KDJ (9, 3, 3)';
      case IndicatorId.williamsR:
        return 'Williams %R 威廉指標 (14)';
      case IndicatorId.cci:
        return 'CCI 順勢指標 (20)';
      case IndicatorId.roc:
        return 'ROC 價格變動率 (12)';
      case IndicatorId.awesomeOscillator:
        return 'AO 動量震盪指標';
      case IndicatorId.mfi:
        return 'MFI 資金流量指標 (14)';
      case IndicatorId.bollingerBands:
        return 'Bollinger Bands 布林帶';
      case IndicatorId.atrVolatility:
        return 'ATR 波動突破評估 (14)';
      case IndicatorId.keltnerSqueeze:
        return 'Keltner / TTM Squeeze 擠壓';
      case IndicatorId.donchianChannel:
        return 'Donchian 唐奇安通道 (20)';
      case IndicatorId.volumeRatio:
        return '量比 & 成交量均線';
      case IndicatorId.obv:
        return 'OBV 能量潮趨勢';
      case IndicatorId.vwap:
        return 'VWAP 機構加權均價';
      case IndicatorId.cmf:
        return 'CMF 蔡金資金流 (20)';
      case IndicatorId.candlestickPatterns:
        return 'K 線反轉型態識別';
    }
  }

  IndicatorCategory get category {
    switch (this) {
      case IndicatorId.smaCross:
      case IndicatorId.emaTrend:
      case IndicatorId.wmaHma:
      case IndicatorId.macd:
      case IndicatorId.adxDmi:
      case IndicatorId.parabolicSar:
      case IndicatorId.ichimoku:
      case IndicatorId.superTrend:
        return IndicatorCategory.trend;
      case IndicatorId.rsi:
      case IndicatorId.kdj:
      case IndicatorId.williamsR:
      case IndicatorId.cci:
      case IndicatorId.roc:
      case IndicatorId.awesomeOscillator:
      case IndicatorId.mfi:
      case IndicatorId.candlestickPatterns:
        return IndicatorCategory.momentum;
      case IndicatorId.bollingerBands:
      case IndicatorId.atrVolatility:
      case IndicatorId.keltnerSqueeze:
      case IndicatorId.donchianChannel:
        return IndicatorCategory.volatility;
      case IndicatorId.volumeRatio:
      case IndicatorId.obv:
      case IndicatorId.vwap:
      case IndicatorId.cmf:
        return IndicatorCategory.volume;
    }
  }
}

enum ActionSignal {
  strongBuy,
  buy,
  hold,
  sell,
  strongSell,
}

extension ActionSignalX on ActionSignal {
  String get label {
    switch (this) {
      case ActionSignal.strongBuy:
        return '強力入市';
      case ActionSignal.buy:
        return '建議入市';
      case ActionSignal.hold:
        return '觀望持有';
      case ActionSignal.sell:
        return '建議出市';
      case ActionSignal.strongSell:
        return '強力出市';
    }
  }

  String get shortLabel {
    switch (this) {
      case ActionSignal.strongBuy:
        return '強買';
      case ActionSignal.buy:
        return '入市';
      case ActionSignal.hold:
        return '觀望';
      case ActionSignal.sell:
        return '出市';
      case ActionSignal.strongSell:
        return '強賣';
    }
  }

  bool get isBullish =>
      this == ActionSignal.strongBuy || this == ActionSignal.buy;

  bool get isBearish =>
      this == ActionSignal.strongSell || this == ActionSignal.sell;
}

enum MarketRegime {
  strongTrendUp,
  strongTrendDown,
  ranging,
  volatileBreakout,
}

extension MarketRegimeX on MarketRegime {
  String get label {
    switch (this) {
      case MarketRegime.strongTrendUp:
        return '明確上升趨勢市';
      case MarketRegime.strongTrendDown:
        return '明確下跌趨勢市';
      case MarketRegime.ranging:
        return '區間震盪整固市';
      case MarketRegime.volatileBreakout:
        return '蓄勢／高波動突破';
    }
  }

  String get advice {
    switch (this) {
      case MarketRegime.strongTrendUp:
        return 'ADX 顯示上升動能強勁，趨勢追蹤指標（均線、MACD、SuperTrend）權重最具參考價值。';
      case MarketRegime.strongTrendDown:
        return '空頭趨勢主導，切忌盲目撈底，宜等待動能底背馳或站穩短期均線再考慮入市。';
      case MarketRegime.ranging:
        return 'ADX 偏低呈橫行格局，震盪指標（RSI、KDJ、布林帶上下軌）的高沽低揸效果更佳。';
      case MarketRegime.volatileBreakout:
        return '波幅顯著擴張或剛脫離擠壓區間，宜嚴守 ATR 止蝕並配合放量確認方向。';
    }
  }
}

class CandlestickPattern {
  const CandlestickPattern({
    required this.name,
    required this.score,
    required this.description,
  });

  final String name;
  final double score; // -1.0 to +1.0
  final String description;
}

class IndicatorSignal {
  const IndicatorSignal({
    required this.id,
    required this.name,
    required this.category,
    required this.score,
    required this.valueText,
    required this.signalLabel,
    required this.rationale,
  });

  final IndicatorId id;
  final String name;
  final IndicatorCategory category;
  final double score; // clamped [-1.0, 1.0]
  final String valueText;
  final String signalLabel;
  final String rationale;
}

class TradePlan {
  const TradePlan({
    required this.entryLow,
    required this.entryHigh,
    required this.stopLoss,
    required this.takeProfit1,
    required this.takeProfit2,
    required this.riskReward1,
    required this.riskReward2,
    required this.atrValue,
    required this.positionNote,
  });

  final double entryLow;
  final double entryHigh;
  final double stopLoss;
  final double takeProfit1;
  final double takeProfit2;
  final double riskReward1;
  final double riskReward2;
  final double atrValue;
  final String positionNote;
}

class HistoricalSignalMarker {
  const HistoricalSignalMarker({
    required this.index,
    required this.timestamp,
    required this.price,
    required this.isBuy,
    required this.score,
    required this.label,
  });

  final int index;
  final DateTime timestamp;
  final double price;
  final bool isBuy;
  final double score;
  final String label;
}

class CompositeAnalysis {
  const CompositeAnalysis({
    required this.index,
    required this.timestamp,
    required this.closePrice,
    required this.compositeScore,
    required this.action,
    required this.confidence,
    required this.regime,
    required this.categoryScores,
    required this.signals,
    required this.detectedPatterns,
    required this.tradePlan,
    required this.summaryText,
    required this.bullishCount,
    required this.neutralCount,
    required this.bearishCount,
  });

  final int index;
  final DateTime timestamp;
  final double closePrice;
  final double compositeScore; // -100 to +100
  final ActionSignal action;
  final double confidence; // 0 to 100
  final MarketRegime regime;
  final Map<IndicatorCategory, double> categoryScores; // -100 to +100
  final List<IndicatorSignal> signals;
  final List<CandlestickPattern> detectedPatterns;
  final TradePlan tradePlan;
  final String summaryText;
  final int bullishCount;
  final int neutralCount;
  final int bearishCount;
}

enum StrategyPreset {
  balanced,
  shortTermSwing,
  longTermTrend,
  meanReversion,
  custom,
}

extension StrategyPresetX on StrategyPreset {
  String get label {
    switch (this) {
      case StrategyPreset.balanced:
        return '均衡綜合';
      case StrategyPreset.shortTermSwing:
        return '短線波段';
      case StrategyPreset.longTermTrend:
        return '中長線趨勢';
      case StrategyPreset.meanReversion:
        return '超買超賣反轉';
      case StrategyPreset.custom:
        return '自訂策略';
    }
  }

  String get description {
    switch (this) {
      case StrategyPreset.balanced:
        return '平衡趨勢、動能、波動率與成交量四大維度，適合一般港美股波段判斷。';
      case StrategyPreset.shortTermSwing:
        return '偏重 KDJ、RSI、MACD、SuperTrend 與布林帶，捕捉 3–15 個交易日波段轉折。';
      case StrategyPreset.longTermTrend:
        return '強調 SMA50/200、EMA、ADX、一目均衡表與 OBV，過濾雜訊順勢持有。';
      case StrategyPreset.meanReversion:
        return '著重 RSI、KDJ、Williams %R、CCI、MFI 及布林下軌超賣反彈與超買獲利。';
      case StrategyPreset.custom:
        return '依據你個人微調的類別權重、啟用指標與買賣門檻計算。';
    }
  }
}

class StrategyConfig {
  const StrategyConfig({
    required this.preset,
    required this.categoryWeights,
    required this.enabledIndicators,
    this.buyThreshold = 20.0,
    this.strongBuyThreshold = 55.0,
    this.sellThreshold = -20.0,
    this.strongSellThreshold = -55.0,
  });

  final StrategyPreset preset;
  final Map<IndicatorCategory, double> categoryWeights;
  final Set<IndicatorId> enabledIndicators;
  final double buyThreshold;
  final double strongBuyThreshold;
  final double sellThreshold;
  final double strongSellThreshold;

  static Set<IndicatorId> get allIndicators => IndicatorId.values.toSet();

  factory StrategyConfig.fromPreset(StrategyPreset preset) {
    switch (preset) {
      case StrategyPreset.balanced:
      case StrategyPreset.custom:
        return StrategyConfig(
          preset: preset,
          categoryWeights: const {
            IndicatorCategory.trend: 0.35,
            IndicatorCategory.momentum: 0.30,
            IndicatorCategory.volatility: 0.15,
            IndicatorCategory.volume: 0.20,
          },
          enabledIndicators: allIndicators,
        );
      case StrategyPreset.shortTermSwing:
        return StrategyConfig(
          preset: StrategyPreset.shortTermSwing,
          categoryWeights: const {
            IndicatorCategory.trend: 0.28,
            IndicatorCategory.momentum: 0.38,
            IndicatorCategory.volatility: 0.19,
            IndicatorCategory.volume: 0.15,
          },
          enabledIndicators: allIndicators,
          buyThreshold: 18.0,
          strongBuyThreshold: 50.0,
          sellThreshold: -18.0,
          strongSellThreshold: -50.0,
        );
      case StrategyPreset.longTermTrend:
        return const StrategyConfig(
          preset: StrategyPreset.longTermTrend,
          categoryWeights: {
            IndicatorCategory.trend: 0.50,
            IndicatorCategory.momentum: 0.15,
            IndicatorCategory.volatility: 0.10,
            IndicatorCategory.volume: 0.25,
          },
          enabledIndicators: {
            IndicatorId.smaCross,
            IndicatorId.emaTrend,
            IndicatorId.wmaHma,
            IndicatorId.macd,
            IndicatorId.adxDmi,
            IndicatorId.parabolicSar,
            IndicatorId.ichimoku,
            IndicatorId.superTrend,
            IndicatorId.rsi,
            IndicatorId.roc,
            IndicatorId.mfi,
            IndicatorId.bollingerBands,
            IndicatorId.donchianChannel,
            IndicatorId.volumeRatio,
            IndicatorId.obv,
            IndicatorId.vwap,
            IndicatorId.cmf,
          },
          buyThreshold: 24.0,
          strongBuyThreshold: 58.0,
          sellThreshold: -24.0,
          strongSellThreshold: -58.0,
        );
      case StrategyPreset.meanReversion:
        return StrategyConfig(
          preset: StrategyPreset.meanReversion,
          categoryWeights: const {
            IndicatorCategory.trend: 0.15,
            IndicatorCategory.momentum: 0.48,
            IndicatorCategory.volatility: 0.22,
            IndicatorCategory.volume: 0.15,
          },
          enabledIndicators: allIndicators,
          buyThreshold: 22.0,
          strongBuyThreshold: 52.0,
          sellThreshold: -22.0,
          strongSellThreshold: -52.0,
        );
    }
  }

  StrategyConfig copyWith({
    StrategyPreset? preset,
    Map<IndicatorCategory, double>? categoryWeights,
    Set<IndicatorId>? enabledIndicators,
    double? buyThreshold,
    double? strongBuyThreshold,
    double? sellThreshold,
    double? strongSellThreshold,
  }) {
    return StrategyConfig(
      preset: preset ?? this.preset,
      categoryWeights: categoryWeights ?? this.categoryWeights,
      enabledIndicators: enabledIndicators ?? this.enabledIndicators,
      buyThreshold: buyThreshold ?? this.buyThreshold,
      strongBuyThreshold: strongBuyThreshold ?? this.strongBuyThreshold,
      sellThreshold: sellThreshold ?? this.sellThreshold,
      strongSellThreshold: strongSellThreshold ?? this.strongSellThreshold,
    );
  }

  Map<String, dynamic> toJson() => {
        'preset': preset.name,
        'categoryWeights':
            categoryWeights.map((k, v) => MapEntry(k.name, v)),
        'enabledIndicators': enabledIndicators.map((e) => e.name).toList(),
        'buyThreshold': buyThreshold,
        'strongBuyThreshold': strongBuyThreshold,
        'sellThreshold': sellThreshold,
        'strongSellThreshold': strongSellThreshold,
      };

  factory StrategyConfig.fromJson(Map<String, dynamic> json) {
    final presetName = json['preset'] as String? ?? 'balanced';
    final preset = StrategyPreset.values.firstWhere(
      (e) => e.name == presetName,
      orElse: () => StrategyPreset.balanced,
    );
    final rawWeights = (json['categoryWeights'] as Map<String, dynamic>?) ?? {};
    final weights = <IndicatorCategory, double>{};
    for (final cat in IndicatorCategory.values) {
      weights[cat] = (rawWeights[cat.name] as num?)?.toDouble() ??
          StrategyConfig.fromPreset(preset).categoryWeights[cat]!;
    }
    final rawEnabled = (json['enabledIndicators'] as List<dynamic>?);
    final enabled = rawEnabled == null
        ? allIndicators
        : rawEnabled
            .map((e) => IndicatorId.values
                .where((id) => id.name == e.toString())
                .firstOrNull)
            .whereType<IndicatorId>()
            .toSet();
    return StrategyConfig(
      preset: preset,
      categoryWeights: weights,
      enabledIndicators: enabled.isEmpty ? allIndicators : enabled,
      buyThreshold: (json['buyThreshold'] as num?)?.toDouble() ?? 20.0,
      strongBuyThreshold:
          (json['strongBuyThreshold'] as num?)?.toDouble() ?? 55.0,
      sellThreshold: (json['sellThreshold'] as num?)?.toDouble() ?? -20.0,
      strongSellThreshold:
          (json['strongSellThreshold'] as num?)?.toDouble() ?? -55.0,
    );
  }
}
