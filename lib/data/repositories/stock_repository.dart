import '../../domain/models/market_models.dart';
import '../services/offline_market_data_service.dart';
import '../services/yahoo_finance_service.dart';

class _CacheEntry {
  const _CacheEntry({required this.series, required this.savedAt});

  final StockSeries series;
  final DateTime savedAt;
}

/// Repository providing a single source of truth for HK & US stock series,
/// combining live Yahoo Finance API, 5-minute TTL cache, and offline fallback.
class StockRepository {
  StockRepository({
    YahooFinanceService? yahooService,
    OfflineMarketDataService? offlineService,
    this.cacheTtl = const Duration(minutes: 5),
    this.preferOffline = false,
  })  : _yahoo = yahooService ?? YahooFinanceService(),
        _offline = offlineService ?? const OfflineMarketDataService();

  final YahooFinanceService _yahoo;
  final OfflineMarketDataService _offline;
  final Duration cacheTtl;
  final bool preferOffline;

  final Map<String, _CacheEntry> _cache = {};

  Future<StockSeries> getStockSeries(
    StockInfo info, {
    ChartRange range = ChartRange.oneYear,
    ChartInterval interval = ChartInterval.daily,
    bool forceRefresh = false,
  }) async {
    final normalized = StockInfo.normalizeSymbol(info.symbol);
    final resolvedInfo = info.zhName.isNotEmpty
        ? info
        : OfflineMarketDataService.findInfo(normalized);
    final cacheKey = '${resolvedInfo.symbol}_${range.name}_${interval.name}';

    if (!forceRefresh) {
      final cached = _cache[cacheKey];
      if (cached != null &&
          DateTime.now().difference(cached.savedAt) < cacheTtl) {
        return cached.series;
      }
    }

    if (!preferOffline) {
      try {
        final live = await _yahoo.fetchChart(
          info: resolvedInfo,
          range: range,
          interval: interval,
        );
        _cache[cacheKey] = _CacheEntry(series: live, savedAt: DateTime.now());
        return live;
      } catch (_) {
        // Gracefully degrade to built-in offline dataset when offline or rate-limited.
      }
    }

    final offlineSeries = _offline.generateSeries(
      resolvedInfo,
      tradingDays: 380,
      interval: interval,
    );
    _cache[cacheKey] =
        _CacheEntry(series: offlineSeries, savedAt: DateTime.now());
    return offlineSeries;
  }

  Future<List<StockInfo>> searchStocks(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return OfflineMarketDataService.catalog;
    }

    final localMatches = _offline.searchCatalog(trimmed);
    if (preferOffline) return localMatches;

    try {
      final remote = await _yahoo.searchSymbols(trimmed);
      if (remote.isEmpty) return localMatches;
      // Merge local Zh names with remote results without duplicates
      final merged = <String, StockInfo>{};
      for (final item in localMatches) {
        merged[item.symbol] = item;
      }
      for (final item in remote) {
        if (!merged.containsKey(item.symbol)) {
          merged[item.symbol] = item;
        }
      }
      return merged.values.toList();
    } catch (_) {
      return localMatches;
    }
  }
}
