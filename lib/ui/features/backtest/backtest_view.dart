import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/models/analysis_models.dart';
import '../../../domain/models/backtest_models.dart';
import '../../../domain/models/market_models.dart';
import '../../core/app_controller.dart';
import '../../core/app_theme.dart';
import 'backtest_view_model.dart';

class BacktestView extends StatefulWidget {
  const BacktestView({super.key, required this.appController});

  final AppController appController;

  @override
  State<BacktestView> createState() => _BacktestViewState();
}

class _BacktestViewState extends State<BacktestView> {
  late final BacktestViewModel _vm;

  @override
  void initState() {
    super.initState();
    _vm = BacktestViewModel(appController: widget.appController);
    _vm.runBacktest();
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
        final stock = widget.appController.selectedStock;
        final palette = widget.appController.palette;
        final result = _vm.result;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '歷史回測・${stock.symbol}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                Text(
                  '策略：${widget.appController.strategy.preset.label}（次日開盤成交，無前視偏差）',
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: '重新回測',
                icon: const Icon(Icons.play_arrow),
                onPressed: () => _vm.runBacktest(forceReloadData: true),
              ),
            ],
          ),
          body: _vm.isLoading && result == null
              ? const Center(child: CircularProgressIndicator())
              : result == null
                  ? Center(child: Text(_vm.error ?? '尚無回測結果'))
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                          children: [
                            _BacktestControlsCard(
                              config: _vm.config,
                              onChanged: _vm.updateConfig,
                            ),
                            const SizedBox(height: 12),
                            _BacktestMetricsGrid(
                              result: result,
                              palette: palette,
                              currencySymbol: stock.market.currencySymbol,
                            ),
                            const SizedBox(height: 12),
                            _EquityCurveCard(
                              equityCurve: result.equityCurve,
                              palette: palette,
                            ),
                            const SizedBox(height: 12),
                            _TradeLogCard(
                              trades: result.trades,
                              palette: palette,
                              currencySymbol: stock.market.currencySymbol,
                            ),
                          ],
                        ),
                      ),
                    ),
        );
      },
    );
  }
}

class _BacktestControlsCard extends StatelessWidget {
  const _BacktestControlsCard({
    required this.config,
    required this.onChanged,
  });

  final BacktestConfig config;
  final ValueChanged<BacktestConfig> onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '回測參數設定',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('初始本金：', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                for (final cap in [100000.0, 500000.0, 1000000.0])
                  ChoiceChip(
                    label: Text('${(cap / 10000).toStringAsFixed(0)}萬'),
                    selected: config.initialCapital == cap,
                    onSelected: (_) => onChanged(config.copyWith(initialCapital: cap)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('雙邊手續費：', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                for (final fee in [0.0005, 0.001, 0.0025])
                  ChoiceChip(
                    label: Text('${(fee * 100).toStringAsFixed(2)}%'),
                    selected: config.commissionRate == fee,
                    onSelected: (_) => onChanged(config.copyWith(commissionRate: fee)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('啟用 2×ATR 自動止蝕保護', style: TextStyle(fontSize: 13)),
              value: config.useAtrStopLoss,
              onChanged: (v) => onChanged(config.copyWith(useAtrStopLoss: v)),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('啟用 3.5×ATR 自動止賺鎖利', style: TextStyle(fontSize: 13)),
              value: config.useAtrTakeProfit,
              onChanged: (v) => onChanged(config.copyWith(useAtrTakeProfit: v)),
            ),
          ],
        ),
      ),
    );
  }
}

class _BacktestMetricsGrid extends StatelessWidget {
  const _BacktestMetricsGrid({
    required this.result,
    required this.palette,
    required this.currencySymbol,
  });

