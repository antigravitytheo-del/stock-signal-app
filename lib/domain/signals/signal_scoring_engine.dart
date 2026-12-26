import 'dart:math' as math;
import '../indicators/technical_analysis_engine.dart';
import '../indicators/volatility_volume_indicators.dart';
import '../models/analysis_models.dart';

/// Evaluates all 23 technical indicators + candlestick patterns into an
/// actionable Entry / Hold / Exit score, confidence, regime, and ATR trade plan.
class SignalScoringEngine {
  const SignalScoringEngine();

  CompositeAnalysis evaluateAt(
    TechnicalIndicatorSnapshot snap,
    StrategyConfig config, {
    int? index,
  }) {
    final candles = snap.candles;
    final i = (index ?? (candles.length - 1)).clamp(0, candles.length - 1);
    final c = candles[i];

    final allSignals = <IndicatorSignal>[];
    final patterns = CandlestickPatternDetector.detectAt(candles, i);

    void addIfEnabled(IndicatorId id, IndicatorSignal? sig) {
      if (sig != null && config.enabledIndicators.contains(id)) {
        allSignals.add(sig);
      }
    }

    // --- 1. TREND INDICATORS (8) ---
    addIfEnabled(IndicatorId.smaCross, _scoreSma(snap, i));
    addIfEnabled(IndicatorId.emaTrend, _scoreEma(snap, i));
    addIfEnabled(IndicatorId.wmaHma, _scoreHmaWma(snap, i));
    addIfEnabled(IndicatorId.macd, _scoreMacd(snap, i));
    addIfEnabled(IndicatorId.adxDmi, _scoreAdx(snap, i));
    addIfEnabled(IndicatorId.parabolicSar, _scoreSar(snap, i));
    addIfEnabled(IndicatorId.ichimoku, _scoreIchimoku(snap, i));
    addIfEnabled(IndicatorId.superTrend, _scoreSuperTrend(snap, i));

    // --- 2. MOMENTUM INDICATORS (7) ---
    addIfEnabled(IndicatorId.rsi, _scoreRsi(snap, i));
    addIfEnabled(IndicatorId.kdj, _scoreKdj(snap, i));
    addIfEnabled(IndicatorId.williamsR, _scoreWilliamsR(snap, i));
    addIfEnabled(IndicatorId.cci, _scoreCci(snap, i));
    addIfEnabled(IndicatorId.roc, _scoreRoc(snap, i));
    addIfEnabled(IndicatorId.awesomeOscillator, _scoreAo(snap, i));
    addIfEnabled(IndicatorId.mfi, _scoreMfi(snap, i));

    // --- 3. VOLATILITY & CHANNEL INDICATORS (4) ---
    addIfEnabled(IndicatorId.bollingerBands, _scoreBollinger(snap, i));
    addIfEnabled(IndicatorId.atrVolatility, _scoreAtr(snap, i));
    addIfEnabled(IndicatorId.keltnerSqueeze, _scoreKeltner(snap, i));
    addIfEnabled(IndicatorId.donchianChannel, _scoreDonchian(snap, i));

    // --- 4. VOLUME INDICATORS (4) ---
    addIfEnabled(IndicatorId.volumeRatio, _scoreVolumeRatio(snap, i));
    addIfEnabled(IndicatorId.obv, _scoreObv(snap, i));
    addIfEnabled(IndicatorId.vwap, _scoreVwap(snap, i));
    addIfEnabled(IndicatorId.cmf, _scoreCmf(snap, i));

    // --- 5. CANDLESTICK PATTERN CONFIRMATION ---
    if (config.enabledIndicators.contains(IndicatorId.candlestickPatterns)) {
      allSignals.add(_scorePatterns(patterns));
    }

    // Aggregate per-category scores (-100 to +100)
    final categoryScores = <IndicatorCategory, double>{};
    double weightedSum = 0.0;
    double totalWeight = 0.0;

    for (final cat in IndicatorCategory.values) {
      final catSigs = allSignals.where((s) => s.category == cat).toList();
      if (catSigs.isEmpty) {
        categoryScores[cat] = 0.0;
        continue;
      }
      final avg = catSigs.map((s) => s.score).reduce((a, b) => a + b) /
          catSigs.length;
      final catScore = (avg * 100.0).clamp(-100.0, 100.0);
      categoryScores[cat] = catScore;
      final w = config.categoryWeights[cat] ?? 0.25;
      weightedSum += catScore * w;
      totalWeight += w;
    }

    final compositeScore =
        totalWeight > 0 ? (weightedSum / totalWeight).clamp(-100.0, 100.0) : 0.0;

    final action = _classifyAction(compositeScore, config);
    final regime = _detectRegime(snap, i);

    int bullish = 0;
    int neutral = 0;
    int bearish = 0;
    for (final s in allSignals) {
      if (s.score >= 0.2) {
        bullish++;
      } else if (s.score <= -0.2) {
        bearish++;
      } else {
        neutral++;
      }
    }

    // Confidence: agreement ratio + pillar alignment + magnitude
    final total = allSignals.isEmpty ? 1 : allSignals.length;
    final dominantCount = compositeScore >= 0 ? bullish : bearish;
    final agreementRatio = dominantCount / total;
    int alignedPillars = 0;
    for (final v in categoryScores.values) {
      if ((compositeScore >= 0 && v > 8) || (compositeScore < 0 && v < -8)) {
        alignedPillars++;
      }
    }
    final pillarBonus = (alignedPillars / 4.0) * 35.0;
    final magnitudeBonus = (compositeScore.abs() / 100.0) * 25.0;
    final rawConfidence = agreementRatio * 40.0 + pillarBonus + magnitudeBonus;
    final confidence =
        action == ActionSignal.hold
            ? math.min(68.0, rawConfidence.clamp(25.0, 68.0))
            : rawConfidence.clamp(15.0, 96.0);

    final tradePlan = _buildTradePlan(snap, i, action);
    final summary = _buildSummary(
      action: action,
      score: compositeScore,
      regime: regime,
      bullish: bullish,
      bearish: bearish,
      neutral: neutral,
    );

    return CompositeAnalysis(
      index: i,
      timestamp: c.timestamp,
      closePrice: c.close,
      compositeScore: compositeScore,
      action: action,
      confidence: confidence,
      regime: regime,
      categoryScores: categoryScores,
      signals: allSignals,
      detectedPatterns: patterns,
      tradePlan: tradePlan,
      summaryText: summary,
      bullishCount: bullish,
      neutralCount: neutral,
      bearishCount: bearish,
    );
  }

