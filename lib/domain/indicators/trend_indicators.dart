import 'dart:math' as math;
import '../models/market_models.dart';

class MacdResult {
  const MacdResult({
    required this.dif,
    required this.dea,
    required this.histogram,
  });

  final List<double?> dif;
  final List<double?> dea;
  final List<double?> histogram;
}

class AdxResult {
  const AdxResult({
    required this.adx,
    required this.plusDi,
    required this.minusDi,
  });

  final List<double?> adx;
  final List<double?> plusDi;
  final List<double?> minusDi;
}

class ParabolicSarResult {
  const ParabolicSarResult({
    required this.sar,
    required this.isUpTrend,
  });

  final List<double?> sar;
  final List<bool> isUpTrend;
}

class IchimokuResult {
  const IchimokuResult({
    required this.tenkan,
    required this.kijun,
    required this.senkouA,
    required this.senkouB,
    required this.chikou,
  });

  final List<double?> tenkan;
  final List<double?> kijun;
  final List<double?> senkouA;
  final List<double?> senkouB;
  final List<double?> chikou;
}

class SuperTrendResult {
  const SuperTrendResult({
    required this.line,
    required this.isUpTrend,
  });

  final List<double?> line;
  final List<bool> isUpTrend;
}

/// Pure Dart implementations of 8 trend technical analysis indicators.
class TrendIndicators {
  const TrendIndicators._();

  static List<double?> sma(List<double> values, int period) {
    final n = values.length;
    final out = List<double?>.filled(n, null);
    if (period <= 0 || n < period) return out;
    double sum = 0.0;
    for (int i = 0; i < n; i++) {
      sum += values[i];
      if (i >= period) {
        sum -= values[i - period];
      }
      if (i >= period - 1) {
        out[i] = sum / period;
      }
    }
    return out;
  }

  static List<double?> ema(List<double> values, int period) {
    final n = values.length;
    final out = List<double?>.filled(n, null);
    if (period <= 0 || n < period) return out;
    double sum = 0.0;
    for (int i = 0; i < period; i++) {
      sum += values[i];
    }
    double prev = sum / period;
    out[period - 1] = prev;
    final k = 2.0 / (period + 1);
    for (int i = period; i < n; i++) {
      prev = (values[i] - prev) * k + prev;
      out[i] = prev;
    }
    return out;
  }

  static List<double?> wma(List<double> values, int period) {
    final n = values.length;
    final out = List<double?>.filled(n, null);
    if (period <= 0 || n < period) return out;
    final denom = period * (period + 1) / 2.0;
    for (int i = period - 1; i < n; i++) {
      double weighted = 0.0;
      for (int j = 0; j < period; j++) {
        weighted += values[i - period + 1 + j] * (j + 1);
      }
      out[i] = weighted / denom;
    }
    return out;
  }

  /// Hull Moving Average: WMA(2 * WMA(n/2) - WMA(n), sqrt(n)).
  static List<double?> hma(List<double> values, int period) {
    final n = values.length;
    final out = List<double?>.filled(n, null);
    if (period < 2 || n < period) return out;
    final halfPeriod = math.max(1, period ~/ 2);
    final sqrtPeriod = math.max(1, math.sqrt(period).round());
    final wmaHalf = wma(values, halfPeriod);
    final wmaFull = wma(values, period);

    final diffValues = <double>[];
    final validIndices = <int>[];
    for (int i = 0; i < n; i++) {
      final h = wmaHalf[i];
      final f = wmaFull[i];
      if (h != null && f != null) {
        diffValues.add(2.0 * h - f);
        validIndices.add(i);
      }
    }
    final hmaCompact = wma(diffValues, sqrtPeriod);
    for (int j = 0; j < hmaCompact.length; j++) {
      out[validIndices[j]] = hmaCompact[j];
    }
    return out;
  }

  static MacdResult macd(
    List<double> closes, {
    int fastPeriod = 12,
    int slowPeriod = 26,
    int signalPeriod = 9,
  }) {
    final n = closes.length;
    final fast = ema(closes, fastPeriod);
    final slow = ema(closes, slowPeriod);
    final dif = List<double?>.filled(n, null);
    final dea = List<double?>.filled(n, null);
    final hist = List<double?>.filled(n, null);

    final validDif = <double>[];
    final validIdx = <int>[];
    for (int i = 0; i < n; i++) {
      if (fast[i] != null && slow[i] != null) {
        final v = fast[i]! - slow[i]!;
        dif[i] = v;
        validDif.add(v);
        validIdx.add(i);
      }
    }
    final signalSeries = ema(validDif, signalPeriod);
    for (int j = 0; j < signalSeries.length; j++) {
      final s = signalSeries[j];
      final origIdx = validIdx[j];
      if (s != null && dif[origIdx] != null) {
        dea[origIdx] = s;
        hist[origIdx] = dif[origIdx]! - s;
      }
    }
    return MacdResult(dif: dif, dea: dea, histogram: hist);
  }