  final BacktestResult result;
  final MarketPalette palette;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth > 620 ? 4 : 2;
        return GridView.count(
          crossAxisCount: cols,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: cols == 4 ? 2.0 : 2.1,
          children: [
            _MetricCard(
              title: '策略總回報率',
              value: Formatters.signedPct(result.totalReturnPct),
              subtitle: '期末 $currencySymbol${Formatters.compactVolume(result.finalEquity)}',
              color: palette.forDelta(result.totalReturnPct),
            ),
            _MetricCard(
              title: '買入持有基準',
              value: Formatters.signedPct(result.buyHoldReturnPct),
              subtitle:
                  '超額 ${Formatters.signedPct(result.totalReturnPct - result.buyHoldReturnPct)}',
              color: palette.forDelta(result.buyHoldReturnPct),
            ),
            _MetricCard(
              title: '交易勝率',
              value: '${result.winRatePct.toStringAsFixed(1)}%',
              subtitle: '${result.winningTrades}勝 / ${result.losingTrades}負（共${result.totalTrades}次）',
              color: result.winRatePct >= 50 ? palette.up : AppColors.neutral,
            ),
            _MetricCard(
              title: '最大回撤 (MDD)',
              value: '-${result.maxDrawdownPct.toStringAsFixed(2)}%',
              subtitle: '盈虧比 ${result.profitFactor.toStringAsFixed(2)} · 夏普 ${result.sharpeRatio.toStringAsFixed(2)}',
              color: result.maxDrawdownPct > 20 ? palette.down : AppColors.accent,
            ),
          ],
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.color,
  });

  final String title;
  final String value;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _EquityCurveCard extends StatelessWidget {
  const _EquityCurveCard({
    required this.equityCurve,
    required this.palette,
  });

  final List<EquityPoint> equityCurve;
  final MarketPalette palette;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  '資金曲線對比',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                const _LegendDot(color: AppColors.accent, label: '技術訊號策略'),
                const SizedBox(width: 12),
                const _LegendDot(color: AppColors.gold, label: '買入持有'),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 190,
              width: double.infinity,
              child: equityCurve.length < 2
                  ? const Center(child: Text('資料不足無法繪製曲線'))
                  : CustomPaint(
                      painter: _EquityCurvePainter(equityCurve: equityCurve),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
      ],
    );
  }
}

class _EquityCurvePainter extends CustomPainter {
  _EquityCurvePainter({required this.equityCurve});

  final List<EquityPoint> equityCurve;

  @override
  void paint(Canvas canvas, Size size) {
    const rightAxis = 52.0;
    const bottomAxis = 18.0;
    final plotW = size.width - rightAxis;
    final plotH = size.height - bottomAxis - 8;

    double minEq = double.infinity;
    double maxEq = -double.infinity;
    for (final p in equityCurve) {
      minEq = math.min(minEq, math.min(p.strategyEquity, p.buyHoldEquity));
      maxEq = math.max(maxEq, math.max(p.strategyEquity, p.buyHoldEquity));
    }
    final pad = math.max((maxEq - minEq) * 0.08, 100.0);
    minEq -= pad;
    maxEq += pad;
    final span = math.max(1.0, maxEq - minEq);

    double xFor(int idx) => (idx / (equityCurve.length - 1)) * plotW;
    double yFor(double v) => 8 + plotH - ((v - minEq) / span) * plotH;

    final gridPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.45)
      ..strokeWidth = 0.7;

    for (int r = 0; r <= 3; r++) {
      final y = 8 + plotH * (r / 3);
      canvas.drawLine(Offset(0, y), Offset(plotW, y), gridPaint);
      final val = maxEq - span * (r / 3);
      final tp = TextPainter(
        text: TextSpan(
          text: Formatters.compactVolume(val),
          style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(plotW + 4, y - 5));
    }

    final bhPath = Path();
    final stratPath = Path();
    for (int i = 0; i < equityCurve.length; i++) {
      final x = xFor(i);
      final yBh = yFor(equityCurve[i].buyHoldEquity);
      final ySt = yFor(equityCurve[i].strategyEquity);
      if (i == 0) {
        bhPath.moveTo(x, yBh);
        stratPath.moveTo(x, ySt);
      } else {
        bhPath.lineTo(x, yBh);
        stratPath.lineTo(x, ySt);
      }
    }

    canvas.drawPath(
      bhPath,
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawPath(
      stratPath,
      Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  @override
  bool shouldRepaint(covariant _EquityCurvePainter oldDelegate) => true;
}

class _TradeLogCard extends StatelessWidget {
  const _TradeLogCard({
    required this.trades,
    required this.palette,
    required this.currencySymbol,
  });

  final List<TradeRecord> trades;
  final MarketPalette palette;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '歷史模擬買賣紀錄（${trades.length} 筆）',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (trades.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  '此期間未觸發符合門檻的完整交易，可於「策略設定」調整入市／出市門檻。',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: trades.length,
                separatorBuilder: (_, __) => const Divider(height: 14),
                itemBuilder: (context, idx) {
                  final t = trades[idx];
                  final retColor = palette.forDelta(t.returnPct);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${Formatters.shortDate(t.entryDate)} → ${Formatters.shortDate(t.exitDate)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            Formatters.signedPct(t.returnPct),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: retColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '買入 $currencySymbol${Formatters.price(t.entryPrice)} → 賣出 $currencySymbol${Formatters.price(t.exitPrice)} · 持倉 ${t.holdingDays} 交易日',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '入市：${t.entryReason} ｜ 出市：${t.exitReason}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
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