  /// Generates historical chart markers (B/S transitions) across the series.
  List<HistoricalSignalMarker> generateHistoricalMarkers(
    TechnicalIndicatorSnapshot snap,
    StrategyConfig config, {
    int warmupBars = 35,
  }) {
    final markers = <HistoricalSignalMarker>[];
    final n = snap.candles.length;
    if (n <= warmupBars) return markers;

    bool inPosition = false;
    int lastSignalIdx = -99;

    for (int i = warmupBars; i < n; i++) {
      final analysis = evaluateAt(snap, config, index: i);
      final score = analysis.compositeScore;
      // Avoid noisy flip-flopping within 3 bars
      if (i - lastSignalIdx < 3) continue;

      if (!inPosition && score >= config.buyThreshold) {
        inPosition = true;
        lastSignalIdx = i;
        markers.add(HistoricalSignalMarker(
          index: i,
          timestamp: snap.candles[i].timestamp,
          price: snap.candles[i].low,
          isBuy: true,
          score: score,
          label: score >= config.strongBuyThreshold ? '強買' : '入市',
        ));
      } else if (inPosition && score <= config.sellThreshold) {
        inPosition = false;
        lastSignalIdx = i;
        markers.add(HistoricalSignalMarker(
          index: i,
          timestamp: snap.candles[i].timestamp,
          price: snap.candles[i].high,
          isBuy: false,
          score: score,
          label: score <= config.strongSellThreshold ? '強賣' : '出市',
        ));
      }
    }
    return markers;
  }

  ActionSignal _classifyAction(double score, StrategyConfig config) {
    if (score >= config.strongBuyThreshold) return ActionSignal.strongBuy;
    if (score >= config.buyThreshold) return ActionSignal.buy;
    if (score <= config.strongSellThreshold) return ActionSignal.strongSell;
    if (score <= config.sellThreshold) return ActionSignal.sell;
    return ActionSignal.hold;
  }

  MarketRegime _detectRegime(TechnicalIndicatorSnapshot snap, int i) {
    final adx = snap.adx.adx[i];
    final pDi = snap.adx.plusDi[i] ?? 0.0;
    final mDi = snap.adx.minusDi[i] ?? 0.0;
    final squeezeNow = snap.keltner.isSqueeze[i];
    final squeezePrev = i > 0 ? snap.keltner.isSqueeze[i - 1] : false;
    final bw = snap.bollinger.bandwidth[i] ?? 0.0;

    if ((squeezePrev && !squeezeNow) || bw > 22.0) {
      return MarketRegime.volatileBreakout;
    }
    if (adx != null && adx >= 25.0) {
      return pDi >= mDi
          ? MarketRegime.strongTrendUp
          : MarketRegime.strongTrendDown;
    }
    return MarketRegime.ranging;
  }

  TradePlan _buildTradePlan(
    TechnicalIndicatorSnapshot snap,
    int i,
    ActionSignal action,
  ) {
    final close = snap.candles[i].close;
    final atr = snap.atr14[i] ?? (close * 0.025);
    final safeAtr = atr > 0 ? atr : (close * 0.02);
    final ema20 = snap.ema12[i] ?? close;
    final vwap = snap.vwap[i] ?? close;
    final sar = snap.sar.sar[i];

    // Entry zone: slight pullback support around EMA/VWAP or 0.4*ATR below close
    final pullbackRef = math.min(close, math.max(close - 0.8 * safeAtr, math.min(ema20, vwap)));
    final entryLow = math.max(0.01, pullbackRef);
    final entryHigh = close + 0.15 * safeAtr;

    double stopLoss = close - 2.0 * safeAtr;
    if (sar != null && sar < close && sar > close - 3.0 * safeAtr) {
      stopLoss = math.min(stopLoss, sar);
    }
    stopLoss = math.max(0.01, stopLoss);

    final risk = math.max(0.01, close - stopLoss);
    final tp1 = close + risk * 1.5;
    final tp2 = close + risk * 2.5;

    final String note;
    switch (action) {
      case ActionSignal.strongBuy:
        note = '多數趨勢與動能指標共振看漲，可考慮於參考區間分兩注建倉，嚴守止蝕位。';
        break;
      case ActionSignal.buy:
        note = '技術面偏強，適合逢回踩支撐區分批吸納，跌破 ATR 止蝕位即嚴格離場。';
        break;
      case ActionSignal.hold:
        note = '多空訊號分歧或處於震盪區，建議觀望待放量突破或回調至支撐位再行動。';
        break;
      case ActionSignal.sell:
        note = '技術動能轉弱，持貨者宜分批減倉鎖定利潤，未持貨者暫不宜追高。';
        break;
      case ActionSignal.strongSell:
        note = '多項指標同步發出轉弱／見頂訊號，建議果斷出市避險並等待明確止跌訊號。';
        break;
    }

    return TradePlan(
      entryLow: entryLow,
      entryHigh: entryHigh,
      stopLoss: stopLoss,
      takeProfit1: tp1,
      takeProfit2: tp2,
      riskReward1: (tp1 - close) / risk,
      riskReward2: (tp2 - close) / risk,
      atrValue: safeAtr,
      positionNote: note,
    );
  }

