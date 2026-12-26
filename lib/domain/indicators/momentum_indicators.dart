import '../models/market_models.dart';
import 'trend_indicators.dart';

class KdjResult {
  const KdjResult({
    required this.k,
    required this.d,
    required this.j,
  });

  final List<double?> k;
  final List<double?> d;
  final List<double?> j;
}

/// Pure Dart implementations of 7 momentum & oscillator indicators.
class MomentumIndicators {
  const MomentumIndicators._();

  /// Wilder's Relative Strength Index (RSI).
  static List<double?> rsi(List<double> closes, {int period = 14}) {
    final n = closes.length;
    final out = List<double?>.filled(n, null);
    if (n <= period) return out;

    double gainSum = 0.0;
    double lossSum = 0.0;
    for (int i = 1; i <= period; i++) {
      final delta = closes[i] - closes[i - 1];
      if (delta >= 0) {
        gainSum += delta;
      } else {
        lossSum += -delta;
      }
    }

    double avgGain = gainSum / period;
    double avgLoss = lossSum / period;
    out[period] = _calcRsi(avgGain, avgLoss);

    for (int i = period + 1; i < n; i++) {
      final delta = closes[i] - closes[i - 1];
      final gain = delta > 0 ? delta : 0.0;
      final loss = delta < 0 ? -delta : 0.0;
      avgGain = ((avgGain * (period - 1)) + gain) / period;
      avgLoss = ((avgLoss * (period - 1)) + loss) / period;
      out[i] = _calcRsi(avgGain, avgLoss);
    }

    return out;
  }

  static double _calcRsi(double avgGain, double avgLoss) {
    if (avgLoss == 0 && avgGain == 0) return 50.0;
    if (avgLoss == 0) return 100.0;
    final rs = avgGain / avgLoss;
    return 100.0 - (100.0 / (1.0 + rs));
  }

  /// Stochastic Oscillator with J-line (KDJ 9, 3, 3 — widely used in HK/Asia markets).
  static KdjResult kdj(
    List<Candle> candles, {
    int period = 9,
    int kSmooth = 3,
    int dSmooth = 3,
  }) {
    final n = candles.length;
    final k = List<double?>.filled(n, null);
    final d = List<double?>.filled(n, null);
    final j = List<double?>.filled(n, null);
    if (n < period) return KdjResult(k: k, d: d, j: j);

    double prevK = 50.0;
    double prevD = 50.0;

    for (int i = period - 1; i < n; i++) {
      double hi = -double.infinity;
      double lo = double.infinity;
      for (int m = i - period + 1; m <= i; m++) {
        if (candles[m].high > hi) hi = candles[m].high;
        if (candles[m].low < lo) lo = candles[m].low;
      }
      final span = hi - lo;
      final rsv = span > 0 ? ((candles[i].close - lo) / span) * 100.0 : 50.0;
      final currK = ((kSmooth - 1) * prevK + rsv) / kSmooth;
      final currD = ((dSmooth - 1) * prevD + currK) / dSmooth;
      final currJ = 3.0 * currK - 2.0 * currD;

      k[i] = currK;
      d[i] = currD;
      j[i] = currJ;
      prevK = currK;
      prevD = currD;
    }

    return KdjResult(k: k, d: d, j: j);
  }

  /// Williams %R (-100 to 0).
  static List<double?> williamsR(List<Candle> candles, {int period = 14}) {
    final n = candles.length;
    final out = List<double?>.filled(n, null);
    if (n < period) return out;

    for (int i = period - 1; i < n; i++) {
      double hi = -double.infinity;
      double lo = double.infinity;
      for (int m = i - period + 1; m <= i; m++) {
        if (candles[m].high > hi) hi = candles[m].high;
        if (candles[m].low < lo) lo = candles[m].low;
      }
      final span = hi - lo;
      out[i] = span > 0 ? ((hi - candles[i].close) / span) * -100.0 : -50.0;
    }
    return out;
  }

  /// Commodity Channel Index (CCI).
  static List<double?> cci(List<Candle> candles, {int period = 20}) {
    final n = candles.length;
    final out = List<double?>.filled(n, null);
    if (n < period) return out;

    final tp = candles.map((c) => c.typicalPrice).toList(growable: false);
    final smaTp = TrendIndicators.sma(tp, period);

    for (int i = period - 1; i < n; i++) {
      final mean = smaTp[i]!;
      double meanDev = 0.0;
      for (int m = i - period + 1; m <= i; m++) {
        meanDev += (tp[m] - mean).abs();
      }
      meanDev /= period;
      out[i] = meanDev > 0 ? (tp[i] - mean) / (0.015 * meanDev) : 0.0;
    }
    return out;
  }

  /// Rate of Change (ROC %).
  static List<double?> roc(List<double> closes, {int period = 12}) {
    final n = closes.length;
    final out = List<double?>.filled(n, null);
    if (n <= period) return out;
    for (int i = period; i < n; i++) {
      final base = closes[i - period];
      out[i] = base > 0 ? ((closes[i] - base) / base) * 100.0 : 0.0;
    }
    return out;
  }

  /// Awesome Oscillator: SMA(median, 5) - SMA(median, 34).
  static List<double?> awesomeOscillator(List<Candle> candles) {
    final n = candles.length;
    final out = List<double?>.filled(n, null);
    if (n < 34) return out;
    final medians = candles.map((c) => c.medianPrice).toList(growable: false);
    final sma5 = TrendIndicators.sma(medians, 5);
    final sma34 = TrendIndicators.sma(medians, 34);
    for (int i = 0; i < n; i++) {
      if (sma5[i] != null && sma34[i] != null) {
        out[i] = sma5[i]! - sma34[i]!;
      }
    }
    return out;
  }

  /// Money Flow Index (volume-weighted RSI, 0–100).
  static List<double?> mfi(List<Candle> candles, {int period = 14}) {
    final n = candles.length;
    final out = List<double?>.filled(n, null);
    if (n <= period) return out;

    final posFlow = List<double>.filled(n, 0.0);
    final negFlow = List<double>.filled(n, 0.0);

    for (int i = 1; i < n; i++) {
      final currTp = candles[i].typicalPrice;
      final prevTp = candles[i - 1].typicalPrice;
      final rawFlow = currTp * candles[i].volume;
      if (currTp > prevTp) {
        posFlow[i] = rawFlow;
      } else if (currTp < prevTp) {
        negFlow[i] = rawFlow;
      }
    }

    for (int i = period; i < n; i++) {
      double pSum = 0.0;
      double nSum = 0.0;
      for (int m = i - period + 1; m <= i; m++) {
        pSum += posFlow[m];
        nSum += negFlow[m];
      }
      if (pSum == 0 && nSum == 0) {
        out[i] = 50.0;
      } else if (nSum == 0) {
        out[i] = 100.0;
      } else {
        final ratio = pSum / nSum;
        out[i] = 100.0 - (100.0 / (1.0 + ratio));
      }
    }
    return out;
  }
}
