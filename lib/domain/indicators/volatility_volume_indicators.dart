import 'dart:math' as math;
import '../models/analysis_models.dart';
import '../models/market_models.dart';
import 'trend_indicators.dart';

class BollingerResult {
  const BollingerResult({
    required this.upper,
    required this.middle,
    required this.lower,
    required this.percentB,
    required this.bandwidth,
  });

  final List<double?> upper;
  final List<double?> middle;
  final List<double?> lower;
  final List<double?> percentB;
  final List<double?> bandwidth;
}

class KeltnerResult {
  const KeltnerResult({
    required this.upper,
    required this.middle,
    required this.lower,
    required this.isSqueeze,
  });

  final List<double?> upper;
  final List<double?> middle;
  final List<double?> lower;
  final List<bool> isSqueeze;
}

class DonchianResult {
  const DonchianResult({
    required this.upper,
    required this.middle,
    required this.lower,
  });

  final List<double?> upper;
  final List<double?> middle;
  final List<double?> lower;
}

class VolumeResult {
  const VolumeResult({
    required this.volMa5,
    required this.volMa20,
    required this.volumeRatio,
  });

  final List<double?> volMa5;
  final List<double?> volMa20;
  final List<double?> volumeRatio;
}

class ObvResult {
  const ObvResult({
    required this.obv,
    required this.obvMa20,
  });

  final List<double> obv;
  final List<double?> obvMa20;
}

/// Volatility, channel, volume indicators, and candlestick pattern detection.
class VolatilityVolumeIndicators {
  const VolatilityVolumeIndicators._();

  static BollingerResult bollingerBands(
    List<double> closes, {
    int period = 20,
    double stdDevMult = 2.0,
  }) {
    final n = closes.length;
    final middle = TrendIndicators.sma(closes, period);
    final upper = List<double?>.filled(n, null);
    final lower = List<double?>.filled(n, null);
    final percentB = List<double?>.filled(n, null);
    final bandwidth = List<double?>.filled(n, null);

    for (int i = period - 1; i < n; i++) {
      final mean = middle[i]!;
      double sumSq = 0.0;
      for (int m = i - period + 1; m <= i; m++) {
        final d = closes[m] - mean;
        sumSq += d * d;
      }
      final std = math.sqrt(sumSq / period);
      final up = mean + stdDevMult * std;
      final lo = mean - stdDevMult * std;
      upper[i] = up;
      lower[i] = lo;
      final span = up - lo;
      percentB[i] = span > 0 ? (closes[i] - lo) / span : 0.5;
      bandwidth[i] = mean > 0 ? (span / mean) * 100.0 : 0.0;
    }

    return BollingerResult(
      upper: upper,
      middle: middle,
      lower: lower,
      percentB: percentB,
      bandwidth: bandwidth,
    );
  }

  /// Wilder's Average True Range (ATR).
  static List<double?> atr(List<Candle> candles, {int period = 14}) {
    final n = candles.length;
    final out = List<double?>.filled(n, null);
    if (n <= period) return out;

    double trSum = 0.0;
    for (int i = 1; i < n; i++) {
      final curr = candles[i];
      final prev = candles[i - 1];
      final tr = math.max(
        curr.high - curr.low,
        math.max((curr.high - prev.close).abs(), (curr.low - prev.close).abs()),
      );
      if (i <= period) {
        trSum += tr;
        if (i == period) {
          out[i] = trSum / period;
        }
      } else {
        out[i] = ((out[i - 1]! * (period - 1)) + tr) / period;
      }
    }
    return out;
  }