  /// Wilder's ADX / +DI / -DI.
  static AdxResult adxDmi(List<Candle> candles, {int period = 14}) {
    final n = candles.length;
    final adx = List<double?>.filled(n, null);
    final plusDi = List<double?>.filled(n, null);
    final minusDi = List<double?>.filled(n, null);
    if (n <= period * 2) return AdxResult(adx: adx, plusDi: plusDi, minusDi: minusDi);

    final tr = List<double>.filled(n, 0.0);
    final plusDm = List<double>.filled(n, 0.0);
    final minusDm = List<double>.filled(n, 0.0);

    for (int i = 1; i < n; i++) {
      final curr = candles[i];
      final prev = candles[i - 1];
      tr[i] = math.max(
        curr.high - curr.low,
        math.max((curr.high - prev.close).abs(), (curr.low - prev.close).abs()),
      );
      final upMove = curr.high - prev.high;
      final downMove = prev.low - curr.low;
      plusDm[i] = (upMove > downMove && upMove > 0) ? upMove : 0.0;
      minusDm[i] = (downMove > upMove && downMove > 0) ? downMove : 0.0;
    }

    double smoothTr = 0.0;
    double smoothPlusDm = 0.0;
    double smoothMinusDm = 0.0;
    for (int i = 1; i <= period; i++) {
      smoothTr += tr[i];
      smoothPlusDm += plusDm[i];
      smoothMinusDm += minusDm[i];
    }

    final dxList = List<double?>.filled(n, null);
    for (int i = period; i < n; i++) {
      if (i > period) {
        smoothTr = smoothTr - (smoothTr / period) + tr[i];
        smoothPlusDm = smoothPlusDm - (smoothPlusDm / period) + plusDm[i];
        smoothMinusDm = smoothMinusDm - (smoothMinusDm / period) + minusDm[i];
      }
      final pDi = smoothTr > 0 ? (smoothPlusDm / smoothTr) * 100.0 : 0.0;
      final mDi = smoothTr > 0 ? (smoothMinusDm / smoothTr) * 100.0 : 0.0;
      plusDi[i] = pDi;
      minusDi[i] = mDi;
      final diSum = pDi + mDi;
      dxList[i] = diSum > 0 ? ((pDi - mDi).abs() / diSum) * 100.0 : 0.0;
    }

    double dxSum = 0.0;
    final firstAdxIdx = period * 2 - 1;
    for (int i = period; i <= firstAdxIdx; i++) {
      dxSum += dxList[i] ?? 0.0;
    }
    double prevAdx = dxSum / period;
    adx[firstAdxIdx] = prevAdx;

    for (int i = firstAdxIdx + 1; i < n; i++) {
      prevAdx = ((prevAdx * (period - 1)) + (dxList[i] ?? 0.0)) / period;
      adx[i] = prevAdx;
    }

    return AdxResult(adx: adx, plusDi: plusDi, minusDi: minusDi);
  }

  static ParabolicSarResult parabolicSar(
    List<Candle> candles, {
    double step = 0.02,
    double maxStep = 0.20,
  }) {
    final n = candles.length;
    final sar = List<double?>.filled(n, null);
    final upTrend = List<bool>.filled(n, true);
    if (n < 2) return ParabolicSarResult(sar: sar, isUpTrend: upTrend);

    bool isUp = candles[1].close >= candles[0].close;
    double af = step;
    double ep = isUp ? candles[0].high : candles[0].low;
    double currentSar = isUp ? candles[0].low : candles[0].high;
    sar[0] = currentSar;
    upTrend[0] = isUp;

    for (int i = 1; i < n; i++) {
      final prev = candles[i - 1];
      final curr = candles[i];

      currentSar = currentSar + af * (ep - currentSar);

      if (isUp) {
        currentSar = math.min(currentSar, prev.low);
        if (i >= 2) {
          currentSar = math.min(currentSar, candles[i - 2].low);
        }
        if (curr.low < currentSar) {
          isUp = false;
          currentSar = ep;
          ep = curr.low;
          af = step;
        } else if (curr.high > ep) {
          ep = curr.high;
          af = math.min(af + step, maxStep);
        }
      } else {
        currentSar = math.max(currentSar, prev.high);
        if (i >= 2) {
          currentSar = math.max(currentSar, candles[i - 2].high);
        }
        if (curr.high > currentSar) {
          isUp = true;
          currentSar = ep;
          ep = curr.high;
          af = step;
        } else if (curr.low < ep) {
          ep = curr.low;
          af = math.min(af + step, maxStep);
        }
      }
      sar[i] = currentSar;
      upTrend[i] = isUp;
    }

    return ParabolicSarResult(sar: sar, isUpTrend: upTrend);
  }

