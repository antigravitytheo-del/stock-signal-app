/// Core market data models for Hong Kong & US equities.
enum StockMarket {
  hk,
  us,
}

extension StockMarketX on StockMarket {
  String get label => this == StockMarket.hk ? '港股' : '美股';
  String get currency => this == StockMarket.hk ? 'HKD' : 'USD';
  String get currencySymbol => this == StockMarket.hk ? 'HK\$' : 'US\$';
}

enum DataSourceType {
  liveYahoo,
  offlineDemo,
}

extension DataSourceTypeX on DataSourceType {
  String get label =>
      this == DataSourceType.liveYahoo ? 'Yahoo 即時數據' : '離線模擬數據';
}

enum ChartRange {
  threeMonths,
  sixMonths,
  oneYear,
  twoYears,
}

extension ChartRangeX on ChartRange {
  String get label {
    switch (this) {
      case ChartRange.threeMonths:
        return '3月';
      case ChartRange.sixMonths:
        return '6月';
      case ChartRange.oneYear:
        return '1年';
      case ChartRange.twoYears:
        return '2年';
    }
  }

  String get yahooRange {
    switch (this) {
      case ChartRange.threeMonths:
        return '6mo'; // Fetch extra warmup candles for 200-day indicators
      case ChartRange.sixMonths:
        return '1y';
      case ChartRange.oneYear:
        return '2y';
      case ChartRange.twoYears:
        return '5y';
    }
  }

  int get visibleTradingDays {
    switch (this) {
      case ChartRange.threeMonths:
        return 66;
      case ChartRange.sixMonths:
        return 132;
      case ChartRange.oneYear:
        return 252;
      case ChartRange.twoYears:
        return 360;
    }
  }
}

enum ChartInterval {
  daily,
  weekly,
}

extension ChartIntervalX on ChartInterval {
  String get label => this == ChartInterval.daily ? '日線' : '週線';
  String get yahooInterval => this == ChartInterval.daily ? '1d' : '1wk';
}

class Candle {
  const Candle({
    required this.timestamp,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
  });

  final DateTime timestamp;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;

  double get typicalPrice => (high + low + close) / 3.0;
  double get medianPrice => (high + low) / 2.0;
  double get bodySize => (close - open).abs();
  double get fullRange => (high - low).abs();
  bool get isBullish => close >= open;

  Map<String, dynamic> toJson() => {
        't': timestamp.millisecondsSinceEpoch,
        'o': open,
        'h': high,
        'l': low,
        'c': close,
        'v': volume,
      };

  factory Candle.fromJson(Map<String, dynamic> json) => Candle(
        timestamp: DateTime.fromMillisecondsSinceEpoch(json['t'] as int),
        open: (json['o'] as num).toDouble(),
        high: (json['h'] as num).toDouble(),
        low: (json['l'] as num).toDouble(),
        close: (json['c'] as num).toDouble(),
        volume: (json['v'] as num).toDouble(),
      );
}

class StockInfo {
  const StockInfo({
    required this.symbol,
    required this.name,
    required this.zhName,
    required this.market,
    this.sector = '',
  });

  final String symbol;
  final String name;
  final String zhName;
  final StockMarket market;
  final String sector;

  String get displayName => zhName.isNotEmpty ? zhName : name;

  Map<String, dynamic> toJson() => {
        'symbol': symbol,
        'name': name,
        'zhName': zhName,
        'market': market.name,
        'sector': sector,
      };

  factory StockInfo.fromJson(Map<String, dynamic> json) => StockInfo(
        symbol: json['symbol'] as String,
        name: (json['name'] as String?) ?? '',
        zhName: (json['zhName'] as String?) ?? '',
        market: (json['market'] as String?) == 'hk'
            ? StockMarket.hk
            : StockMarket.us,
        sector: (json['sector'] as String?) ?? '',
      );

  /// Normalizes HK & US symbols (e.g. "700" -> "0700.HK", "aapl" -> "AAPL").
  static String normalizeSymbol(String raw) {
    final cleaned = raw.trim().toUpperCase();
    if (cleaned.isEmpty) return '';
    if (RegExp(r'^\d{1,5}$').hasMatch(cleaned)) {
      final numVal = int.tryParse(cleaned) ?? 0;
      final padded = numVal.toString().padLeft(4, '0');
      return '$padded.HK';
    }
    if (cleaned.endsWith('.HK')) {
      final prefix = cleaned.substring(0, cleaned.length - 3);
      if (RegExp(r'^\d{1,5}$').hasMatch(prefix)) {
        final numVal = int.tryParse(prefix) ?? 0;
        return '${numVal.toString().padLeft(4, '0')}.HK';
      }
    }
    return cleaned;
  }

  static StockMarket inferMarket(String symbol) {
    final normalized = normalizeSymbol(symbol);
    if (normalized.endsWith('.HK')) return StockMarket.hk;
    return StockMarket.us;
  }
}

class StockSeries {
  const StockSeries({
    required this.info,
    required this.candles,
    required this.source,
    required this.fetchedAt,
    this.interval = ChartInterval.daily,
  });

  final StockInfo info;
  final List<Candle> candles;
  final DataSourceType source;
  final DateTime fetchedAt;
  final ChartInterval interval;

  double get latestClose => candles.isNotEmpty ? candles.last.close : 0.0;

  double get previousClose => candles.length >= 2
      ? candles[candles.length - 2].close
      : (candles.isNotEmpty ? candles.first.open : 0.0);

  double get priceChange => latestClose - previousClose;

  double get priceChangePct =>
      previousClose > 0 ? (priceChange / previousClose) * 100.0 : 0.0;

  double get periodHigh => candles.isEmpty
      ? 0.0
      : candles.map((c) => c.high).reduce((a, b) => a > b ? a : b);

  double get periodLow => candles.isEmpty
      ? 0.0
      : candles.map((c) => c.low).reduce((a, b) => a < b ? a : b);

  /// Aggregates daily candles into weekly candles for multi-timeframe view.
  StockSeries toWeekly() {
    if (interval == ChartInterval.weekly || candles.isEmpty) return this;
    final weekly = <Candle>[];
    List<Candle> bucket = [];
    int? currentWeekKey;

    for (final c in candles) {
      // ISO week bucket approximated by Monday-aligned epoch week
      final daysSinceEpoch = c.timestamp.millisecondsSinceEpoch ~/ 86400000;
      final weekKey = (daysSinceEpoch + 3) ~/ 7;
      if (currentWeekKey != null && weekKey != currentWeekKey && bucket.isNotEmpty) {
        weekly.add(_mergeBucket(bucket));
        bucket = [];
      }
      currentWeekKey = weekKey;
      bucket.add(c);
    }
    if (bucket.isNotEmpty) {
      weekly.add(_mergeBucket(bucket));
    }

    return StockSeries(
      info: info,
      candles: weekly,
      source: source,
      fetchedAt: fetchedAt,
      interval: ChartInterval.weekly,
    );
  }

  static Candle _mergeBucket(List<Candle> bucket) {
    double high = bucket.first.high;
    double low = bucket.first.low;
    double volume = 0;
    for (final c in bucket) {
      if (c.high > high) high = c.high;
      if (c.low < low) low = c.low;
      volume += c.volume;
    }
    return Candle(
      timestamp: bucket.last.timestamp,
      open: bucket.first.open,
      high: high,
      low: low,
      close: bucket.last.close,
      volume: volume,
    );
  }
}