  String _buildSummary({
    required ActionSignal action,
    required double score,
    required MarketRegime regime,
    required int bullish,
    required int bearish,
    required int neutral,
  }) {
    final scoreStr = score >= 0 ? '+${score.toStringAsFixed(1)}' : score.toStringAsFixed(1);
    return '綜合評分 $scoreStr（看漲 $bullish 項／中性 $neutral 項／看跌 $bearish 項），'
        '當前判別為「${regime.label}」，系統建議「${action.label}」。';
  }

  String _labelFromScore(double s) {
    if (s >= 0.55) return '強力看漲';
    if (s >= 0.2) return '看漲';
    if (s <= -0.55) return '強力看跌';
    if (s <= -0.2) return '看跌';
    return '中性';
  }

  // ==================== INDIVIDUAL INDICATOR SCORERS ====================

  IndicatorSignal? _scoreSma(TechnicalIndicatorSnapshot snap, int i) {
    final close = snap.candles[i].close;
    final s20 = snap.sma20[i];
    final s50 = snap.sma50[i];
    final s200 = snap.sma200[i];
    if (s20 == null) return null;

    double score = 0.0;
    final reasons = <String>[];
    if (close > s20) {
      score += 0.35;
      reasons.add('收市價站於 SMA20 上方');
    } else {
      score -= 0.35;
      reasons.add('收市價跌穿 SMA20');
    }

    if (s50 != null) {
      if (s20 > s50) {
        score += 0.35;
        reasons.add('SMA20 高於 SMA50（短中期多頭）');
      } else {
        score -= 0.35;
        reasons.add('SMA20 低於 SMA50（短中期空頭）');
      }
      // Golden / Death cross check on recent 3 bars
      if (i >= 1 && snap.sma20[i - 1] != null && snap.sma50[i - 1] != null) {
        if (snap.sma20[i - 1]! <= snap.sma50[i - 1]! && s20 > s50) {
          score += 0.25;
          reasons.add('剛出現黃金交叉');
        } else if (snap.sma20[i - 1]! >= snap.sma50[i - 1]! && s20 < s50) {
          score -= 0.25;
          reasons.add('剛出現死亡交叉');
        }
      }
    }

    if (s200 != null) {
      score += close > s200 ? 0.3 : -0.3;
      reasons.add(close > s200 ? '處於 200 日牛熊線之上' : '處於 200 日牛熊線之下');
    }

    final clamped = score.clamp(-1.0, 1.0);
    final val = s50 != null
        ? '20:${s20.toStringAsFixed(2)} / 50:${s50.toStringAsFixed(2)}'
        : 'SMA20: ${s20.toStringAsFixed(2)}';
    return IndicatorSignal(
      id: IndicatorId.smaCross,
      name: IndicatorId.smaCross.label,
      category: IndicatorCategory.trend,
      score: clamped,
      valueText: val,
      signalLabel: _labelFromScore(clamped),
      rationale: reasons.join('；'),
    );
  }

  IndicatorSignal? _scoreEma(TechnicalIndicatorSnapshot snap, int i) {
    final close = snap.candles[i].close;
    final e12 = snap.ema12[i];
    final e26 = snap.ema26[i];
    final e50 = snap.ema50[i];
    if (e12 == null || e26 == null) return null;

    double score = 0.0;
    score += e12 > e26 ? 0.5 : -0.5;
    score += close > e12 ? 0.3 : -0.3;
    if (e50 != null) {
      score += e26 > e50 ? 0.2 : -0.2;
    }
    final clamped = score.clamp(-1.0, 1.0);
    return IndicatorSignal(
      id: IndicatorId.emaTrend,
      name: IndicatorId.emaTrend.label,
      category: IndicatorCategory.trend,
      score: clamped,
      valueText: 'EMA12:${e12.toStringAsFixed(2)} / 26:${e26.toStringAsFixed(2)}',
      signalLabel: _labelFromScore(clamped),
      rationale: e12 > e26
          ? 'EMA12 處於 EMA26 上方，短期指數均線呈多頭發散。'
          : 'EMA12 跌破 EMA26，短期指數均線趨勢走弱。',
    );
  }

  IndicatorSignal? _scoreHmaWma(TechnicalIndicatorSnapshot snap, int i) {
    final hma = snap.hma20[i];
    final prevHma = i > 0 ? snap.hma20[i - 1] : null;
    final close = snap.candles[i].close;
    if (hma == null || prevHma == null) return null;

    final slopeUp = hma > prevHma;
    final above = close > hma;
    double score = 0.0;
    if (slopeUp && above) {
      score = 0.8;
    } else if (!slopeUp && !above) {
      score = -0.8;
    } else if (slopeUp) {
      score = 0.25;
    } else {
      score = -0.25;
    }

    return IndicatorSignal(
      id: IndicatorId.wmaHma,
      name: IndicatorId.wmaHma.label,
      category: IndicatorCategory.trend,
      score: score,
      valueText: 'HMA20: ${hma.toStringAsFixed(2)}',
      signalLabel: _labelFromScore(score),
      rationale: slopeUp
          ? '低延遲赫爾均線向上拐頭${above ? '且股價企穩其上' : ''}。'
          : '赫爾均線轉向向下${!above ? '且股價受壓其下' : ''}。',
    );
  }

