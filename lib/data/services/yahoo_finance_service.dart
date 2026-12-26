import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../domain/models/market_models.dart';

/// Fetches free HK & US historical/near-realtime OHLCV data and symbol search
/// from Yahoo Finance using pure `dart:io` HttpClient (no third-party packages).
class YahooFinanceService {
  YahooFinanceService({
    this.timeout = const Duration(seconds: 7),
  });

  final Duration timeout;

  static const List<String> _hosts = [
    'query1.finance.yahoo.com',
    'query2.finance.yahoo.com',
  ];

  static const Map<String, String> _headers = {
    HttpHeaders.userAgentHeader:
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 Chrome/126.0.0.0 Mobile Safari/537.36',
    HttpHeaders.acceptHeader: 'application/json',
  };

  Future<StockSeries> fetchChart({
    required StockInfo info,
    ChartRange range = ChartRange.oneYear,
    ChartInterval interval = ChartInterval.daily,
  }) async {
    Object? lastError;

    for (final host in _hosts) {
      final uri = Uri.https(
        host,
        '/v8/finance/chart/${Uri.encodeComponent(info.symbol)}',
        {
          'range': range.yahooRange,
          'interval': interval.yahooInterval,
          'includePrePost': 'false',
        },
      );
      try {
        final body = await _getJson(uri);
        final chart = body['chart'] as Map<String, dynamic>?;
        final results = chart?['result'] as List<dynamic>?;
        if (results == null || results.isEmpty) {
          throw const FormatException('Yahoo Finance returned empty chart result');
        }
        final result = results.first as Map<String, dynamic>;
        final meta = (result['meta'] as Map<String, dynamic>?) ?? const {};
        final timestamps = (result['timestamp'] as List<dynamic>?) ?? const [];
        final indicators =
            (result['indicators'] as Map<String, dynamic>?) ?? const {};
        final quotes = (indicators['quote'] as List<dynamic>?) ?? const [];
        if (quotes.isEmpty || timestamps.isEmpty) {
          throw const FormatException('Missing OHLCV quote arrays');
        }
        final q = quotes.first as Map<String, dynamic>;
        final opens = (q['open'] as List<dynamic>?) ?? const [];
        final highs = (q['high'] as List<dynamic>?) ?? const [];
        final lows = (q['low'] as List<dynamic>?) ?? const [];
        final closes = (q['close'] as List<dynamic>?) ?? const [];
        final volumes = (q['volume'] as List<dynamic>?) ?? const [];

        final candles = <Candle>[];
        for (int i = 0; i < timestamps.length; i++) {
          final ts = timestamps[i];
          final o = i < opens.length ? opens[i] : null;
          final h = i < highs.length ? highs[i] : null;
          final l = i < lows.length ? lows[i] : null;
          final c = i < closes.length ? closes[i] : null;
          final v = i < volumes.length ? volumes[i] : 0;
          if (ts == null || o == null || h == null || l == null || c == null) {
            continue;
          }
          final openVal = (o as num).toDouble();
          final highVal = (h as num).toDouble();
          final lowVal = (l as num).toDouble();
          final closeVal = (c as num).toDouble();
          final volVal = v == null ? 0.0 : (v as num).toDouble();
          if (closeVal <= 0 || highVal <= 0 || lowVal <= 0) continue;

          candles.add(Candle(
            timestamp: DateTime.fromMillisecondsSinceEpoch((ts as num).toInt() * 1000),
            open: openVal,
            high: highVal,
            low: lowVal,
            close: closeVal,
            volume: volVal < 0 ? 0.0 : volVal,
          ));
        }

        if (candles.length < 15) {
          throw const FormatException('Insufficient valid candles from Yahoo Finance');
        }

        // Sync the latest candle with Yahoo's live regularMarketPrice if present
        final livePrice = (meta['regularMarketPrice'] as num?)?.toDouble();
        if (livePrice != null && livePrice > 0) {
          final last = candles.last;
          final liveTimeSec = (meta['regularMarketTime'] as num?)?.toInt();
          final resolvedTs = liveTimeSec != null
              ? DateTime.fromMillisecondsSinceEpoch(liveTimeSec * 1000)
              : last.timestamp;
          candles[candles.length - 1] = Candle(
            timestamp: resolvedTs,
            open: last.open,
            high: livePrice > last.high ? livePrice : last.high,
            low: livePrice < last.low ? livePrice : last.low,
            close: livePrice,
            volume: last.volume,
          );
        }

        final resolvedName = (meta['shortName'] as String?) ??
            (meta['longName'] as String?) ??
            info.name;
        final updatedInfo = StockInfo(
          symbol: info.symbol,
          name: resolvedName.isNotEmpty ? resolvedName : info.symbol,
          zhName: info.zhName,
          market: StockInfo.inferMarket(info.symbol),
          sector: info.sector,
        );

        return StockSeries(
          info: updatedInfo,
          candles: candles,
          source: DataSourceType.liveYahoo,
          fetchedAt: DateTime.now(),
          interval: interval,
        );
      } catch (e) {
        lastError = e;
      }
    }

    throw Exception('Yahoo Finance request failed for ${info.symbol}: $lastError');
  }

  Future<List<StockInfo>> searchSymbols(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final uri = Uri.https(
      _hosts.first,
      '/v1/finance/search',
      {
        'q': trimmed,
        'quotesCount': '12',
        'newsCount': '0',
      },
    );
    final body = await _getJson(uri);
    final quotes = (body['quotes'] as List<dynamic>?) ?? const [];
    final results = <StockInfo>[];

    for (final raw in quotes) {
      if (raw is! Map<String, dynamic>) continue;
      final sym = (raw['symbol'] as String?)?.toUpperCase() ?? '';
      final quoteType = (raw['quoteType'] as String?)?.toUpperCase() ?? '';
      if (sym.isEmpty) continue;
      if (quoteType != 'EQUITY' && quoteType != 'ETF') continue;
      // Keep HK & US equities/ETFs
      final isHk = sym.endsWith('.HK');
      final isUs = !sym.contains('.');
      if (!isHk && !isUs) continue;

      final name = (raw['shortname'] as String?) ??
          (raw['longname'] as String?) ??
          sym;
      results.add(StockInfo(
        symbol: sym,
        name: name,
        zhName: '',
        market: isHk ? StockMarket.hk : StockMarket.us,
        sector: (raw['sectorDisp'] as String?) ?? '',
      ));
    }

    return results;
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      _headers.forEach(request.headers.set);
      final response = await request.close().timeout(timeout);
      final responseBody = await response
          .transform(utf8.decoder)
          .join()
          .timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'HTTP ${response.statusCode} for ${uri.path}',
          uri: uri,
        );
      }
      final decoded = jsonDecode(responseBody);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected JSON object');
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }
}
