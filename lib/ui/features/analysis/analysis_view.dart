import 'package:flutter/material.dart';

import '../../../domain/models/analysis_models.dart';
import '../../../domain/models/market_models.dart';
import '../../core/app_controller.dart';
import '../../core/app_theme.dart';
import 'analysis_view_model.dart';
import 'widgets/candlestick_chart_widget.dart';

class AnalysisView extends StatefulWidget {
  const AnalysisView({super.key, required this.appController});

  final AppController appController;

  @override
  State<AnalysisView> createState() => _AnalysisViewState();
}

class _AnalysisViewState extends State<AnalysisView> {
  late final AnalysisViewModel _vm;

  @override
  void initState() {
    super.initState();
    _vm = AnalysisViewModel(appController: widget.appController);
    _vm.loadCurrentStock(forceRefresh: true);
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
        final stock = _vm.series?.info ?? widget.appController.selectedStock;
        final inWatchlist = widget.appController.isInWatchlist(stock.symbol);

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      stock.symbol,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        stock.market.label,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  stock.displayName,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: inWatchlist ? '從自選移除' : '加入自選',
                icon: Icon(
                  inWatchlist ? Icons.star : Icons.star_border,
                  color: inWatchlist ? AppColors.gold : AppColors.textSecondary,
                ),
                onPressed: () => widget.appController.toggleWatchlist(stock),
              ),
              IconButton(
                tooltip: '重新抓取報價',
                icon: const Icon(Icons.refresh),
                onPressed: () => _vm.loadCurrentStock(forceRefresh: true),
              ),
            ],
          ),
          body: _buildBody(palette),
        );
      },
    );
  }

  Widget _buildBody(MarketPalette palette) {
    if (_vm.isLoading && _vm.series == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_vm.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_vm.error!, style: const TextStyle(color: AppColors.red)),
        ),
      );
    }
    final series = _vm.series;
    final snap = _vm.snapshot;
    final analysis = _vm.analysis;
    if (series == null || snap == null || analysis == null) {
      return const Center(child: Text('請從自選股選擇一隻股票進行分析'));
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: RefreshIndicator(
          onRefresh: () => _vm.loadCurrentStock(forceRefresh: true),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              _PriceHeaderCard(
                series: series,
                palette: palette,
                range: _vm.range,
                interval: _vm.interval,
                onRangeChanged: _vm.setRange,
                onIntervalChanged: _vm.setInterval,
              ),
              const SizedBox(height: 12),

              // Hero Entry / Exit Verdict & Trade Plan Card
              _SignalHeroCard(
                analysis: analysis,
                palette: palette,
                currencySymbol: series.info.market.currencySymbol,
                strategyLabel: widget.appController.strategy.preset.label,
              ),
              const SizedBox(height: 12),

              // Interactive Candlestick + Overlay + Subchart
              CandlestickChartWidget(
                snapshot: snap,
                markers: _vm.markers,
                palette: palette,
                initialVisibleBars: _vm.interval == ChartInterval.weekly
                    ? 60
                    : _vm.range.visibleTradingDays.clamp(45, 130),
              ),
              const SizedBox(height: 12),

              // 4-Pillar Category Score Summary
              _CategoryScoresCard(analysis: analysis, palette: palette),
              const SizedBox(height: 12),

              // Detailed All-Indicators Breakdown
              _IndicatorsBreakdownSection(
                signals: _vm.filteredSignals,
                selectedCategory: _vm.selectedCategory,
                onSelectCategory: _vm.setCategoryFilter,
                palette: palette,
              ),
              const SizedBox(height: 14),

              // Disclaimer
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Text(
                  '免責聲明：本應用程式之技術分析指標評分、入市／出市訊號與止蝕止賺參考價位均由歷史價量公式自動計算，僅供學習與技術研究參考，並不構成任何投資要約或買賣建議。投資涉及風險，股價可升可跌。',
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceHeaderCard extends StatelessWidget {
  const _PriceHeaderCard({
    required this.series,
    required this.palette,
    required this.range,
    required this.interval,
    required this.onRangeChanged,
    required this.onIntervalChanged,
  });

  final StockSeries series;
  final MarketPalette palette;
  final ChartRange range;
  final ChartInterval interval;
  final ValueChanged<ChartRange> onRangeChanged;
  final ValueChanged<ChartInterval> onIntervalChanged;

  @override
  Widget build(BuildContext context) {
    final deltaColor = palette.forDelta(series.priceChange);
    final sign = series.priceChange >= 0 ? '+' : '';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${series.info.market.currencySymbol}${Formatters.price(series.latestClose)}',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '$sign${Formatters.price(series.priceChange)} (${Formatters.signedPct(series.priceChangePct)})',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: deltaColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: series.source == DataSourceType.liveYahoo
                        ? AppColors.green.withValues(alpha: 0.16)
                        : AppColors.gold.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    series.source.label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: series.source == DataSourceType.liveYahoo
                          ? AppColors.green
                          : AppColors.gold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final r in ChartRange.values)
                  ChoiceChip(
                    label: Text(r.label),
                    selected: range == r,
                    onSelected: (_) => onRangeChanged(r),
                    visualDensity: VisualDensity.compact,
                  ),
                const SizedBox(width: 6),
                for (final iv in ChartInterval.values)
                  ChoiceChip(
                    label: Text(iv.label),
                    selected: interval == iv,
                    onSelected: (_) => onIntervalChanged(iv),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SignalHeroCard extends StatelessWidget {
  const _SignalHeroCard({
    required this.analysis,
    required this.palette,
    required this.currencySymbol,
    required this.strategyLabel,
  });

  final CompositeAnalysis analysis;
  final MarketPalette palette;
  final String currencySymbol;
  final String strategyLabel;

  @override
  Widget build(BuildContext context) {
    final actionColor = palette.forAction(analysis.action);
    final normalizedPos = ((analysis.compositeScore + 100.0) / 200.0).clamp(0.0, 1.0);
    final plan = analysis.tradePlan;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: actionColor.withValues(alpha: 0.55), width: 1.4),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Decision Banner
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: actionColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: actionColor),
                  ),
                  child: Text(
                    analysis.action.label,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: actionColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '綜合評分 ${Formatters.signedScore(analysis.compositeScore)} / 100',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '訊號信心 ${analysis.confidence.toStringAsFixed(0)}% · 策略：$strategyLabel',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Score Gauge (-100 to +100)
            Column(
              children: [
                SizedBox(
                  height: 18,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final markerX = (w * normalizedPos).clamp(6.0, w - 6.0);
                      return Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          Container(
                            height: 8,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              gradient: LinearGradient(
                                colors: [
                                  palette.down,
                                  AppColors.neutral,
                                  palette.up,
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: markerX - 6,
                            child: Container(
                              width: 12,
                              height: 18,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: AppColors.bg, width: 2),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('強力出市 (-100)', style: TextStyle(fontSize: 10, color: palette.down)),
                    const Text('觀望 (0)', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                    Text('強力入市 (+100)', style: TextStyle(fontSize: 10, color: palette.up)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Vote summary + Regime explanation
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.radar, size: 15, color: AppColors.accent),
                      const SizedBox(width: 6),
                      Text(
                        '市況辨識：${analysis.regime.label}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${analysis.summaryText}\n${analysis.regime.advice}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ATR Trade Plan Grid
            const Text(
              '動態風控參考（基於 14 日 ATR 波幅）',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > 540;
                final items = [
                  _TradePlanTile(
                    label: '參考入市區間',
                    value:
                        '$currencySymbol${Formatters.price(plan.entryLow)} – ${Formatters.price(plan.entryHigh)}',
                    color: AppColors.accent,
                  ),
                  _TradePlanTile(
                    label: '建議止蝕位 (2×ATR)',
                    value: '$currencySymbol${Formatters.price(plan.stopLoss)}',
                    color: palette.down,
                  ),
                  _TradePlanTile(
                    label: '止賺目標 1 (${plan.riskReward1.toStringAsFixed(1)}R)',
                    value: '$currencySymbol${Formatters.price(plan.takeProfit1)}',
                    color: palette.up,
                  ),
                  _TradePlanTile(
                    label: '止賺目標 2 (${plan.riskReward2.toStringAsFixed(1)}R)',
                    value: '$currencySymbol${Formatters.price(plan.takeProfit2)}',
                    color: palette.up,
                  ),
                ];
                return GridView.count(
                  crossAxisCount: wide ? 4 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: wide ? 2.1 : 2.3,
                  children: items,
                );
              },
            ),
            const SizedBox(height: 8),
            Text(
              plan.positionNote,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TradePlanTile extends StatelessWidget {
  const _TradePlanTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryScoresCard extends StatelessWidget {
  const _CategoryScoresCard({
    required this.analysis,
    required this.palette,
  });

  final CompositeAnalysis analysis;
  final MarketPalette palette;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '四大維度評分總覽',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            for (final cat in IndicatorCategory.values) ...[
              _CategoryBarRow(
                label: cat.label,
                score: analysis.categoryScores[cat] ?? 0.0,
                palette: palette,
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryBarRow extends StatelessWidget {
  const _CategoryBarRow({
    required this.label,
    required this.score,
    required this.palette,
  });

  final String label;
  final double score;
  final MarketPalette palette;

  @override
  Widget build(BuildContext context) {
    final color = score >= 15
        ? palette.up
        : (score <= -15 ? palette.down : AppColors.neutral);
    final fraction = ((score + 100.0) / 200.0).clamp(0.02, 1.0);
    return Row(
      children: [
        SizedBox(
          width: 68,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              backgroundColor: AppColors.surface,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 52,
          child: Text(
            Formatters.signedScore(score),
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _IndicatorsBreakdownSection extends StatelessWidget {
  const _IndicatorsBreakdownSection({
    required this.signals,
    required this.selectedCategory,
    required this.onSelectCategory,
    required this.palette,
  });

  final List<IndicatorSignal> signals;
  final IndicatorCategory? selectedCategory;
  final ValueChanged<IndicatorCategory?> onSelectCategory;
  final MarketPalette palette;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '全部技術指標逐項解析（${signals.length} 項）',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('全部'),
                    selected: selectedCategory == null,
                    onSelected: (_) => onSelectCategory(null),
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 6),
                  for (final cat in IndicatorCategory.values) ...[
                    ChoiceChip(
                      label: Text(cat.label),
                      selected: selectedCategory == cat,
                      onSelected: (_) => onSelectCategory(cat),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: signals.length,
              separatorBuilder: (_, __) => const Divider(height: 16),
              itemBuilder: (context, index) {
                final sig = signals[index];
                final sigColor = palette.forScore(sig.score);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            sig.name,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: sigColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            sig.signalLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: sigColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      sig.valueText,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      sig.rationale,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
