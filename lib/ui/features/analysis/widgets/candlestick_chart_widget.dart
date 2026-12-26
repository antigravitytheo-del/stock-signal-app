import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../domain/indicators/technical_analysis_engine.dart';
import '../../../../domain/models/analysis_models.dart';
import '../../../../domain/models/market_models.dart';
import '../../../core/app_theme.dart';

enum MainOverlayType {
  sma,
  ema,
  bollinger,
  ichimoku,
  superTrend,
  parabolicSar,
  vwap,
}

extension MainOverlayTypeX on MainOverlayType {
  String get label {
    switch (this) {
      case MainOverlayType.sma:
        return 'SMA';
      case MainOverlayType.ema:
        return 'EMA';
      case MainOverlayType.bollinger:
        return 'BOLL';
      case MainOverlayType.ichimoku:
        return '一目雲';
      case MainOverlayType.superTrend:
        return 'SuperTrend';
      case MainOverlayType.parabolicSar:
        return 'SAR';
      case MainOverlayType.vwap:
        return 'VWAP';
    }
  }
}

enum SubChartType {
  volume,
  macd,
  rsi,
  kdj,
  adx,
  obv,
  cmf,
  atr,
}

extension SubChartTypeX on SubChartType {
  String get label {
    switch (this) {
      case SubChartType.volume:
        return 'VOL';
      case SubChartType.macd:
        return 'MACD';
      case SubChartType.rsi:
        return 'RSI';
      case SubChartType.kdj:
        return 'KDJ';
      case SubChartType.adx:
        return 'ADX';
      case SubChartType.obv:
        return 'OBV';
      case SubChartType.cmf:
        return 'CMF';
      case SubChartType.atr:
        return 'ATR';
    }
  }
}

/// High-performance interactive candlestick + multi-overlay + synchronized
/// technical indicator subchart with pan, zoom, crosshair, and B/S markers.
class CandlestickChartWidget extends StatefulWidget {
  const CandlestickChartWidget({
    super.key,
    required this.snapshot,
    required this.markers,
    required this.palette,
    required this.initialVisibleBars,
  });

  final TechnicalIndicatorSnapshot snapshot;
  final List<HistoricalSignalMarker> markers;
  final MarketPalette palette;
  final int initialVisibleBars;

  @override
  State<CandlestickChartWidget> createState() => _CandlestickChartWidgetState();
}

class _CandlestickChartWidgetState extends State<CandlestickChartWidget> {
  final Set<MainOverlayType> _activeOverlays = {
    MainOverlayType.sma,
    MainOverlayType.bollinger,
  };
  SubChartType _subChart = SubChartType.macd;
  bool _showMarkers = true;

  late int _visibleCount;
  late int _endIndex; // inclusive
  int? _crosshairIndex;
  double _dragAccumulator = 0.0;
  int _scaleStartCount = 80;

  @override
  void initState() {
    super.initState();
    _resetViewport();
  }

