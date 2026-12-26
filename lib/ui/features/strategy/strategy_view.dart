import 'package:flutter/material.dart';

import '../../../domain/models/analysis_models.dart';
import '../../core/app_controller.dart';
import '../../core/app_theme.dart';

class StrategyView extends StatelessWidget {
  const StrategyView({super.key, required this.appController});

  final AppController appController;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appController,
      builder: (context, _) {
        final strategy = appController.strategy;

        return Scaffold(
          appBar: AppBar(
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '策略與指標權重設定',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                Text(
                  '更改即時生效並自動儲存在本機裝置',
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: appController.resetDefaults,
                child: const Text('重設預設'),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                children: [
                  // 1. Preset selector
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '交易風格預設',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final preset in [
                                StrategyPreset.balanced,
                                StrategyPreset.shortTermSwing,
                                StrategyPreset.longTermTrend,
                                StrategyPreset.meanReversion,
                              ])
                                ChoiceChip(
                                  label: Text(preset.label),
                                  selected: strategy.preset == preset,
                                  onSelected: (_) => appController.updateStrategy(
                                    StrategyConfig.fromPreset(preset),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            strategy.preset.description,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2. Category Weight Sliders
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '四大類指標權重調整',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 8),
                          for (final cat in IndicatorCategory.values)
                            _WeightSliderRow(
                              label: cat.label,
                              value: strategy.categoryWeights[cat] ?? 0.25,
                              onChanged: (v) {
                                final updatedWeights =
                                    Map<IndicatorCategory, double>.from(
                                  strategy.categoryWeights,
                                )..[cat] = v;
                                appController.updateStrategy(
                                  strategy.copyWith(
                                    preset: StrategyPreset.custom,
                                    categoryWeights: updatedWeights,
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 3. Entry / Exit Threshold Sliders
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '入市／出市訊號觸發門檻',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 8),
                          _ThresholdSliderRow(
                            label: '建議入市分數門檻',
                            value: strategy.buyThreshold,
                            min: 10,
                            max: 45,
                            display: '+${strategy.buyThreshold.toStringAsFixed(0)} 分',
                            onChanged: (v) => appController.updateStrategy(
                              strategy.copyWith(
                                preset: StrategyPreset.custom,
                                buyThreshold: v,
                              ),
                            ),
                          ),
                          _ThresholdSliderRow(
                            label: '建議出市分數門檻',
                            value: strategy.sellThreshold.abs(),
                            min: 10,
                            max: 45,
                            display: '-${strategy.sellThreshold.abs().toStringAsFixed(0)} 分',
                            onChanged: (v) => appController.updateStrategy(
                              strategy.copyWith(
                                preset: StrategyPreset.custom,
                                sellThreshold: -v,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 4. Color Convention Preference
                  Card(
                    child: SwitchListTile.adaptive(
                      title: const Text(
                        '漲跌顏色慣例：綠升紅跌（港美股標準）',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        appController.greenUpConvention
                            ? '目前：綠色代表上升／買入，紅色代表下跌／賣出'
                            : '目前：紅色代表上升／買入，綠色代表下跌／賣出（中台慣例）',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      value: appController.greenUpConvention,
                      onChanged: appController.setGreenUpConvention,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 5. Individual Indicator Switches (All 24 items)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '啟用的技術指標開關（已啟用 ${strategy.enabledIndicators.length}/${IndicatorId.values.length}）',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 8),
                          for (final cat in IndicatorCategory.values) ...[
                            Padding(
                              padding: const EdgeInsets.only(top: 8, bottom: 4),
                              child: Text(
                                cat.label,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                            for (final id in IndicatorId.values
                                .where((e) => e.category == cat))
                              SwitchListTile.adaptive(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(id.label, style: const TextStyle(fontSize: 13)),
                                value: strategy.enabledIndicators.contains(id),
                                onChanged: (enabled) {
                                  final updated =
                                      Set<IndicatorId>.from(strategy.enabledIndicators);
                                  if (enabled) {
                                    updated.add(id);
                                  } else if (updated.length > 1) {
                                    updated.remove(id);
                                  }
                                  appController.updateStrategy(
                                    strategy.copyWith(
                                      preset: StrategyPreset.custom,
                                      enabledIndicators: updated,
                                    ),
                                  );
                                },
                              ),
                          ],
                        ],
                      ),
                    ),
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

class _WeightSliderRow extends StatelessWidget {
  const _WeightSliderRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 68,
          child: Text(label, style: const TextStyle(fontSize: 12)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(0.05, 0.70),
            min: 0.05,
            max: 0.70,
            divisions: 13,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            '${(value * 100).round()}%',
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _ThresholdSliderRow extends StatelessWidget {
  const _ThresholdSliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 112,
          child: Text(label, style: const TextStyle(fontSize: 12)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: (max - min).round(),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 56,
          child: Text(
            display,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.accent,
            ),
          ),
        ),
      ],
    );
  }
}
