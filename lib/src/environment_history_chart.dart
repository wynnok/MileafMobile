import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'copy/vehicle_detail.dart' as copy;
import 'design/components/components.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'vehicle_detail.dart';

/// OX-A08 温度历史曲线：车内与车外共用同一温标，两条序列各自成段。
///
/// 断点只取服务端 gaps；车内缺值不连车外、车外缺值不连车内，也不插值。
class EnvironmentHistoryChart extends StatelessWidget {
  const EnvironmentHistoryChart({
    super.key,
    required this.series,
    required this.selectedAt,
    required this.onSelect,
    required this.tickLabels,
    this.semanticsLabel,
    this.height,
  });

  final EnvironmentSeries series;
  final DateTime selectedAt;
  final ValueChanged<DateTime> onSelect;
  final List<String> Function(List<DateTime> ticks) tickLabels;
  final String? semanticsLabel;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final large = MileafLayout.largeText(context);
    final chartHeight =
        height ?? (large ? 240.0 : MileafSpace.detailChartHeight);
    final axisStyle = type.caption.copyWith(color: colors.textFaint);
    final scaler = MediaQuery.textScalerOf(context);
    final domain = temperatureDomain(series);
    final labels = temperatureAxisLabels(domain);
    final axisPad = _axisPad(labels, axisStyle, scaler);
    final line = MileafDataDomain.climate.strong(colors);
    final selectedIndex = nearestEnvironmentIndex(series.samples, selectedAt);
    final previous = previousEnvironmentIndex(series.samples, selectedIndex);
    final next = nextEnvironmentIndex(series.samples, selectedIndex);

    void pick(double dx, double width) {
      final plotWidth = math.max(1.0, width - axisPad);
      final fraction = (dx / plotWidth).clamp(0.0, 1.0);
      final total = series.to.difference(series.from).inMicroseconds;
      final at = series.from.add(
        Duration(microseconds: (total * fraction).round()),
      );
      onSelect(at);
    }

