import '../../domain/models/analysis_models.dart';
import '../../domain/models/market_models.dart';
import '../services/local_storage_service.dart';
import '../services/offline_market_data_service.dart';

class AppSettings {
  const AppSettings({
    required this.watchlist,
    required this.strategy,
    this.greenUpConvention = true,
  });

  final List<StockInfo> watchlist;
  final StrategyConfig strategy;

  /// `true`: 港美慣例（綠升紅跌）；`false`: 中台慣例（紅升綠跌）.
  final bool greenUpConvention;

  factory AppSettings.defaults() => AppSettings(
        watchlist: OfflineMarketDataService.defaultWatchlist,
        strategy: StrategyConfig.fromPreset(StrategyPreset.balanced),
        greenUpConvention: true,
      );

  AppSettings copyWith({
    List<StockInfo>? watchlist,
    StrategyConfig? strategy,
    bool? greenUpConvention,
  }) {
    return AppSettings(
      watchlist: watchlist ?? this.watchlist,
      strategy: strategy ?? this.strategy,
      greenUpConvention: greenUpConvention ?? this.greenUpConvention,
    );
  }

  Map<String, dynamic> toJson() => {
        'watchlist': watchlist.map((s) => s.toJson()).toList(),
        'strategy': strategy.toJson(),
        'greenUpConvention': greenUpConvention,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawList = json['watchlist'] as List<dynamic>?;
    final watchlist = rawList != null && rawList.isNotEmpty
        ? rawList
            .whereType<Map<String, dynamic>>()
            .map(StockInfo.fromJson)
            .toList()
        : OfflineMarketDataService.defaultWatchlist;
    final rawStrategy = json['strategy'] as Map<String, dynamic>?;
    final strategy = rawStrategy != null
        ? StrategyConfig.fromJson(rawStrategy)
        : StrategyConfig.fromPreset(StrategyPreset.balanced);
    return AppSettings(
      watchlist: watchlist,
      strategy: strategy,
      greenUpConvention: (json['greenUpConvention'] as bool?) ?? true,
    );
  }
}

/// Manages local persistence for watchlist, strategy config, and UI preferences.
class SettingsRepository {
  SettingsRepository({LocalStorageService? storage})
      : _storage = storage ?? LocalStorageService();

  final LocalStorageService _storage;

  Future<AppSettings> load() async {
    final json = await _storage.readJson();
    if (json == null) return AppSettings.defaults();
    try {
      return AppSettings.fromJson(json);
    } catch (_) {
      return AppSettings.defaults();
    }
  }

  Future<void> save(AppSettings settings) async {
    await _storage.writeJson(settings.toJson());
  }
}
