import 'package:flutter/foundation.dart';

import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/stock_repository.dart';
import '../../data/services/offline_market_data_service.dart';
import '../../domain/models/analysis_models.dart';
import '../../domain/models/market_models.dart';
import 'app_theme.dart';

/// Shared application state coordinating active stock, watchlist, strategy
/// configuration, and market color convention across all 4 feature tabs.
class AppController extends ChangeNotifier {
  AppController({
    required this.stockRepository,
    required this.settingsRepository,
  })  : _settings = AppSettings.defaults(),
        _selectedStock = OfflineMarketDataService.findInfo('0700.HK');

  final StockRepository stockRepository;
  final SettingsRepository settingsRepository;

  AppSettings _settings;
  StockInfo _selectedStock;
  int _activeTabIndex = 0;
  int _refreshVersion = 0;
  bool _initialized = false;

  AppSettings get settings => _settings;
  List<StockInfo> get watchlist => _settings.watchlist;
  StrategyConfig get strategy => _settings.strategy;
  bool get greenUpConvention => _settings.greenUpConvention;
  MarketPalette get palette => MarketPalette(greenUp: _settings.greenUpConvention);
  StockInfo get selectedStock => _selectedStock;
  int get activeTabIndex => _activeTabIndex;
  int get refreshVersion => _refreshVersion;
  bool get initialized => _initialized;

  void triggerGlobalRefresh() {
    _refreshVersion++;
    notifyListeners();
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _settings = await settingsRepository.load();
    if (_settings.watchlist.isNotEmpty) {
      _selectedStock = _settings.watchlist.first;
    }
    _initialized = true;
    _refreshVersion++;
    notifyListeners();
  }

  void setTab(int index) {
    if (_activeTabIndex == index) return;
    _activeTabIndex = index;
    notifyListeners();
  }

  void selectStock(StockInfo info, {bool navigateToAnalysis = true}) {
    _selectedStock = info;
    if (navigateToAnalysis) {
      _activeTabIndex = 1;
    }
    notifyListeners();
  }

  bool isInWatchlist(String symbol) {
    final norm = StockInfo.normalizeSymbol(symbol);
    return _settings.watchlist.any((s) => s.symbol == norm);
  }

  Future<void> toggleWatchlist(StockInfo info) async {
    final norm = StockInfo.normalizeSymbol(info.symbol);
    final updated = List<StockInfo>.from(_settings.watchlist);
    final existingIdx = updated.indexWhere((s) => s.symbol == norm);
    if (existingIdx >= 0) {
      if (updated.length > 1) {
        updated.removeAt(existingIdx);
      }
    } else {
      updated.insert(
        0,
        StockInfo(
          symbol: norm,
          name: info.name.isEmpty ? norm : info.name,
          zhName: info.zhName,
          market: StockInfo.inferMarket(norm),
          sector: info.sector,
        ),
      );
    }
    _settings = _settings.copyWith(watchlist: updated);
    notifyListeners();
    await settingsRepository.save(_settings);
  }

  Future<void> updateStrategy(StrategyConfig strategy) async {
    _settings = _settings.copyWith(strategy: strategy);
    notifyListeners();
    await settingsRepository.save(_settings);
  }

  Future<void> setGreenUpConvention(bool greenUp) async {
    if (_settings.greenUpConvention == greenUp) return;
    _settings = _settings.copyWith(greenUpConvention: greenUp);
    notifyListeners();
    await settingsRepository.save(_settings);
  }

  Future<void> resetDefaults() async {
    _settings = AppSettings.defaults();
    _selectedStock = _settings.watchlist.first;
    notifyListeners();
    await settingsRepository.save(_settings);
  }
}
