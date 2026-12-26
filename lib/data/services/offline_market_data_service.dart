import 'dart:math' as math;

import '../../domain/models/market_models.dart';

class _StockSeed {
  const _StockSeed({
    required this.info,
    required this.basePrice,
    required this.dailyVol,
    required this.drift,
    required this.avgVolume,
    required this.cyclePeriod,
    required this.phaseOffset,
  });

  final StockInfo info;
  final double basePrice;
  final double dailyVol;
  final double drift;
  final double avgVolume;
  final double cyclePeriod;
  final double phaseOffset;
}

/// Built-in deterministic HK & US historical market data catalog and fallback
/// generator so technical analysis and backtesting work seamlessly even offline.
class OfflineMarketDataService {
  const OfflineMarketDataService();

  static const List<_StockSeed> _catalogSeeds = [
    _StockSeed(
      info: StockInfo(
        symbol: '0700.HK',
        name: 'Tencent Holdings Ltd.',
        zhName: '騰訊控股',
        market: StockMarket.hk,
        sector: '科技互聯網',
      ),
      basePrice: 365.0,
      dailyVol: 0.021,
      drift: 0.00055,
      avgVolume: 18500000,
      cyclePeriod: 52,
      phaseOffset: 0.4,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: '9988.HK',
        name: 'Alibaba Group Holding',
        zhName: '阿里巴巴-W',
        market: StockMarket.hk,
        sector: '電商雲計算',
      ),
      basePrice: 82.0,
      dailyVol: 0.025,
      drift: 0.00035,
      avgVolume: 46000000,
      cyclePeriod: 44,
      phaseOffset: 1.8,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: '0005.HK',
        name: 'HSBC Holdings plc',
        zhName: '滙豐控股',
        market: StockMarket.hk,
        sector: '銀行金融',
      ),
      basePrice: 66.5,
      dailyVol: 0.013,
      drift: 0.00042,
      avgVolume: 21000000,
      cyclePeriod: 68,
      phaseOffset: 0.9,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: '3690.HK',
        name: 'Meituan',
        zhName: '美團-W',
        market: StockMarket.hk,
        sector: '本地生活科技',
      ),
      basePrice: 128.0,
      dailyVol: 0.031,
      drift: 0.00048,
      avgVolume: 32000000,
      cyclePeriod: 38,
      phaseOffset: 2.5,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: '1299.HK',
        name: 'AIA Group Ltd.',
        zhName: '友邦保險',
        market: StockMarket.hk,
        sector: '保險金融',
      ),
      basePrice: 58.0,
      dailyVol: 0.018,
      drift: 0.00022,
      avgVolume: 27000000,
      cyclePeriod: 56,
      phaseOffset: 3.1,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: '0388.HK',
        name: 'HKEX',
        zhName: '香港交易所',
        market: StockMarket.hk,
        sector: '金融基建',
      ),
      basePrice: 282.0,
      dailyVol: 0.022,
      drift: 0.00045,
      avgVolume: 6800000,
      cyclePeriod: 48,
      phaseOffset: 1.2,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: '2800.HK',
        name: 'Tracker Fund of HK',
        zhName: '盈富基金',
        market: StockMarket.hk,
        sector: '指數 ETF',
      ),
      basePrice: 19.6,
      dailyVol: 0.014,
      drift: 0.00028,
      avgVolume: 145000000,
      cyclePeriod: 60,
      phaseOffset: 0.6,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: 'AAPL',
        name: 'Apple Inc.',
        zhName: '蘋果公司',
        market: StockMarket.us,
        sector: '消費電子',
      ),
      basePrice: 205.0,
      dailyVol: 0.016,
      drift: 0.00058,
      avgVolume: 52000000,
      cyclePeriod: 55,
      phaseOffset: 0.3,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: 'NVDA',
        name: 'NVIDIA Corporation',
        zhName: '英偉達',
        market: StockMarket.us,
        sector: 'AI 半導體',
      ),
      basePrice: 112.0,
      dailyVol: 0.032,
      drift: 0.00095,
      avgVolume: 260000000,
      cyclePeriod: 42,
      phaseOffset: 0.7,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: 'TSLA',
        name: 'Tesla, Inc.',
        zhName: '特斯拉',
        market: StockMarket.us,
        sector: '電動車與自動駕駛',
      ),
      basePrice: 235.0,
      dailyVol: 0.036,
      drift: 0.00052,
      avgVolume: 88000000,
      cyclePeriod: 36,
      phaseOffset: 2.9,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: 'MSFT',
        name: 'Microsoft Corp.',
        zhName: '微軟',
        market: StockMarket.us,
        sector: '雲端與 AI 軟件',
      ),
      basePrice: 412.0,
      dailyVol: 0.015,
      drift: 0.00052,
      avgVolume: 22000000,
      cyclePeriod: 62,
      phaseOffset: 1.0,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: 'GOOGL',
        name: 'Alphabet Inc.',
        zhName: 'Alphabet (Google)',
        market: StockMarket.us,
        sector: '搜尋與 AI',
      ),
      basePrice: 168.0,
      dailyVol: 0.018,
      drift: 0.00056,
      avgVolume: 26000000,
      cyclePeriod: 50,
      phaseOffset: 1.5,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: 'AMZN',
        name: 'Amazon.com, Inc.',
        zhName: '亞馬遜',
        market: StockMarket.us,
        sector: '電商與雲端',
      ),
      basePrice: 184.0,
      dailyVol: 0.020,
      drift: 0.00060,
      avgVolume: 41000000,
      cyclePeriod: 46,
      phaseOffset: 2.1,
    ),
    _StockSeed(
      info: StockInfo(
        symbol: 'SPY',
        name: 'SPDR S&P 500 ETF',
        zhName: '標普 500 ETF',
        market: StockMarket.us,
        sector: '指數 ETF',
      ),
      basePrice: 545.0,
      dailyVol: 0.010,
      drift: 0.00045,
      avgVolume: 64000000,
      cyclePeriod: 72,
      phaseOffset: 0.2,
    ),
  ];

  static List<StockInfo> get defaultWatchlist => [
        findInfo('0700.HK'),
        findInfo('9988.HK'),
        findInfo('0005.HK'),
        findInfo('AAPL'),
        findInfo('NVDA'),
        findInfo('TSLA'),
      ];

  static List<StockInfo> get catalog =>
      _catalogSeeds.map((s) => s.info).toList(growable: false);

  static StockInfo findInfo(String rawSymbol) {
    final normalized = StockInfo.normalizeSymbol(rawSymbol);
    for (final s in _catalogSeeds) {
      if (s.info.symbol == normalized) return s.info;
    }
    return StockInfo(
      symbol: normalized,
      name: normalized,
      zhName: '',
      market: StockInfo.inferMarket(normalized),
    );
  }

  List<StockInfo> searchCatalog(String query) {
    final q = query.trim().toUpperCase();
    if (q.isEmpty) return catalog;
    final normalized = StockInfo.normalizeSymbol(q);
    final matches = catalog.where((info) {
      return info.symbol.contains(q) ||
          info.symbol == normalized ||
          info.name.toUpperCase().contains(q) ||
          info.zhName.toUpperCase().contains(q) ||
          info.sector.toUpperCase().contains(q);
    }).toList();

    if (matches.isEmpty && normalized.isNotEmpty) {
      matches.add(findInfo(normalized));
    }
    return matches;
  }

  /// Generates realistic multi-cycle daily OHLCV candles deterministically per symbol.
  StockSeries generateSeries(
    StockInfo info, {
    int tradingDays = 380,
    ChartInterval interval = ChartInterval.daily,
  }) {
    final normalized = StockInfo.normalizeSymbol(info.symbol);
    final seed = _catalogSeeds.where((s) => s.info.symbol == normalized).firstOrNull ??
        _buildSyntheticSeed(info);

    final hash = normalized.codeUnits.fold<int>(17, (acc, c) => acc * 31 + c);
    final rng = math.Random(hash & 0x7fffffff);

    // Build weekday dates ending at most recent weekday
    final dates = <DateTime>[];
    var cursor = DateTime(2026, 12, 24);
    while (dates.length < tradingDays) {
      if (cursor.weekday != DateTime.saturday &&
          cursor.weekday != DateTime.sunday) {
        dates.add(cursor);
      }
      cursor = cursor.subtract(const Duration(days: 1));
    }
    final orderedDates = dates.reversed.toList(growable: false);

    final candles = <Candle>[];
    double price = seed.basePrice;

    for (int i = 0; i < orderedDates.length; i++) {
      // Combine primary market wave + secondary swing + random shock for rich indicator regimes
      final wave1 = math.sin((2.0 * math.pi * i / seed.cyclePeriod) + seed.phaseOffset);
      final wave2 =
          0.45 * math.cos((2.0 * math.pi * i / (seed.cyclePeriod * 2.3)) + seed.phaseOffset);
      final cyclicBias = (wave1 + wave2) * seed.dailyVol * 0.24;

      // Box-Muller normal noise
      final u1 = math.max(1e-7, rng.nextDouble());
      final u2 = rng.nextDouble();
      final z = math.sqrt(-2.0 * math.log(u1)) * math.cos(2.0 * math.pi * u2);

      final ret = seed.drift + cyclicBias + z * seed.dailyVol * 0.78;
      final openGap = (rng.nextDouble() - 0.5) * seed.dailyVol * 0.45;
      final open = math.max(0.5, price * (1.0 + openGap));
      final close = math.max(0.5, price * math.exp(ret));

      final wickUp = rng.nextDouble() * seed.dailyVol * 0.85;
      final wickDown = rng.nextDouble() * seed.dailyVol * 0.85;
      final high = math.max(open, close) * (1.0 + wickUp);
      final low = math.max(0.25, math.min(open, close) * (1.0 - wickDown));

      final moveMagnitude = (ret.abs() / seed.dailyVol).clamp(0.4, 2.8);
      final volNoise = 0.7 + rng.nextDouble() * 0.7;
      final volume = (seed.avgVolume * (0.65 + 0.45 * moveMagnitude) * volNoise)
          .roundToDouble();

      candles.add(Candle(
        timestamp: orderedDates[i],
        open: _roundPrice(open),
        high: _roundPrice(high),
        low: _roundPrice(low),
        close: _roundPrice(close),
        volume: volume,
      ));
      price = close;
    }

    final dailySeries = StockSeries(
      info: seed.info,
      candles: candles,
      source: DataSourceType.offlineDemo,
      fetchedAt: DateTime.now(),
      interval: ChartInterval.daily,
    );

    return interval == ChartInterval.weekly ? dailySeries.toWeekly() : dailySeries;
  }

  _StockSeed _buildSyntheticSeed(StockInfo info) {
    final h = info.symbol.codeUnits.fold<int>(7, (a, b) => a * 19 + b);
    final base = info.market == StockMarket.hk
        ? 15.0 + (h % 180)
        : 45.0 + (h % 320);
    return _StockSeed(
      info: info,
      basePrice: base.toDouble(),
      dailyVol: 0.022,
      drift: 0.0004,
      avgVolume: 12000000,
      cyclePeriod: 48,
      phaseOffset: (h % 10) * 0.5,
    );
  }

  double _roundPrice(double v) => (v * 100.0).round() / 100.0;
}