  IndicatorSignal? _scoreMacd(TechnicalIndicatorSnapshot snap, int i) {
    final dif = snap.macd.dif[i];
    final dea = snap.macd.dea[i];
    final hist = snap.macd.histogram[i];
    final prevHist = i > 0 ? snap.macd.histogram[i - 1] : null;
    if (dif == null || dea == null || hist == null) return null;

    double score = 0.0;
    final reasons = <String>[];
    if (dif > dea) {
      score += 0.45;
      reasons.add('DIF 處於 DEA 上方');
    } else {
      score -= 0.45;
      reasons.add('DIF 處於 DEA 下方');
    }
    if (dif > 0 && dea > 0) {
      score += 0.2;
      reasons.add('雙線企穩零軸之上');
    } else if (dif < 0 && dea < 0) {
      score -= 0.2;
      reasons.add('雙線位於零軸下方弱勢區');
    }
    if (prevHist != null) {
      if (prevHist <= 0 && hist > 0) {
        score += 0.35;
        reasons.add('MACD 柱由負轉正（金叉入市訊號）');
      } else if (prevHist >= 0 && hist < 0) {
        score -= 0.35;
        reasons.add('MACD 柱由正轉負（死叉離場訊號）');
      } else if (hist > prevHist) {
        score += 0.15;
        reasons.add('動能柱持續增強');
      } else if (hist < prevHist) {
        score -= 0.15;
        reasons.add('動能柱收窄轉弱');
      }
    }

    final clamped = score.clamp(-1.0, 1.0);
    return IndicatorSignal(
      id: IndicatorId.macd,
      name: IndicatorId.macd.label,
      category: IndicatorCategory.trend,
      score: clamped,
      valueText: 'DIF:${dif.toStringAsFixed(2)} Hist:${hist.toStringAsFixed(2)}',
      signalLabel: _labelFromScore(clamped),
      rationale: reasons.join('；'),
    );
  }

  IndicatorSignal? _scoreAdx(TechnicalIndicatorSnapshot snap, int i) {
    final adx = snap.adx.adx[i];
    final pDi = snap.adx.plusDi[i];
    final mDi = snap.adx.minusDi[i];
    if (adx == null || pDi == null || mDi == null) return null;

    final dir = pDi >= mDi ? 1.0 : -1.0;
    double strength = 0.2;
    if (adx >= 40) {
      strength = 0.95;
    } else if (adx >= 25) {
      strength = 0.7;
    } else if (adx >= 20) {
      strength = 0.35;
    }
    final score = (dir * strength).clamp(-1.0, 1.0);
    final desc = adx >= 25
        ? (dir > 0
            ? 'ADX=${adx.toStringAsFixed(1)} 強上升趨勢（+DI > -DI）。'
            : 'ADX=${adx.toStringAsFixed(1)} 強下跌趨勢（-DI > +DI）。')
        : 'ADX=${adx.toStringAsFixed(1)} 偏低，趨勢不明顯屬震盪整理。';

    return IndicatorSignal(
      id: IndicatorId.adxDmi,
      name: IndicatorId.adxDmi.label,
      category: IndicatorCategory.trend,
      score: score,
      valueText: 'ADX:${adx.toStringAsFixed(1)} +DI:${pDi.toStringAsFixed(1)}',
      signalLabel: _labelFromScore(score),
      rationale: desc,
    );
  }

  IndicatorSignal? _scoreSar(TechnicalIndicatorSnapshot snap, int i) {
    final sar = snap.sar.sar[i];
    if (sar == null) return null;
    final up = snap.sar.isUpTrend[i];
    final prevUp = i > 0 ? snap.sar.isUpTrend[i - 1] : up;
    double score = up ? 0.65 : -0.65;
    String reason = up ? 'SAR 點位於 K 線下方，維持升勢保護。' : 'SAR 點位於 K 線上方，空頭壓制中。';
    if (up && !prevUp) {
      score = 0.95;
      reason = 'Parabolic SAR 剛翻轉至 K 線下方，觸發轉強入市點！';
    } else if (!up && prevUp) {
      score = -0.95;
      reason = 'Parabolic SAR 剛翻轉至 K 線上方，觸發追蹤止蝕出市點！';
    }
    return IndicatorSignal(
      id: IndicatorId.parabolicSar,
      name: IndicatorId.parabolicSar.label,
      category: IndicatorCategory.trend,
      score: score,
      valueText: 'SAR: ${sar.toStringAsFixed(2)}',
      signalLabel: _labelFromScore(score),
      rationale: reason,
    );
  }

  IndicatorSignal? _scoreIchimoku(TechnicalIndicatorSnapshot snap, int i) {
    final tenkan = snap.ichimoku.tenkan[i];
    final kijun = snap.ichimoku.kijun[i];
    final spanA = snap.ichimoku.senkouA[i];
    final spanB = snap.ichimoku.senkouB[i];
    if (tenkan == null || kijun == null) return null;

    final close = snap.candles[i].close;
    double score = 0.0;
    final reasons = <String>[];
    if (tenkan > kijun) {
      score += 0.35;
      reasons.add('轉換線高於基準線');
    } else {
      score -= 0.35;
      reasons.add('轉換線低於基準線');
    }
    if (spanA != null && spanB != null) {
      final cloudTop = math.max(spanA, spanB);
      final cloudBottom = math.min(spanA, spanB);
      if (close > cloudTop) {
        score += 0.5;
        reasons.add('股價穩企雲層之上（多頭雲）');
      } else if (close < cloudBottom) {
        score -= 0.5;
        reasons.add('股價受壓於雲層之下');
      } else {
        reasons.add('股價處於雲層內觀望區');
      }
    }
    final clamped = score.clamp(-1.0, 1.0);
    return IndicatorSignal(
      id: IndicatorId.ichimoku,
      name: IndicatorId.ichimoku.label,
      category: IndicatorCategory.trend,
      score: clamped,
      valueText: '轉:${tenkan.toStringAsFixed(2)} 基:${kijun.toStringAsFixed(2)}',
      signalLabel: _labelFromScore(clamped),
      rationale: reasons.join('；'),
    );
  }