    return Semantics(
      container: true,
      label: semanticsLabel ?? copy.chartLabel,
      onIncrease: next == null ? null : () => onSelect(series.samples[next].at),
      onDecrease: previous == null
          ? null
          : () => onSelect(series.samples[previous].at),
      child: Focus(
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
            return KeyEventResult.ignored;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft &&
              previous != null) {
            onSelect(series.samples[previous].at);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowRight &&
              next != null) {
            onSelect(series.samples[next].at);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: MileafFocusRing(
          child: LayoutBuilder(
            builder: (context, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (position) =>
                  pick(position.localPosition.dx, box.maxWidth),
              onHorizontalDragStart: (details) =>
                  pick(details.localPosition.dx, box.maxWidth),
              onHorizontalDragUpdate: (details) =>
                  pick(details.localPosition.dx, box.maxWidth),
              child: SizedBox(
                height: chartHeight,
                width: double.infinity,
                child: CustomPaint(
                  size: Size(box.maxWidth, chartHeight),
                  painter: _EnvironmentHistoryPainter(
                    series: series,
                    selectedAt: selectedAt,
                    domain: domain,
                    axisLabels: labels,
                    axisPad: axisPad,
                    axisStyle: axisStyle,
                    textScaler: scaler,
                    colors: colors,
                    line: line,
                    tickLabels: tickLabels,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

double _axisPad(List<String> labels, TextStyle style, TextScaler scaler) {
  var widest = 0.0;
  for (final label in labels) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    widest = math.max(widest, painter.width);
    painter.dispose();
  }
  return widest + MileafSpace.s8;
}

Size _measureAxis(String text, TextStyle style, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final size = painter.size;
  painter.dispose();
  return size;
}

/// 用 PathMetrics 沿折线切出虚线：只在同一连续段内画，跨断点不连线。
Path _dashPath(Path source, List<double> pattern) {
  final dashed = Path();
  for (final metric in source.computeMetrics()) {
    var distance = 0.0;
    var index = 0;
    while (distance < metric.length) {
      final span = pattern[index % pattern.length];
      final next = math.min(distance + span, metric.length);
      if (index.isEven) {
        dashed.addPath(metric.extractPath(distance, next), Offset.zero);
      }
      distance = next;
      index++;
    }
  }
  return dashed;
}

class _EnvironmentHistoryPainter extends CustomPainter {
  _EnvironmentHistoryPainter({
    required this.series,
    required this.selectedAt,
    required this.domain,
    required this.axisLabels,
    required this.axisPad,
    required this.axisStyle,
    required this.textScaler,
    required this.colors,
    required this.line,
    required this.tickLabels,
  });

  final EnvironmentSeries series;
  final DateTime selectedAt;
  final TemperatureDomain domain;
  final List<String> axisLabels;
  final double axisPad;
  final TextStyle axisStyle;
  final TextScaler textScaler;
  final MileafColors colors;
  final Color line;
  final List<String> Function(List<DateTime> ticks) tickLabels;

  @override
  void paint(Canvas canvas, Size size) {
    final axisSize = _measureAxis('−100.0', axisStyle, textScaler);
    final topPad = math.max(
      MileafSpace.s8,
      axisSize.height / 2 + MileafSpace.inline2,
    );
    final bottomPad = math.max(
      MileafSpace.s24,
      axisSize.height + MileafSpace.s8,
    );
    final plot = Rect.fromLTRB(
      0,
      topPad,
      math.max(1.0, size.width - axisPad),
      math.max(topPad + 1, size.height - bottomPad),
    );
    final span = series.to.difference(series.from).inMicroseconds;
    if (span <= 0) return;
    final valueSpan = math.max(.001, domain.high - domain.low);

    double xOf(DateTime time) =>
        plot.left +
        plot.width *
            (time.difference(series.from).inMicroseconds / span).clamp(
              0.0,
              1.0,
            );
    double yOf(num value) =>
        plot.bottom - plot.height * ((value - domain.low) / valueSpan);

    // 无覆盖区间：中性色带，只表示站点这段没有覆盖。
    final bandPaint = Paint()..color = colors.segmentTrack;
    for (final gap in series.gaps) {
      final start = gap.start.isAfter(series.from) ? gap.start : series.from;
      final end = gap.end.isBefore(series.to) ? gap.end : series.to;
      if (!end.isAfter(start)) continue;
      final left = xOf(start), right = xOf(end);
      canvas.drawRect(
        Rect.fromLTRB(left, plot.top, math.max(left + .5, right), plot.bottom),
        bandPaint,
      );
    }

    final guidePaint = Paint()
      ..color = colors.line
      ..strokeWidth = MileafChartGrammar.selectionLine;
    canvas.drawLine(
      Offset(plot.left, plot.center.dy),
      Offset(plot.right, plot.center.dy),
      guidePaint,
    );
    canvas.drawLine(
      Offset(plot.left, plot.bottom),
      Offset(plot.right, plot.bottom),
      guidePaint,
    );

    final linePaint = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = MileafChartMetrics.lineStroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final pointPaint = Paint()..color = line;

    void drawRuns(List<List<EnvironmentSample>> runs, {required bool inside}) {
      for (final run in runs) {
        if (run.length >= 2) {
          final path = Path()
            ..moveTo(
              xOf(run.first.at),
              yOf(run.first.valueOf(inside: inside)!),
            );
          for (final sample in run.skip(1)) {
            path.lineTo(xOf(sample.at), yOf(sample.valueOf(inside: inside)!));
          }
          if (inside) {
            canvas.drawPath(path, linePaint);
          } else {
            canvas.drawPath(
              _dashPath(path, MileafChartMetrics.referenceDash),
              linePaint,
            );
          }
        }
        for (final sample in run) {
          canvas.drawCircle(
            Offset(xOf(sample.at), yOf(sample.valueOf(inside: inside)!)),
            MileafChartMetrics.pointRadius,
            pointPaint,
          );
        }
      }
    }

    drawRuns(series.insideRuns, inside: true);
    drawRuns(series.outsideRuns, inside: false);

    final selectedIndex = nearestEnvironmentIndex(series.samples, selectedAt);
    if (selectedIndex != null) {
      final sample = series.samples[selectedIndex];
      final x = xOf(sample.at);
      canvas.drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        Paint()
          ..color = colors.textFaint
          ..strokeWidth = MileafChartGrammar.selectionLine,
      );
      for (final value in [sample.insideTempC, sample.outsideTempC]) {
        if (value == null) continue;
        final point = Offset(x, yOf(value));
        canvas.drawCircle(
          point,
          MileafChartMetrics.currentPoint + MileafChartMetrics.currentRing,
          Paint()..color = colors.surface,
        );
        canvas.drawCircle(
          point,
          MileafChartMetrics.currentPoint,
          Paint()..color = line,
        );
      }
    }

    Size label(String text, Offset anchor, {double align = 0}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: axisStyle),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final size = painter.size;
      painter.paint(
        canvas,
        Offset(
          anchor.dx - painter.width * align,
          anchor.dy - painter.height / 2,
        ),
      );
      painter.dispose();
      return size;
    }

    for (var index = 0; index < axisLabels.length; index++) {
      final fraction = index / (axisLabels.length - 1);
      final y = (plot.top + plot.height * fraction).clamp(
        plot.top + axisSize.height / 2,
        plot.bottom - axisSize.height / 2,
      );
      label(axisLabels[index], Offset(plot.right + MileafSpace.s4, y));
    }

    final times = <DateTime>[
      series.from,
      series.from.add(Duration(microseconds: span ~/ 2)),
      series.to,
    ];
    final labels = tickLabels(times);
    final tickSizes = [
      for (final text in labels) _measureAxis(text, axisStyle, textScaler),
    ];
    for (var index = 0; index < times.length; index++) {
      final align = switch (index) {
        0 => 0.0,
        2 => 1.0,
        _ => .5,
      };
      if (index == 2 &&
          tickSizes[0].width + tickSizes[2].width + MileafSpace.s4 >
              plot.width) {
        continue;
      }
      if (index == 1) {
        final center = xOf(times[index]);
        final half = tickSizes[1].width / 2;
        if (center - half < tickSizes[0].width + MileafSpace.s4 ||
            center + half > plot.right - tickSizes[2].width - MileafSpace.s4) {
          continue;
        }
      }
      label(
        labels[index],
        Offset(
          xOf(times[index]),
          plot.bottom + axisSize.height / 2 + MileafSpace.s4,
        ),
        align: align,
      );
    }
  }

  @override
  bool shouldRepaint(_EnvironmentHistoryPainter oldDelegate) =>
      oldDelegate.series != series ||
      oldDelegate.selectedAt != selectedAt ||
      oldDelegate.colors != colors ||
      oldDelegate.domain != domain ||
      oldDelegate.textScaler != textScaler ||
      oldDelegate.axisStyle != axisStyle;
}

/// 图例里的线型样条与曲线使用同一组笔触参数。
class EnvironmentLineSwatch extends StatelessWidget {
  const EnvironmentLineSwatch({
    super.key,
    required this.dashed,
    this.width = 28,
  });

  final bool dashed;
  final double width;

  @override
  Widget build(BuildContext context) {
    final color = MileafDataDomain.climate.strong(context.colors);
    return SizedBox(
      width: width,
      height: MileafChartMetrics.lineStroke * 3,
      child: CustomPaint(
        painter: _SwatchPainter(dashed: dashed, color: color),
      ),
    );
  }
}

class _SwatchPainter extends CustomPainter {
  _SwatchPainter({required this.dashed, required this.color});

  final bool dashed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = MileafChartMetrics.lineStroke
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    final path = Path()
      ..moveTo(0, y)
      ..lineTo(size.width, y);
    if (dashed) {
      canvas.drawPath(_dashPath(path, MileafChartMetrics.referenceDash), paint);
    } else {
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_SwatchPainter oldDelegate) =>
      oldDelegate.dashed != dashed || oldDelegate.color != color;
}