  static IchimokuResult ichimoku(
    List<Candle> candles, {
    int tenkanPeriod = 9,
    int kijunPeriod = 26,
    int senkouBPeriod = 52,
    int displacement = 26,
  }) {
    final n = candles.length;
    final tenkan = List<double?>.filled(n, null);
    final kijun = List<double?>.filled(n, null);
    final senkouA = List<double?>.filled(n, null);
    final senkouB = List<double?>.filled(n, null);
    final chikou = List<double?>.filled(n, null);

    double? midpoint(int endIdx, int period) {
      if (endIdx < period - 1) return null;
      double hi = -double.infinity;
      double lo = double.infinity;
      for (int i = endIdx - period + 1; i <= endIdx; i++) {
        if (candles[i].high > hi) hi = candles[i].high;
        if (candles[i].low < lo) lo = candles[i].low;
      }
      return (hi + lo) / 2.0;
    }

    for (int i = 0; i < n; i++) {
      tenkan[i] = midpoint(i, tenkanPeriod);
      kijun[i] = midpoint(i, kijunPeriod);
      if (i - displacement >= 0) {
        final tPrev = tenkan[i - displacement];
        final kPrev = kijun[i - displacement];
        if (tPrev != null && kPrev != null) {
          senkouA[i] = (tPrev + kPrev) / 2.0;
        }
        senkouB[i] = midpoint(i - displacement, senkouBPeriod);
      }
      if (i + displacement < n) {
        chikou[i] = candles[i + displacement].close;
      }
    }

    return IchimokuResult(
      tenkan: tenkan,
      kijun: kijun,
      senkouA: senkouA,
      senkouB: senkouB,
      chikou: chikou,
    );
  }

  /// SuperTrend indicator based on Wilder ATR.
  static SuperTrendResult superTrend(
    List<Candle> candles, {
    int period = 10,
    double multiplier = 3.0,
  }) {
    final n = candles.length;
    final line = List<double?>.filled(n, null);
    final isUpTrend = List<bool>.filled(n, true);
    if (n <= period) return SuperTrendResult(line: line, isUpTrend: isUpTrend);

    // Compute Wilder ATR inline to avoid circular imports.
    final atrValues = List<double?>.filled(n, null);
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
          atrValues[i] = trSum / period;
        }
      } else {
        atrValues[i] = ((atrValues[i - 1]! * (period - 1)) + tr) / period;
      }
    }

    final finalUpper = List<double>.filled(n, 0.0);
    final finalLower = List<double>.filled(n, 0.0);

    for (int i = period; i < n; i++) {
      final hl2 = (candles[i].high + candles[i].low) / 2.0;
      final a = atrValues[i]!;
      final basicUpper = hl2 + multiplier * a;
      final basicLower = hl2 - multiplier * a;

      if (i == period) {
        finalUpper[i] = basicUpper;
        finalLower[i] = basicLower;
        isUpTrend[i] = candles[i].close >= hl2;
        line[i] = isUpTrend[i] ? finalLower[i] : finalUpper[i];
      } else {
        final prevClose = candles[i - 1].close;
        finalUpper[i] = (basicUpper < finalUpper[i - 1] || prevClose > finalUpper[i - 1])
            ? basicUpper
            : finalUpper[i - 1];
        finalLower[i] = (basicLower > finalLower[i - 1] || prevClose < finalLower[i - 1])
            ? basicLower
            : finalLower[i - 1];

        final prevUp = isUpTrend[i - 1];
        if (prevUp && candles[i].close < finalLower[i]) {
          isUpTrend[i] = false;
        } else if (!prevUp && candles[i].close > finalUpper[i]) {
          isUpTrend[i] = true;
        } else {
          isUpTrend[i] = prevUp;
        }
        line[i] = isUpTrend[i] ? finalLower[i] : finalUpper[i];
      }
    }

    return SuperTrendResult(line: line, isUpTrend: isUpTrend);
  }
}
