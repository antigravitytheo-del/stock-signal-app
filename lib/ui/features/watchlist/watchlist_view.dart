import 'package:flutter/material.dart';

import '../../../domain/models/analysis_models.dart';
import '../../../domain/models/market_models.dart';
import '../../core/app_controller.dart';
import '../../core/app_theme.dart';
import 'watchlist_view_model.dart';

class WatchlistView extends StatefulWidget {
  const WatchlistView({super.key, required this.appController});

  final AppController appController;

  @override
  State<WatchlistView> createState() => _WatchlistViewState();
}

class _WatchlistViewState extends State<WatchlistView> {
  late final WatchlistViewModel _vm;

  @override
  void initState() {
    super.initState();
    _vm = WatchlistViewModel(appController: widget.appController);
    _vm.loadWatchlist(forceRefresh: true);
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_vm, widget.appController]),
      builder: (context, _) {
        final palette = widget.appController.palette;
        final rows = _vm.rows;

        return Scaffold(
          appBar: AppBar(
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '智析股訊・自選監控',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                Text(
                  '23 項技術指標即時運算入市／出市訊號',
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: '搜尋港美股',
                icon: const Icon(Icons.search),
                onPressed: () => _openSearchSheet(context),
              ),
              IconButton(
                tooltip: '重新整理報價',
                icon: const Icon(Icons.refresh),
                onPressed: () => _vm.loadWatchlist(forceRefresh: true),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                children: [
                  // Filter & Strategy Status Strip
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ChoiceChip(
                            label: const Text('全部市場'),
                            selected: _vm.marketFilter == null,
                            onSelected: (_) => _vm.setMarketFilter(null),
                          ),
                          ChoiceChip(
                            label: const Text('港股 HK'),
                            selected: _vm.marketFilter == StockMarket.hk,
                            onSelected: (_) => _vm.setMarketFilter(StockMarket.hk),
                          ),
                          ChoiceChip(
                            label: const Text('美股 US'),
                            selected: _vm.marketFilter == StockMarket.us,
                            onSelected: (_) => _vm.setMarketFilter(StockMarket.us),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppColors.accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              '策略：${widget.appController.strategy.preset.label}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (_vm.isLoading && rows.isEmpty)
                    const Expanded(
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_vm.error != null)
                    Expanded(
                      child: Center(
                        child: Text(
                          _vm.error!,
                          style: const TextStyle(color: AppColors.red),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: () => _vm.loadWatchlist(forceRefresh: true),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            return _WatchlistStockCard(
                              row: row,
                              palette: palette,
                              isSelected: widget.appController.selectedStock.symbol ==
                                  row.series.info.symbol,
                              onTap: () => widget.appController.selectStock(
                                row.series.info,
                                navigateToAnalysis: true,
                              ),
                              onRemove: () => widget.appController
                                  .toggleWatchlist(row.series.info),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openSearchSheet(context),
            icon: const Icon(Icons.add_chart),
            label: const Text('加入股票'),
          ),
        );
      },
    );
  }

  Future<void> _openSearchSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _StockSearchSheet(
        vm: _vm,
        appController: widget.appController,
      ),
    );
  }
}

class _WatchlistStockCard extends StatelessWidget {
  const _WatchlistStockCard({
    required this.row,
    required this.palette,
    required this.isSelected,
    required this.onTap,
    required this.onRemove,
  });

  final WatchlistRowData row;
  final MarketPalette palette;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final info = row.series.info;
    final analysis = row.analysis;
    final priceColor = palette.forDelta(row.series.priceChange);
    final actionColor = palette.forAction(analysis.action);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isSelected ? AppColors.accent : AppColors.border,
          width: isSelected ? 1.5 : 1.0,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              // Left: Symbol, Name & Source tag
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: info.market == StockMarket.hk
                                ? AppColors.purple.withValues(alpha: 0.2)
                                : AppColors.accent.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            info.market.label,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: info.market == StockMarket.hk
                                  ? AppColors.purple
                                  : AppColors.accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          info.symbol,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      info.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '看漲 ${analysis.bullishCount} · 中性 ${analysis.neutralCount} · 看跌 ${analysis.bearishCount}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),

              // Middle: Latest Price & Daily Change
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      Formatters.price(row.series.latestClose),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      Formatters.signedPct(row.series.priceChangePct),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: priceColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      row.series.source == DataSourceType.liveYahoo ? '即時' : '模擬',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),

              // Right: Entry/Exit Signal Pill + Composite Score
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: actionColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: actionColor.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          analysis.action.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: actionColor,
                          ),
                        ),
                        Text(
                          '${Formatters.signedScore(analysis.compositeScore)}分',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: actionColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              IconButton(
                tooltip: '移出自選',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close,
                  size: 16,
                  color: AppColors.textMuted,
                ),
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StockSearchSheet extends StatefulWidget {
  const _StockSearchSheet({
    required this.vm,
    required this.appController,
  });

  final WatchlistViewModel vm;
  final AppController appController;

  @override
  State<_StockSearchSheet> createState() => _StockSearchSheetState();
}

class _StockSearchSheetState extends State<_StockSearchSheet> {
  final TextEditingController _controller = TextEditingController();
  List<StockInfo> _results = const [];
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _runSearch('');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    setState(() => _searching = true);
    final items = await widget.vm.search(query);
    if (!mounted) return;
    setState(() {
      _results = items;
      _searching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SizedBox(
        height: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '搜尋港股或美股代碼',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              '輸入例如 700 / 0700.HK / 9988 / AAPL / NVDA / TSLA',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: InputDecoration(
                hintText: '輸入股票代碼或名稱...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: AppColors.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
              onChanged: _runSearch,
              onSubmitted: _runSearch,
            ),
            const SizedBox(height: 12),
            if (_searching)
              const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView.separated(
                itemCount: _results.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (context, index) {
                  final item = _results[index];
                  final saved = widget.appController.isInWatchlist(item.symbol);
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Row(
                      children: [
                        Text(
                          item.symbol,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          item.market.label,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text(
                      item.displayName,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: saved ? '已收藏' : '加入自選',
                          icon: Icon(
                            saved ? Icons.star : Icons.star_border,
                            color: saved ? AppColors.gold : AppColors.textSecondary,
                          ),
                          onPressed: () async {
                            await widget.appController.toggleWatchlist(item);
                            if (mounted) setState(() {});
                          },
                        ),
                        FilledButton.tonal(
                          onPressed: () {
                            widget.appController.selectStock(
                              item,
                              navigateToAnalysis: true,
                            );
                            Navigator.of(context).pop();
                          },
                          child: const Text('分析'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