  IndicatorSignal? _scoreSuperTrend(TechnicalIndicatorSnapshot snap, int i) {
    final line = snap.superTrend.line[i];
    if (line == null) return null;
    final up = snap.superTrend.isUpTrend[i];
    final prevUp = i > 0 ? snap.superTrend.isUpTrend[i - 1] : up;
    double score = up ? 0.75 : -0.75;
    String reason = up
        ? 'SuperTrend 呈多頭通道，支撐位約 ${line.toStringAsFixed(2)}。'
        : 'SuperTrend 呈空頭通道，阻力位約 ${line.toStringAsFixed(2)}。';
    if (up && !prevUp) {
      score = 1.0;
      reason = 'SuperTrend 剛由空翻多，發出強烈趨勢入市訊號！';
    } else if (!up && prevUp) {
      score = -1.0;
      reason = 'SuperTrend 剛由多翻空，發出趨勢離場訊號！';
    }
    return IndicatorSignal(
      id: IndicatorId.superTrend,
      name: IndicatorId.superTrend.label,
      category: IndicatorCategory.trend,
      score: score,
      valueText: '${up ? "多頭" : "空頭"} ${line.toStringAsFixed(2)}',
      signalLabel: _labelFromScore(score),
      rationale: reason,
    );
  }

  IndicatorSignal? _scoreRsi(TechnicalIndicatorSnapshot snap, int i) {
    final r14 = snap.rsi14[i];
    if (r14 == null) return null;
    double score = 0.0;
    String reason;

    if (r14 <= 25) {
      score = 0.9;
      reason = 'RSI(14)=${r14.toStringAsFixed(1)} 嚴重超賣，技術反彈機會極高。';
    } else if (r14 <= 35) {
      score = 0.6;
      reason = 'RSI(14)=${r14.toStringAsFixed(1)} 接近超賣區，具備逢低分批佈局價值。';
    } else if (r14 >= 78) {
      score = -0.9;
      reason = 'RSI(14)=${r14.toStringAsFixed(1)} 嚴重超買，短線回調獲利壓力大。';
    } else if (r14 >= 68) {
      score = -0.55;
      reason = 'RSI(14)=${r14.toStringAsFixed(1)} 進入超買區，留意分批止賺。';
    } else if (r14 > 52) {
      score = 0.25;
      reason = 'RSI(14)=${r14.toStringAsFixed(1)} 處於多方強勢區間。';
    } else if (r14 < 48) {
      score = -0.25;
      reason = 'RSI(14)=${r14.toStringAsFixed(1)} 處於空方偏弱區間。';
    } else {
      reason = 'RSI(14)=${r14.toStringAsFixed(1)} 處於 50 中軸附近，動能平衡。';
    }

    // Simple 12-bar bullish/bearish RSI divergence check
    if (i >= 14 && snap.rsi14[i - 10] != null) {
      final pNow = snap.candles[i].close;
      final pPrev = snap.candles[i - 10].close;
      final rPrev = snap.rsi14[i - 10]!;
      if (pNow < pPrev * 0.98 && r14 > rPrev + 4.0 && r14 < 45) {
        score = (score + 0.35).clamp(-1.0, 1.0);
        reason = '$reason 並出現 RSI 底背馳訊號！';
      } else if (pNow > pPrev * 1.02 && r14 < rPrev - 4.0 && r14 > 58) {
        score = (score - 0.35).clamp(-1.0, 1.0);
        reason = '$reason 並出現 RSI 頂背馳警號！';
      }
    }

    return IndicatorSignal(
      id: IndicatorId.rsi,
      name: IndicatorId.rsi.label,
      category: IndicatorCategory.momentum,
      score: score,
      valueText: 'RSI(14): ${r14.toStringAsFixed(1)}',
      signalLabel: _labelFromScore(score),
      rationale: reason,
    );
  }

  IndicatorSignal? _scoreKdj(TechnicalIndicatorSnapshot snap, int i) {
    final k = snap.kdj.k[i];
    final d = snap.kdj.d[i];
    final j = snap.kdj.j[i];
    if (k == null || d == null || j == null) return null;

    double score = 0.0;
    final reasons = <String>[];
    if (j < 15 || (k < 25 && d < 25)) {
      score += 0.55;
      reasons.add('KDJ 進入低位超賣區');
    } else if (j > 85 || (k > 78 && d > 78)) {
      score -= 0.55;
      reasons.add('KDJ 進入高位超買區');
    }

    final prevK = i > 0 ? snap.kdj.k[i - 1] : null;
    final prevD = i > 0 ? snap.kdj.d[i - 1] : null;
    if (prevK != null && prevD != null) {
      if (prevK <= prevD && k > d) {
        score += 0.45;
        reasons.add('K 線向上突破 D 線（KDJ 金叉）');
      } else if (prevK >= prevD && k < d) {
        score -= 0.45;
        reasons.add('K 線向下跌破 D 線（KDJ 死叉）');
      } else {
        score += k > d ? 0.2 : -0.2;
        reasons.add(k > d ? 'K 線維持在 D 線上方' : 'K 線受壓於 D 線下方');
      }
    }

    final clamped = score.clamp(-1.0, 1.0);
    return IndicatorSignal(
      id: IndicatorId.kdj,
      name: IndicatorId.kdj.label,
      category: IndicatorCategory.momentum,
      score: clamped,
      valueText: 'K:${k.toStringAsFixed(1)} D:${d.toStringAsFixed(1)} J:${j.toStringAsFixed(1)}',
      signalLabel: _labelFromScore(clamped),
      rationale: reasons.join('；'),
    );
  }