  /// Keltner Channel + TTM Squeeze detection (Bollinger inside Keltner).
  static KeltnerResult keltnerChannel(
    List<Candle> candles,
    BollingerResult bollinger, {
    int emaPeriod = 20,
    int atrPeriod = 14,
    double multiplier = 1.5,
  }) {
    final n = candles.length;
    final closes = candles.map((c) => c.close).toList(growable: false);
    final middle = TrendIndicators.ema(closes, emaPeriod);
    final atrValues = atr(candles, period: atrPeriod);
    final upper = List<double?>.filled(n, null);
    final lower = List<double?>.filled(n, null);
    final isSqueeze = List<bool>.filled(n, false);

    for (int i = 0; i < n; i++) {
      final m = middle[i];
      final a = atrValues[i];
      if (m != null && a != null) {
        final ku = m + multiplier * a;
        final kl = m - multiplier * a;
        upper[i] = ku;
        lower[i] = kl;
        final bu = bollinger.upper[i];
        final bl = bollinger.lower[i];
        if (bu != null && bl != null) {
          isSqueeze[i] = bu < ku && bl > kl;
        }
      }
    }

    return KeltnerResult(
      upper: upper,
      middle: middle,
      lower: lower,
      isSqueeze: isSqueeze,
    );
  }

  static DonchianResult donchianChannel(List<Candle> candles, {int period = 20}) {
    final n = candles.length;
    final upper = List<double?>.filled(n, null);
    final middle = List<double?>.filled(n, null);
    final lower = List<double?>.filled(n, null);
    if (n < period) {
      return DonchianResult(upper: upper, middle: middle, lower: lower);
    }

    for (int i = period - 1; i < n; i++) {
      double hi = -double.infinity;
      double lo = double.infinity;
      for (int m = i - period + 1; m <= i; m++) {
        if (candles[m].high > hi) hi = candles[m].high;
        if (candles[m].low < lo) lo = candles[m].low;
      }
      upper[i] = hi;
      lower[i] = lo;
      middle[i] = (hi + lo) / 2.0;
    }
    return DonchianResult(upper: upper, middle: middle, lower: lower);
  }

  static VolumeResult volumeAnalysis(List<Candle> candles) {
    final vols = candles.map((c) => c.volume).toList(growable: false);
    final ma5 = TrendIndicators.sma(vols, 5);
    final ma20 = TrendIndicators.sma(vols, 20);
    final ratio = List<double?>.filled(candles.length, null);
    for (int i = 0; i < candles.length; i++) {
      final avg = ma20[i];
      if (avg != null && avg > 0) {
        ratio[i] = vols[i] / avg;
      }
    }
    return VolumeResult(volMa5: ma5, volMa20: ma20, volumeRatio: ratio);
  }

  static ObvResult obv(List<Candle> candles) {
    final n = candles.length;
    final obvSeries = List<double>.filled(n, 0.0);
    for (int i = 1; i < n; i++) {
      if (candles[i].close > candles[i - 1].close) {
        obvSeries[i] = obvSeries[i - 1] + candles[i].volume;
      } else if (candles[i].close < candles[i - 1].close) {
        obvSeries[i] = obvSeries[i - 1] - candles[i].volume;
      } else {
        obvSeries[i] = obvSeries[i - 1];
      }
    }
    final obvMa20 = TrendIndicators.sma(obvSeries, 20);
    return ObvResult(obv: obvSeries, obvMa20: obvMa20);
  }

  /// Rolling 20-bar VWAP (anchored institutional cost basis).
  static List<double?> rollingVwap(List<Candle> candles, {int period = 20}) {
    final n = candles.length;
    final out = List<double?>.filled(n, null);
    if (n == 0) return out;
    for (int i = 0; i < n; i++) {
      final start = math.max(0, i - period + 1);
      double pvSum = 0.0;
      double vSum = 0.0;
      for (int m = start; m <= i; m++) {
        pvSum += candles[m].typicalPrice * candles[m].volume;
        vSum += candles[m].volume;
      }
      out[i] = vSum > 0 ? pvSum / vSum : candles[i].close;
    }
    return out;
  }

  /// Chaikin Money Flow (CMF, -1 to +1).
  static List<double?> cmf(List<Candle> candles, {int period = 20}) {
    final n = candles.length;
    final out = List<double?>.filled(n, null);
    if (n < period) return out;

    final mfv = List<double>.filled(n, 0.0);
    for (int i = 0; i < n; i++) {
      final c = candles[i];
      final span = c.high - c.low;
      if (span > 0) {
        final mfm = ((c.close - c.low) - (c.high - c.close)) / span;
        mfv[i] = mfm * c.volume;
      }
    }

    for (int i = period - 1; i < n; i++) {
      double mfvSum = 0.0;
      double volSum = 0.0;
      for (int m = i - period + 1; m <= i; m++) {
        mfvSum += mfv[m];
        volSum += candles[m].volume;
      }
      out[i] = volSum > 0 ? (mfvSum / volSum).clamp(-1.0, 1.0) : 0.0;
    }
    return out;
  }
}

