import '../models/market_models.dart';
import 'momentum_indicators.dart';
import 'trend_indicators.dart';
import 'volatility_volume_indicators.dart';

/// Full pre-computed matrix of all 23 technical analysis indicators aligned to candles.
class TechnicalIndicatorSnapshot {
  const TechnicalIndicatorSnapshot({
    required this.candles,
    required this.sma5,
    required this.sma10,
    required this.sma20,
    required this.sma50,
    required this.sma100,
    required this.sma200,
    required this.ema12,
    required this.ema26,
    required this.ema50,
    required this.ema200,
    required this.wma20,
    required this.hma20,
    required this.macd,
    required this.adx,
    required this.sar,
    required this.ichimoku,
    required this.superTrend,
    required this.rsi6,
    required this.rsi14,
    required this.kdj,
    required this.williamsR,
    required this.cci,
    required this.roc,
    required this.ao,
    required this.mfi,
    required this.bollinger,
    required this.atr14,
    required this.keltner,
    required this.donchian,
    required this.volume,
    required this.obv,
    required this.vwap,
    required this.cmf,
  });

  final List<Candle> candles;
  final List<double?> sma5;
  final List<double?> sma10;
  final List<double?> sma20;
  final List<double?> sma50;
  final List<double?> sma100;
  final List<double?> sma200;
  final List<double?> ema12;
  final List<double?> ema26;
  final List<double?> ema50;
  final List<double?> ema200;
  final List<double?> wma20;
  final List<double?> hma20;
  final MacdResult macd;
  final AdxResult adx;
  final ParabolicSarResult sar;
  final IchimokuResult ichimoku;
  final SuperTrendResult superTrend;
  final List<double?> rsi6;
  final List<double?> rsi14;
  final KdjResult kdj;
  final List<double?> williamsR;
  final List<double?> cci;
  final List<double?> roc;
  final List<double?> ao;
  final List<double?> mfi;
  final BollingerResult bollinger;
  final List<double?> atr14;
  final KeltnerResult keltner;
  final DonchianResult donchian;
  final VolumeResult volume;
  final ObvResult obv;
  final List<double?> vwap;
  final List<double?> cmf;
}

class TechnicalAnalysisEngine {
  const TechnicalAnalysisEngine();

  TechnicalIndicatorSnapshot compute(List<Candle> candles) {
    final closes = candles.map((c) => c.close).toList(growable: false);
    final bollinger = VolatilityVolumeIndicators.bollingerBands(closes);

    return TechnicalIndicatorSnapshot(
      candles: candles,
      sma5: TrendIndicators.sma(closes, 5),
      sma10: TrendIndicators.sma(closes, 10),
      sma20: TrendIndicators.sma(closes, 20),
      sma50: TrendIndicators.sma(closes, 50),
      sma100: TrendIndicators.sma(closes, 100),
      sma200: TrendIndicators.sma(closes, 200),
      ema12: TrendIndicators.ema(closes, 12),
      ema26: TrendIndicators.ema(closes, 26),
      ema50: TrendIndicators.ema(closes, 50),
      ema200: TrendIndicators.ema(closes, 200),
      wma20: TrendIndicators.wma(closes, 20),
      hma20: TrendIndicators.hma(closes, 20),
      macd: TrendIndicators.macd(closes),
      adx: TrendIndicators.adxDmi(candles),
      sar: TrendIndicators.parabolicSar(candles),
      ichimoku: TrendIndicators.ichimoku(candles),
      superTrend: TrendIndicators.superTrend(candles),
      rsi6: MomentumIndicators.rsi(closes, period: 6),
      rsi14: MomentumIndicators.rsi(closes, period: 14),
      kdj: MomentumIndicators.kdj(candles),
      williamsR: MomentumIndicators.williamsR(candles),
      cci: MomentumIndicators.cci(candles),
      roc: MomentumIndicators.roc(closes),
      ao: MomentumIndicators.awesomeOscillator(candles),
      mfi: MomentumIndicators.mfi(candles),
      bollinger: bollinger,
      atr14: VolatilityVolumeIndicators.atr(candles),
      keltner: VolatilityVolumeIndicators.keltnerChannel(candles, bollinger),
      donchian: VolatilityVolumeIndicators.donchianChannel(candles),
      volume: VolatilityVolumeIndicators.volumeAnalysis(candles),
      obv: VolatilityVolumeIndicators.obv(candles),
      vwap: VolatilityVolumeIndicators.rollingVwap(candles),
      cmf: VolatilityVolumeIndicators.cmf(candles),
    );
  }
}