  IndicatorSignal? _scoreWilliamsR(TechnicalIndicatorSnapshot snap, int i) {
    final wr = snap.williamsR[i];
    if (wr == null) return null;
    double score = 0.0;
    String reason;
    if (wr <= -80) {
      score = 0.7;
      reason = 'Williams %R 跌破 -80 超賣區，隨時出現短線反抽。';
    } else if (wr >= -20) {
      score = -0.7;
      reason = 'Williams %R 高於 -20 超買區，短線提防回吐。';
    } else if (wr > -50) {
      score = 0.2;
      reason = '位於 -50 上方偏強區域。';
    } else {
      score = -0.2;
      reason = '位於 -50 下方偏弱區域。';
    }
    return IndicatorSignal(
      id: IndicatorId.williamsR,
      name: IndicatorId.williamsR.label,
      category: IndicatorCategory.momentum,
      score: score,
      valueText: '%R: ${wr.toStringAsFixed(1)}',
      signalLabel: _labelFromScore(score),
      rationale: reason,
    );
  }

  IndicatorSignal? _scoreCci(TechnicalIndicatorSnapshot snap, int i) {
    final cci = snap.cci[i];
    if (cci == null) return null;
    double score = 0.0;
    String reason;
    if (cci < -150) {
      score = 0.75;
      reason = 'CCI 跌破 -150 極端超賣，具備均值回歸反彈機會。';
    } else if (cci < -100) {
      score = 0.45;
      reason = 'CCI 處於 -100 下方超賣區。';
    } else if (cci > 150) {
      score = -0.65;
      reason = 'CCI 突破 +150 過度延伸，留意高位派發。';
    } else if (cci > 100) {
      score = 0.35;
      reason = 'CCI 突破 +100 進入強勢順勢上漲區。';
    } else {
      score = (cci / 250.0).clamp(-0.3, 0.3);
      reason = 'CCI 處於 ±100 正常波動區間內。';
    }
    return IndicatorSignal(
      id: IndicatorId.cci,
      name: IndicatorId.cci.label,
      category: IndicatorCategory.momentum,
      score: score,
      valueText: 'CCI(20): ${cci.toStringAsFixed(1)}',
      signalLabel: _labelFromScore(score),
      rationale: reason,
    );
  }

  IndicatorSignal? _scoreRoc(TechnicalIndicatorSnapshot snap, int i) {
    final roc = snap.roc[i];
    if (roc == null) return null;
    final score = (roc / 10.0).clamp(-0.85, 0.85);
    return IndicatorSignal(
      id: IndicatorId.roc,
      name: IndicatorId.roc.label,
      category: IndicatorCategory.momentum,
      score: score,
      valueText: 'ROC(12): ${roc >= 0 ? "+" : ""}${roc.toStringAsFixed(2)}%',
      signalLabel: _labelFromScore(score),
      rationale: roc >= 0
          ? '12 日價格動能為正，上漲速率持續。'
          : '12 日價格動能為負，下跌壓力尚未消退。',
    );
  }

  IndicatorSignal? _scoreAo(TechnicalIndicatorSnapshot snap, int i) {
    final ao = snap.ao[i];
    final prevAo = i > 0 ? snap.ao[i - 1] : null;
    if (ao == null) return null;
    double score = ao >= 0 ? 0.35 : -0.35;
    if (prevAo != null) {
      if (prevAo <= 0 && ao > 0) {
        score = 0.85;
      } else if (prevAo >= 0 && ao < 0) {
        score = -0.85;
      } else if (ao > prevAo) {
        score = (score + 0.2).clamp(-1.0, 1.0);
      } else {
        score = (score - 0.2).clamp(-1.0, 1.0);
      }
    }
    return IndicatorSignal(
      id: IndicatorId.awesomeOscillator,
      name: IndicatorId.awesomeOscillator.label,
      category: IndicatorCategory.momentum,
      score: score,
      valueText: 'AO: ${ao.toStringAsFixed(2)}',
      signalLabel: _labelFromScore(score),
      rationale: ao >= 0
          ? 'AO 動量震盪位於零軸之上，多方動能佔優。'
          : 'AO 動量震盪位於零軸之下，空方動能佔優。',
    );
  }

  IndicatorSignal? _scoreMfi(TechnicalIndicatorSnapshot snap, int i) {
    final mfi = snap.mfi[i];
    if (mfi == null) return null;
    double score = 0.0;
    String reason;
    if (mfi <= 20) {
      score = 0.85;
      reason = 'MFI=${mfi.toStringAsFixed(1)} 資金流量超賣，低位有承接吸籌跡象。';
    } else if (mfi >= 80) {
      score = -0.85;
      reason = 'MFI=${mfi.toStringAsFixed(1)} 資金過熱超買，慎防高位獲利派發。';
    } else if (mfi > 55) {
      score = 0.25;
      reason = 'MFI 顯示量價資金溫和淨流入。';
    } else if (mfi < 45) {
      score = -0.25;
      reason = 'MFI 顯示量價資金持續流出。';
    } else {
      reason = 'MFI 資金流量中性。';
    }
    return IndicatorSignal(
      id: IndicatorId.mfi,
      name: IndicatorId.mfi.label,
      category: IndicatorCategory.momentum,
      score: score,
      valueText: 'MFI(14): ${mfi.toStringAsFixed(1)}',
      signalLabel: _labelFromScore(score),
      rationale: reason,
    );
  }