/// Recognizes high-conviction Japanese candlestick reversal patterns.
class CandlestickPatternDetector {
  const CandlestickPatternDetector._();

  static List<CandlestickPattern> detectAt(List<Candle> candles, int index) {
    final patterns = <CandlestickPattern>[];
    if (index < 2 || index >= candles.length) return patterns;

    final c0 = candles[index];
    final c1 = candles[index - 1];
    final c2 = candles[index - 2];

    final range0 = c0.fullRange;
    final body0 = c0.bodySize;
    final upperShadow = c0.high - math.max(c0.open, c0.close);
    final lowerShadow = math.min(c0.open, c0.close) - c0.low;

    // 1. Doji (indecision)
    if (range0 > 0 && body0 / range0 < 0.12) {
      patterns.add(const CandlestickPattern(
        name: '十字星 (Doji)',
        score: 0.0,
        description: '多空力量短線僵持，留意下一交易日方向突破。',
      ));
    }

    // 2. Hammer (bullish reversal after short pullback)
    if (range0 > 0 &&
        lowerShadow >= body0 * 2.0 &&
        upperShadow <= body0 * 0.5 &&
        c0.close < c2.close) {
      patterns.add(const CandlestickPattern(
        name: '錘子線 (Hammer)',
        score: 0.75,
        description: '長下影線顯示低位承接力強，有機會觸底反彈。',
      ));
    }

    // 3. Shooting Star (bearish reversal after short rally)
    if (range0 > 0 &&
        upperShadow >= body0 * 2.0 &&
        lowerShadow <= body0 * 0.5 &&
        c0.close > c2.close) {
      patterns.add(const CandlestickPattern(
        name: '射擊之星 (Shooting Star)',
        score: -0.75,
        description: '高位長上影線遇沽壓回落，短線見頂風險升溫。',
      ));
    }

    // 4. Bullish Engulfing
    if (!c1.isBullish &&
        c0.isBullish &&
        c0.open <= c1.close &&
        c0.close >= c1.open &&
        body0 > c1.bodySize * 1.1) {
      patterns.add(const CandlestickPattern(
        name: '陽吞噬 (Bullish Engulfing)',
        score: 0.9,
        description: '大陽燭完全覆蓋前日陰燭，買盤強勢反攻。',
      ));
    }

    // 5. Bearish Engulfing
    if (c1.isBullish &&
        !c0.isBullish &&
        c0.open >= c1.close &&
        c0.close <= c1.open &&
        body0 > c1.bodySize * 1.1) {
      patterns.add(const CandlestickPattern(
        name: '陰吞噬 (Bearish Engulfing)',
        score: -0.9,
        description: '大陰燭完全吞噬前日陽燭，短線派發沽壓明顯。',
      ));
    }

    // 6. Morning Star (3-bar bullish reversal)
    if (!c2.isBullish &&
        c2.bodySize > c2.fullRange * 0.45 &&
        c1.bodySize < c2.bodySize * 0.4 &&
        c0.isBullish &&
        c0.close > (c2.open + c2.close) / 2.0) {
      patterns.add(const CandlestickPattern(
        name: '晨星 (Morning Star)',
        score: 0.85,
        description: '三燭反轉見底結構，買方重新奪回主導權。',
      ));
    }

    // 7. Evening Star (3-bar bearish reversal)
    if (c2.isBullish &&
        c2.bodySize > c2.fullRange * 0.45 &&
        c1.bodySize < c2.bodySize * 0.4 &&
        !c0.isBullish &&
        c0.close < (c2.open + c2.close) / 2.0) {
      patterns.add(const CandlestickPattern(
        name: '暮星 (Evening Star)',
        score: -0.85,
        description: '三燭高位轉弱形態，留意獲利回吐或轉跌。',
      ));
    }

    return patterns;
  }
}