  @override
  void didUpdateWidget(covariant CandlestickChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot.candles.length != widget.snapshot.candles.length ||
        oldWidget.initialVisibleBars != widget.initialVisibleBars) {
      _resetViewport();
    }
  }

  void _resetViewport() {
    final total = widget.snapshot.candles.length;
    _visibleCount = math.min(total, math.max(30, widget.initialVisibleBars));
    _endIndex = math.max(0, total - 1);
    _crosshairIndex = null;
  }

  void _zoomBy(int deltaBars) {
    final total = widget.snapshot.candles.length;
    setState(() {
      _visibleCount = (_visibleCount + deltaBars).clamp(24, math.max(24, math.min(200, total)));
      _endIndex = _endIndex.clamp(_visibleCount - 1, math.max(0, total - 1));
    });
  }

  @override
  Widget build(BuildContext context) {
    final candles = widget.snapshot.candles;
    if (candles.isEmpty) {
      return const SizedBox(
        height: 260,
        child: Center(child: Text('暫無 K 線數據')),
      );
    }

    final safeEnd = _endIndex.clamp(0, candles.length - 1);
    final startIndex = math.max(0, safeEnd - _visibleCount + 1);
    final activeIdx = (_crosshairIndex ?? safeEnd).clamp(0, candles.length - 1);
    final activeCandle = candles[activeIdx];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top OHLCV inspect bar + zoom controls
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      Text(
                        Formatters.shortDate(activeCandle.timestamp),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent,
                        ),
                      ),
                      _ohlcText('開', activeCandle.open),
                      _ohlcText('高', activeCandle.high),
                      _ohlcText('低', activeCandle.low),
                      _ohlcText(
                        '收',
                        activeCandle.close,
                        color: activeCandle.isBullish
                            ? widget.palette.up
                            : widget.palette.down,
                      ),
                      Text(
                        '量 ${Formatters.compactVolume(activeCandle.volume)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '放大 K 線',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.zoom_in, size: 18),
                  onPressed: () => _zoomBy(-15),
                ),
                IconButton(
                  tooltip: '縮小 K 線',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.zoom_out, size: 18),
                  onPressed: () => _zoomBy(15),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Main overlay toggle chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('買賣點'),
                    selected: _showMarkers,
                    onSelected: (v) => setState(() => _showMarkers = v),
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 6),
                  for (final overlay in MainOverlayType.values) ...[
                    FilterChip(
                      label: Text(overlay.label),
                      selected: _activeOverlays.contains(overlay),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _activeOverlays.add(overlay);
                          } else {
                            _activeOverlays.remove(overlay);
                          }
                        });
                      },
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Interactive Main + Subchart Canvas
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                const chartHeight = 320.0;
                const rightAxisWidth = 54.0;
                final plotWidth = math.max(100.0, width - rightAxisWidth);

                void updateCrosshair(double dx) {
                  final visibleLen = safeEnd - startIndex + 1;
                  final step = plotWidth / math.max(1, visibleLen);
                  final offsetBars = (dx / step).floor().clamp(0, visibleLen - 1);
                  setState(() {
                    _crosshairIndex = startIndex + offsetBars;
                  });
                }

                return GestureDetector(
                  onTapDown: (details) => updateCrosshair(details.localPosition.dx),
                  onLongPressMoveUpdate: (details) =>
                      updateCrosshair(details.localPosition.dx),
                  onLongPressEnd: (_) => setState(() => _crosshairIndex = null),
                  onScaleStart: (_) {
                    _scaleStartCount = _visibleCount;
                    _dragAccumulator = 0.0;
                  },
                  onScaleUpdate: (details) {
                    final total = candles.length;
                    if (details.pointerCount >= 2 && details.scale != 1.0) {
                      final nextCount = (_scaleStartCount / details.scale)
                          .round()
                          .clamp(24, math.max(24, math.min(200, total)))
                          .toInt();
                      setState(() {
                        _visibleCount = nextCount;
                        _endIndex = _endIndex.clamp(
                          _visibleCount - 1,
                          math.max(0, total - 1),
                        );
                      });
                    } else {
                      final barWidth = plotWidth / math.max(1, _visibleCount);
                      _dragAccumulator += details.focalPointDelta.dx;
                      final shiftBars = (_dragAccumulator / barWidth).truncate();
                      if (shiftBars != 0) {
                        _dragAccumulator -= shiftBars * barWidth;
                        setState(() {
                          _endIndex = (_endIndex - shiftBars).clamp(
                            math.min(_visibleCount - 1, total - 1),
                            total - 1,
                          );
                        });
                      }
                    }
                  },
                  child: SizedBox(
                    width: width,
                    height: chartHeight,
                    child: CustomPaint(
                      painter: _FinancialChartPainter(
                        snapshot: widget.snapshot,
                        markers: _showMarkers ? widget.markers : const [],
                        overlays: _activeOverlays,
                        subChart: _subChart,
                        palette: widget.palette,
                        startIndex: startIndex,
                        endIndex: safeEnd,
                        crosshairIndex: _crosshairIndex,
                        rightAxisWidth: rightAxisWidth,
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),

            // Subchart selector row
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const Text(
                    '副圖指標：',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  for (final sub in SubChartType.values) ...[
                    ChoiceChip(
                      label: Text(sub.label),
                      selected: _subChart == sub,
                      onSelected: (_) => setState(() => _subChart = sub),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ohlcText(String label, double value, {Color? color}) {
    return Text(
      '$label ${Formatters.price(value)}',
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: color ?? AppColors.textPrimary,
      ),
    );
  }
}

class _FinancialChartPainter extends CustomPainter {
  _FinancialChartPainter({
    required this.snapshot,
    required this.markers,
    required this.overlays,
    required this.subChart,
    required this.palette,
    required this.startIndex,
    required this.endIndex,
    required this.crosshairIndex,
    required this.rightAxisWidth,
  });

  final TechnicalIndicatorSnapshot snapshot;
  final List<HistoricalSignalMarker> markers;
  final Set<MainOverlayType> overlays;
  final SubChartType subChart;
  final MarketPalette palette;
  final int startIndex;
  final int endIndex;
  final int? crosshairIndex;
  final double rightAxisWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final candles = snapshot.candles;
    final visibleLen = endIndex - startIndex + 1;
    if (visibleLen <= 0) return;

    final plotWidth = size.width - rightAxisWidth;
    final mainTop = 10.0;
    final mainBottom = size.height * 0.66;
    final subTop = mainBottom + 18.0;
    final subBottom = size.height - 18.0;

    final gridPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.45)
      ..strokeWidth = 0.7;

    // Price range across visible candles & overlays
    double minPrice = double.infinity;
    double maxPrice = -double.infinity;
    for (int i = startIndex; i <= endIndex; i++) {
      final c = candles[i];
      if (c.low < minPrice) minPrice = c.low;
      if (c.high > maxPrice) maxPrice = c.high;
      if (overlays.contains(MainOverlayType.bollinger)) {
        final bu = snapshot.bollinger.upper[i];
        final bl = snapshot.bollinger.lower[i];
        if (bu != null && bu > maxPrice) maxPrice = bu;
        if (bl != null && bl < minPrice) minPrice = bl;
      }
      if (overlays.contains(MainOverlayType.superTrend)) {
        final st = snapshot.superTrend.line[i];
        if (st != null) {
          if (st > maxPrice) maxPrice = st;
          if (st < minPrice) minPrice = st;
        }
      }
    }
    if (!minPrice.isFinite || !maxPrice.isFinite) return;
    final pad = math.max((maxPrice - minPrice) * 0.08, maxPrice * 0.01);
    minPrice -= pad;
    maxPrice += pad;
    final priceSpan = math.max(1e-6, maxPrice - minPrice);

    double xFor(int idx) {
      final pos = idx - startIndex;
      final step = plotWidth / visibleLen;
      return pos * step + step * 0.5;
    }

    double yForPrice(double p) =>
        mainBottom - ((p - minPrice) / priceSpan) * (mainBottom - mainTop);

    // Draw horizontal grid & price labels
    const gridRows = 4;
    for (int r = 0; r <= gridRows; r++) {
      final y = mainTop + (mainBottom - mainTop) * (r / gridRows);
      canvas.drawLine(Offset(0, y), Offset(plotWidth, y), gridPaint);
      final priceVal = maxPrice - priceSpan * (r / gridRows);
      _drawText(
        canvas,
        Formatters.price(priceVal),
        Offset(plotWidth + 4, y - 6),
        AppColors.textMuted,
        10,
      );
    }

    // Divider line between main and subchart
    canvas.drawLine(
      Offset(0, subTop - 6),
      Offset(size.width, subTop - 6),
      Paint()
        ..color = AppColors.border
        ..strokeWidth = 1.0,
    );

    // Ichimoku cloud fill first so candles render cleanly on top
    if (overlays.contains(MainOverlayType.ichimoku)) {
      _drawIchimokuCloud(canvas, xFor, yForPrice);
    }

    // Bollinger fill & lines
    if (overlays.contains(MainOverlayType.bollinger)) {
      _drawLineSeries(canvas, snapshot.bollinger.upper, xFor, yForPrice,
          AppColors.accent.withValues(alpha: 0.7), 1.0);
      _drawLineSeries(canvas, snapshot.bollinger.middle, xFor, yForPrice,
          AppColors.gold.withValues(alpha: 0.7), 1.0);
      _drawLineSeries(canvas, snapshot.bollinger.lower, xFor, yForPrice,
          AppColors.accent.withValues(alpha: 0.7), 1.0);
    }

    // Candlesticks
    final step = plotWidth / visibleLen;
    final bodyWidth = (step * 0.64).clamp(1.6, 12.0);
    for (int i = startIndex; i <= endIndex; i++) {
      final c = candles[i];
      final x = xFor(i);
      final color = c.isBullish ? palette.up : palette.down;
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1.1;

      canvas.drawLine(
        Offset(x, yForPrice(c.high)),
        Offset(x, yForPrice(c.low)),
        paint,
      );

      final yOpen = yForPrice(c.open);
      final yClose = yForPrice(c.close);
      final top = math.min(yOpen, yClose);
      final height = math.max(1.2, (yOpen - yClose).abs());
      canvas.drawRect(
        Rect.fromLTWH(x - bodyWidth / 2, top, bodyWidth, height),
        Paint()..color = color,
      );
    }

    // Moving average & trend overlays
    if (overlays.contains(MainOverlayType.sma)) {
      _drawLineSeries(canvas, snapshot.sma5, xFor, yForPrice, const Color(0xFFFDE047), 1.0);
      _drawLineSeries(canvas, snapshot.sma20, xFor, yForPrice, const Color(0xFF38BDF8), 1.2);
      _drawLineSeries(canvas, snapshot.sma50, xFor, yForPrice, const Color(0xFFC084FC), 1.3);
      _drawLineSeries(canvas, snapshot.sma200, xFor, yForPrice, const Color(0xFFFB923C), 1.4);
    }
    if (overlays.contains(MainOverlayType.ema)) {
      _drawLineSeries(canvas, snapshot.ema12, xFor, yForPrice, const Color(0xFF2DD4BF), 1.2);
      _drawLineSeries(canvas, snapshot.ema26, xFor, yForPrice, const Color(0xFFF472B6), 1.2);
    }
    if (overlays.contains(MainOverlayType.vwap)) {
      _drawLineSeries(canvas, snapshot.vwap, xFor, yForPrice, const Color(0xFFE879F9), 1.4);
    }
    if (overlays.contains(MainOverlayType.superTrend)) {
      _drawSuperTrend(canvas, xFor, yForPrice);
    }
    if (overlays.contains(MainOverlayType.parabolicSar)) {
      for (int i = startIndex; i <= endIndex; i++) {
        final s = snapshot.sar.sar[i];
        if (s == null) continue;
        final color = snapshot.sar.isUpTrend[i] ? palette.up : palette.down;
        canvas.drawCircle(
          Offset(xFor(i), yForPrice(s)),
          2.0,
          Paint()..color = color,
        );
      }
    }

    // Historical Buy / Sell markers
    for (final m in markers) {
      if (m.index < startIndex || m.index > endIndex) continue;
      final x = xFor(m.index);
      final c = candles[m.index];
      final y = m.isBuy ? yForPrice(c.low) + 12 : yForPrice(c.high) - 12;
      final color = m.isBuy ? palette.up : palette.down;

      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, y.clamp(mainTop + 8, mainBottom - 8)), width: 16, height: 14),
        const Radius.circular(4),
      );
      canvas.drawRRect(badgeRect, Paint()..color = color);
      _drawText(
        canvas,
        m.isBuy ? 'B' : 'S',
        Offset(x - 3.5, badgeRect.top + 1.5),
        Colors.white,
        9.5,
        bold: true,
      );
    }

    // Subchart drawing
    _paintSubChart(canvas, plotWidth, subTop, subBottom, xFor, bodyWidth);

    // Date labels along bottom
    final dateTicks = [
      startIndex,
      startIndex + visibleLen ~/ 3,
      startIndex + (visibleLen * 2) ~/ 3,
      endIndex,
    ];
    for (final idx in dateTicks.toSet()) {
      if (idx < 0 || idx >= candles.length) continue;
      final x = xFor(idx).clamp(0.0, plotWidth - 34.0);
      _drawText(
        canvas,
        Formatters.monthDay(candles[idx].timestamp),
        Offset(x, size.height - 13),
        AppColors.textMuted,
        9.5,
      );
    }

    // Crosshair vertical guide
    if (crosshairIndex != null &&
        crosshairIndex! >= startIndex &&
        crosshairIndex! <= endIndex) {
      final cx = xFor(crosshairIndex!);
      final cy = yForPrice(candles[crosshairIndex!].close);
      final crossPaint = Paint()
        ..color = AppColors.accent.withValues(alpha: 0.7)
        ..strokeWidth = 0.9;
      canvas.drawLine(Offset(cx, mainTop), Offset(cx, subBottom), crossPaint);
      canvas.drawLine(Offset(0, cy), Offset(plotWidth, cy), crossPaint);
    }
  }

  void _drawIchimokuCloud(
    Canvas canvas,
    double Function(int) xFor,
    double Function(double) yForPrice,
  ) {
    for (int i = startIndex + 1; i <= endIndex; i++) {
      final a1 = snapshot.ichimoku.senkouA[i - 1];
      final b1 = snapshot.ichimoku.senkouB[i - 1];
      final a2 = snapshot.ichimoku.senkouA[i];
      final b2 = snapshot.ichimoku.senkouB[i];
      if (a1 == null || b1 == null || a2 == null || b2 == null) continue;
      final path = Path()
        ..moveTo(xFor(i - 1), yForPrice(a1))
        ..lineTo(xFor(i), yForPrice(a2))
        ..lineTo(xFor(i), yForPrice(b2))
        ..lineTo(xFor(i - 1), yForPrice(b1))
        ..close();
      final fillColor = (a2 >= b2 ? palette.up : palette.down).withValues(alpha: 0.14);
      canvas.drawPath(path, Paint()..color = fillColor);
    }
  }

  void _drawSuperTrend(
    Canvas canvas,
    double Function(int) xFor,
    double Function(double) yForPrice,
  ) {
    for (int i = startIndex + 1; i <= endIndex; i++) {
      final p1 = snapshot.superTrend.line[i - 1];
      final p2 = snapshot.superTrend.line[i];
      if (p1 == null || p2 == null) continue;
      if (snapshot.superTrend.isUpTrend[i] != snapshot.superTrend.isUpTrend[i - 1]) {
        continue;
      }
      final color = snapshot.superTrend.isUpTrend[i] ? palette.up : palette.down;
      canvas.drawLine(
        Offset(xFor(i - 1), yForPrice(p1)),
        Offset(xFor(i), yForPrice(p2)),
        Paint()
          ..color = color
          ..strokeWidth = 1.8,
      );
    }
  }

  void _drawLineSeries(
    Canvas canvas,
    List<double?> series,
    double Function(int) xFor,
    double Function(double) yFor,
    Color color,
    double strokeWidth,
  ) {
    final path = Path();
    bool started = false;
    for (int i = startIndex; i <= endIndex; i++) {
      final v = series[i];
      if (v == null || !v.isFinite) {
        started = false;
        continue;
      }
      final pt = Offset(xFor(i), yFor(v));
      if (!started) {
        path.moveTo(pt.dx, pt.dy);
        started = true;
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
  }

  void _paintSubChart(
    Canvas canvas,
    double plotWidth,
    double top,
    double bottom,
    double Function(int) xFor,
    double barWidth,
  ) {
    final h = math.max(10.0, bottom - top);
    _drawText(canvas, subChart.label, Offset(4, top - 2), AppColors.accent, 10, bold: true);

    switch (subChart) {
      case SubChartType.volume:
        double maxVol = 1.0;
        for (int i = startIndex; i <= endIndex; i++) {
          if (snapshot.candles[i].volume > maxVol) {
            maxVol = snapshot.candles[i].volume;
          }
        }
        for (int i = startIndex; i <= endIndex; i++) {
          final c = snapshot.candles[i];
          final barH = (c.volume / maxVol) * h;
          final color = (c.isBullish ? palette.up : palette.down).withValues(alpha: 0.65);
          canvas.drawRect(
            Rect.fromLTWH(xFor(i) - barWidth / 2, bottom - barH, barWidth, barH),
            Paint()..color = color,
          );
        }
        _drawText(canvas, Formatters.compactVolume(maxVol), Offset(plotWidth + 4, top), AppColors.textMuted, 9.5);
        break;

      case SubChartType.macd:
        double maxAbs = 0.01;
        for (int i = startIndex; i <= endIndex; i++) {
          for (final v in [snapshot.macd.dif[i], snapshot.macd.dea[i], snapshot.macd.histogram[i]]) {
            if (v != null && v.abs() > maxAbs) maxAbs = v.abs();
          }
        }
        double yFor(double v) => top + h * 0.5 - (v / maxAbs) * (h * 0.45);
        final zeroY = yFor(0);
        canvas.drawLine(
          Offset(0, zeroY),
          Offset(plotWidth, zeroY),
          Paint()..color = AppColors.border..strokeWidth = 0.7,
        );
        for (int i = startIndex; i <= endIndex; i++) {
          final hist = snapshot.macd.histogram[i];
          if (hist == null) continue;
          final y = yFor(hist);
          canvas.drawRect(
            Rect.fromLTRB(
              xFor(i) - barWidth * 0.4,
              math.min(zeroY, y),
              xFor(i) + barWidth * 0.4,
              math.max(zeroY, y),
            ),
            Paint()..color = (hist >= 0 ? palette.up : palette.down).withValues(alpha: 0.7),
          );
        }
        _drawLineSeries(canvas, snapshot.macd.dif, xFor, yFor, AppColors.accent, 1.2);
        _drawLineSeries(canvas, snapshot.macd.dea, xFor, yFor, AppColors.gold, 1.2);
        _drawText(canvas, maxAbs.toStringAsFixed(2), Offset(plotWidth + 4, top), AppColors.textMuted, 9.5);
        break;

      case SubChartType.rsi:
        double yFor(double v) => bottom - (v.clamp(0.0, 100.0) / 100.0) * h;
        for (final level in [30.0, 50.0, 70.0]) {
          final y = yFor(level);
          canvas.drawLine(
            Offset(0, y),
            Offset(plotWidth, y),
            Paint()..color = AppColors.border.withValues(alpha: 0.6)..strokeWidth = 0.7,
          );
        }
        _drawLineSeries(canvas, snapshot.rsi14, xFor, yFor, AppColors.purple, 1.4);
        _drawLineSeries(canvas, snapshot.rsi6, xFor, yFor, AppColors.gold, 1.0);
        _drawText(canvas, '70', Offset(plotWidth + 4, yFor(70) - 5), AppColors.textMuted, 9.5);
        _drawText(canvas, '30', Offset(plotWidth + 4, yFor(30) - 5), AppColors.textMuted, 9.5);
        break;

      case SubChartType.kdj:
        double yFor(double v) => bottom - ((v.clamp(-10.0, 110.0) + 10.0) / 120.0) * h;
        _drawLineSeries(canvas, snapshot.kdj.k, xFor, yFor, AppColors.accent, 1.2);
        _drawLineSeries(canvas, snapshot.kdj.d, xFor, yFor, AppColors.gold, 1.2);
        _drawLineSeries(canvas, snapshot.kdj.j, xFor, yFor, AppColors.purple, 1.1);
        _drawText(canvas, '80', Offset(plotWidth + 4, yFor(80) - 5), AppColors.textMuted, 9.5);
        _drawText(canvas, '20', Offset(plotWidth + 4, yFor(20) - 5), AppColors.textMuted, 9.5);
        break;

      case SubChartType.adx:
        double yFor(double v) => bottom - (v.clamp(0.0, 80.0) / 80.0) * h;
        final y25 = yFor(25);
        canvas.drawLine(
          Offset(0, y25),
          Offset(plotWidth, y25),
          Paint()..color = AppColors.gold.withValues(alpha: 0.45)..strokeWidth = 0.8,
        );
        _drawLineSeries(canvas, snapshot.adx.adx, xFor, yFor, AppColors.gold, 1.4);
        _drawLineSeries(canvas, snapshot.adx.plusDi, xFor, yFor, palette.up, 1.1);
        _drawLineSeries(canvas, snapshot.adx.minusDi, xFor, yFor, palette.down, 1.1);
        _drawText(canvas, '25', Offset(plotWidth + 4, y25 - 5), AppColors.textMuted, 9.5);
        break;

      case SubChartType.obv:
        _paintAutoScaledSeries(
          canvas,
          plotWidth,
          top,
          bottom,
          xFor,
          snapshot.obv.obv.map<double?>((e) => e).toList(growable: false),
          AppColors.accent,
          secondary: snapshot.obv.obvMa20,
          secondaryColor: AppColors.gold,
        );
        break;

      case SubChartType.cmf:
        double yFor(double v) => top + h * 0.5 - (v.clamp(-0.6, 0.6) / 0.6) * (h * 0.45);
        final z = yFor(0);
        canvas.drawLine(Offset(0, z), Offset(plotWidth, z), Paint()..color = AppColors.border..strokeWidth = 0.7);
        _drawLineSeries(canvas, snapshot.cmf, xFor, yFor, palette.up, 1.4);
        _drawText(canvas, '0.0', Offset(plotWidth + 4, z - 5), AppColors.textMuted, 9.5);
        break;

      case SubChartType.atr:
        _paintAutoScaledSeries(
          canvas,
          plotWidth,
          top,
          bottom,
          xFor,
          snapshot.atr14,
          AppColors.gold,
        );
        break;
    }
  }

  void _paintAutoScaledSeries(
    Canvas canvas,
    double plotWidth,
    double top,
    double bottom,
    double Function(int) xFor,
    List<double?> primary,
    Color primaryColor, {
    List<double?>? secondary,
    Color? secondaryColor,
  }) {
    double lo = double.infinity;
    double hi = -double.infinity;
    for (int i = startIndex; i <= endIndex; i++) {
      final a = primary[i];
      if (a != null) {
        if (a < lo) lo = a;
        if (a > hi) hi = a;
      }
      final b = secondary?[i];
      if (b != null) {
        if (b < lo) lo = b;
        if (b > hi) hi = b;
      }
    }
    if (!lo.isFinite || !hi.isFinite) return;
    final span = math.max(1e-6, hi - lo);
    double yFor(double v) => bottom - ((v - lo) / span) * (bottom - top);
    _drawLineSeries(canvas, primary, xFor, yFor, primaryColor, 1.3);
    if (secondary != null && secondaryColor != null) {
      _drawLineSeries(canvas, secondary, xFor, yFor, secondaryColor, 1.0);
    }
    _drawText(canvas, Formatters.compactVolume(hi), Offset(plotWidth + 4, top), AppColors.textMuted, 9.5);
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset,
    Color color,
    double size, {
    bool bold = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _FinancialChartPainter oldDelegate) => true;
}