  IndicatorSignal? _scoreBollinger(TechnicalIndicatorSnapshot snap, int i) {
    final pb = snap.bollinger.percentB[i];
    final upper = snap.bollinger.upper[i];
    final lower = snap.bollinger.lower[i];
    if (pb == null || upper == null || lower == null) return null;

    double score = 0.0;
    String reason;
    if (pb <= 0.05) {
      score = 0.8;
      reason = '股價觸及或跌破布林帶下軌（%B=${pb.toStringAsFixed(2)}），超跌支撐反彈機會高。';
    } else if (pb >= 0.95) {
      score = -0.75;
      reason = '股價觸及布林帶上軌（%B=${pb.toStringAsFixed(2)}），短線面臨阻力回調風險。';
    } else if (pb > 0.55) {
      score = 0.25;
      reason = '股價沿布林中軌上方強勢運行。';
    } else if (pb < 0.45) {
      score = -0.25;
      reason = '股價位於布林中軌下方偏弱運行。';
    } else {
      reason = '股價貼近布林中軌整固。';
    }
    return IndicatorSignal(
      id: IndicatorId.bollingerBands,
      name: IndicatorId.bollingerBands.label,
      category: IndicatorCategory.volatility,
      score: score,
      valueText: '%B:${(pb * 100).toStringAsFixed(0)}% [${lower.toStringAsFixed(1)}–${upper.toStringAsFixed(1)}]',
      signalLabel: _labelFromScore(score),
      rationale: reason,
    );
  }

  IndicatorSignal? _scoreAtr(TechnicalIndicatorSnapshot snap, int i) {
    final atr = snap.atr14[i];
    if (atr == null) return null;
    final close = snap.candles[i].close;
    final atrPct = close > 0 ? (atr / close) * 100.0 : 0.0;
    final prevClose = i > 0 ? snap.candles[i - 1].close : close;
    final moveInAtr = atr > 0 ? (close - prevClose) / atr : 0.0;

    double score = 0.0;
    String reason;
    if (moveInAtr >= 1.0) {
      score = 0.65;
      reason = '單日向上突破逾 1 倍 ATR（ATR%=${atrPct.toStringAsFixed(2)}%），上升爆發力強。';
    } else if (moveInAtr <= -1.0) {
      score = -0.65;
      reason = '單日急挫逾 1 倍 ATR（ATR%=${atrPct.toStringAsFixed(2)}%），短線風險加劇。';
    } else {
      reason = 'ATR(14)=${atr.toStringAsFixed(2)}（佔股價 ${atrPct.toStringAsFixed(2)}%），波幅平穩，用於動態計算止蝕位。';
    }
    return IndicatorSignal(
      id: IndicatorId.atrVolatility,
      name: IndicatorId.atrVolatility.label,
      category: IndicatorCategory.volatility,
      score: score,
      valueText: 'ATR: ${atr.toStringAsFixed(2)} (${atrPct.toStringAsFixed(1)}%)',
      signalLabel: _labelFromScore(score),
      rationale: reason,
    );
  }

  IndicatorSignal? _scoreKeltner(TechnicalIndicatorSnapshot snap, int i) {
    final ku = snap.keltner.upper[i];
    final kl = snap.keltner.lower[i];
    if (ku == null || kl == null) return null;
    final close = snap.candles[i].close;
    final squeeze = snap.keltner.isSqueeze[i];
    final prevSqueeze = i > 0 ? snap.keltner.isSqueeze[i - 1] : false;
    final ao = snap.ao[i] ?? 0.0;

    double score = 0.0;
    String reason;
    if (prevSqueeze && !squeeze) {
      score = ao >= 0 ? 0.85 : -0.85;
      reason = ao >= 0
          ? 'TTM Squeeze 蓄勢完畢向上爆發，伴隨正動能突破！'
          : 'TTM Squeeze 蓄勢完畢向下破位，留意止蝕離場！';
    } else if (squeeze) {
      score = 0.0;
      reason = '布林帶收縮進肯特納通道（Squeeze 蓄勢中），即將迎來大方向變盤。';
    } else if (close > ku) {
      score = 0.45;
      reason = '股價強勢突破肯特納上軌，進入加速段。';
    } else if (close < kl) {
      score = -0.45;
      reason = '股價跌破肯特納下軌，下跌動能擴大。';
    } else {
      reason = '股價於肯特納通道內部常態運行。';
    }
    return IndicatorSignal(
      id: IndicatorId.keltnerSqueeze,
      name: IndicatorId.keltnerSqueeze.label,
      category: IndicatorCategory.volatility,
      score: score,
      valueText: squeeze ? 'Squeeze 蓄勢中' : '通道正常',
      signalLabel: _labelFromScore(score),
      rationale: reason,
    );
  }

  IndicatorSignal? _scoreDonchian(TechnicalIndicatorSnapshot snap, int i) {
    final up = snap.donchian.upper[i];
    final lo = snap.donchian.lower[i];
    final mid = snap.donchian.middle[i];
    if (up == null || lo == null || mid == null) return null;

    final close = snap.candles[i].close;
    double score = 0.0;
    String reason;
    if (close >= up * 0.995) {
      score = 0.8;
      reason = '收市價逼近或創 20 日新高（海龜突破入市訊號）。';
    } else if (close <= lo * 1.005) {
      score = -0.8;
      reason = '收市價逼近或跌穿 20 日新低（通道破底離場訊號）。';
    } else if (close > mid) {
      score = 0.25;
      reason = '股價位於 20 日唐奇安中軸上方。';
    } else {
      score = -0.25;
      reason = '股價位於 20 日唐奇安中軸下方。';
    }
    return IndicatorSignal(
      id: IndicatorId.donchianChannel,
      name: IndicatorId.donchianChannel.label,
      category: IndicatorCategory.volatility,
      score: score,
      valueText: '${lo.toStringAsFixed(1)} – ${up.toStringAsFixed(1)}',
      signalLabel: _labelFromScore(score),
      rationale: reason,
    );
  }

  IndicatorSignal? _scoreVolumeRatio(TechnicalIndicatorSnapshot snap, int i) {
    final ratio = snap.volume.volumeRatio[i];
    if (ratio == null) return null;
    final c = snap.candles[i];
    final upDay = i > 0 ? c.close >= snap.candles[i - 1].close : c.isBullish;

    double score = 0.0;
    String reason;
    if (ratio >= 1.5 && upDay) {
      score = 0.8;
      reason = '成交量放大至 20 日均量 ${ratio.toStringAsFixed(2)} 倍並配合上升，主力買盤積極。';
    } else if (ratio >= 1.5 && !upDay) {
      score = -0.8;
      reason = '放量下跌（量比 ${ratio.toStringAsFixed(2)}），機構沽壓沉重。';
    } else if (ratio < 0.7 && !upDay) {
      score = 0.2;
      reason = '縮量回調（量比 ${ratio.toStringAsFixed(2)}），拋壓有限屬健康洗盤。';
    } else if (ratio < 0.7 && upDay) {
      score = -0.15;
      reason = '無量反彈（量比 ${ratio.toStringAsFixed(2)}），追高動能不足。';
    } else {
      reason = '成交量平穩（量比 ${ratio.toStringAsFixed(2)}）。';
    }
    return IndicatorSignal(
      id: IndicatorId.volumeRatio,
      name: IndicatorId.volumeRatio.label,
      category: IndicatorCategory.volume,
      score: score,
      valueText: '量比: ${ratio.toStringAsFixed(2)}x',
      signalLabel: _labelFromScore(score),
      rationale: reason,
    );
  }

  IndicatorSignal? _scoreObv(TechnicalIndicatorSnapshot snap, int i) {
    final obvMa = snap.obv.obvMa20[i];
    if (obvMa == null) return null;
    final obvNow = snap.obv.obv[i];
    final obvPrev = i >= 5 ? snap.obv.obv[i - 5] : obvNow;
    double score = 0.0;
    if (obvNow > obvMa && obvNow >= obvPrev) {
      score = 0.75;
    } else if (obvNow < obvMa && obvNow <= obvPrev) {
      score = -0.75;
    } else if (obvNow > obvMa) {
      score = 0.3;
    } else {
      score = -0.3;
    }
    return IndicatorSignal(
      id: IndicatorId.obv,
      name: IndicatorId.obv.label,
      category: IndicatorCategory.volume,
      score: score,
      valueText: obvNow > obvMa ? 'OBV > MA20' : 'OBV < MA20',
      signalLabel: _labelFromScore(score),
      rationale: obvNow > obvMa
          ? '能量潮 OBV 企穩 20 日均線之上，反映資金持續累積。'
          : '能量潮 OBV 跌穿 20 日均線，顯示量能趨勢轉弱。',
    );
  }

  IndicatorSignal? _scoreVwap(TechnicalIndicatorSnapshot snap, int i) {
    final vwap = snap.vwap[i];
    if (vwap == null || vwap <= 0) return null;
    final close = snap.candles[i].close;
    final diffPct = ((close - vwap) / vwap) * 100.0;
    final score = (diffPct / 4.0).clamp(-0.75, 0.75);
    return IndicatorSignal(
      id: IndicatorId.vwap,
      name: IndicatorId.vwap.label,
      category: IndicatorCategory.volume,
      score: score,
      valueText: 'VWAP: ${vwap.toStringAsFixed(2)}',
      signalLabel: _labelFromScore(score),
      rationale: close >= vwap
          ? '股價高於 20 日機構加權成本線（+${diffPct.toStringAsFixed(1)}%），買方佔優。'
          : '股價低於 20 日機構加權成本線（${diffPct.toStringAsFixed(1)}%），上方套牢壓力較大。',
    );
  }

  IndicatorSignal? _scoreCmf(TechnicalIndicatorSnapshot snap, int i) {
    final cmf = snap.cmf[i];
    if (cmf == null) return null;
    final score = (cmf * 3.0).clamp(-0.9, 0.9);
    String reason;
    if (cmf >= 0.15) {
      reason = 'CMF=${cmf.toStringAsFixed(2)} 強勁正向資金流入，吸籌訊號明顯。';
    } else if (cmf <= -0.15) {
      reason = 'CMF=${cmf.toStringAsFixed(2)} 明顯資金淨流出，機構減倉跡象。';
    } else {
      reason = 'CMF=${cmf.toStringAsFixed(2)} 資金進出相對平衡。';
    }
    return IndicatorSignal(
      id: IndicatorId.cmf,
      name: IndicatorId.cmf.label,
      category: IndicatorCategory.volume,
      score: score,
      valueText: 'CMF(20): ${cmf.toStringAsFixed(2)}',
      signalLabel: _labelFromScore(score),
      rationale: reason,
    );
  }

  IndicatorSignal _scorePatterns(List<CandlestickPattern> patterns) {
    if (patterns.isEmpty) {
      return IndicatorSignal(
        id: IndicatorId.candlestickPatterns,
        name: IndicatorId.candlestickPatterns.label,
        category: IndicatorCategory.momentum,
        score: 0.0,
        valueText: '無特殊反轉型態',
        signalLabel: '中性',
        rationale: '最新交易日未出現顯著反轉 K 線組合。',
      );
    }
    final avg =
        patterns.map((p) => p.score).reduce((a, b) => a + b) / patterns.length;
    final clamped = avg.clamp(-1.0, 1.0);
    return IndicatorSignal(
      id: IndicatorId.candlestickPatterns,
      name: IndicatorId.candlestickPatterns.label,
      category: IndicatorCategory.momentum,
      score: clamped,
      valueText: patterns.map((p) => p.name).join('、'),
      signalLabel: _labelFromScore(clamped),
      rationale: patterns.map((p) => p.description).join(' '),
    );
  }
}
