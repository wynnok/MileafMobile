import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'activity_timeline.dart';
import 'activity_timeline_section.dart' show activityKindHue;
import 'battery_history.dart';
import 'copy/battery.dart' as copy;
import 'design/components/components.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'number_format.dart' show grouped;

/// OX-A06 电量历史曲线：按真实观测时刻等比例绘制，断点与无覆盖区间取自
/// 服务端 gaps，绝不从降采样后的点距推断断采。
///
/// 选中读数的唯一来源是 [onSelect]：轻点、横向拖动、键盘左右键与读屏增减
/// 手势都换算成「离该位置最近的观测时刻」。
class BatteryHistoryChart extends StatelessWidget {
  const BatteryHistoryChart({
    super.key,
    required this.series,
    required this.selectedAt,
    required this.onSelect,
    required this.tickLabel,
    this.semanticsLabel,
    this.height,
    this.activityBands = const [],
    this.highlightedEventId,
  });

  final BatterySeries series;
  final DateTime selectedAt;
  final ValueChanged<DateTime> onSelect;

  /// 把观测时刻（绝对时间）格式化成本地墙钟刻度；图表不做时区换算。
  final String Function(DateTime time) tickLabel;
  final String? semanticsLabel;
  final double? height;

  /// Activity intersections clipped to [series.from]–[series.to], with lanes.
  final List<ActivityChartSpan> activityBands;

  /// The event whose time range is highlighted on the chart.
  final String? highlightedEventId;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final large = MileafLayout.largeText(context);
    final bandReserve = _ActivityBandLayout(activityLaneCount(activityBands))
        .reserve;
    final chartHeight =
        (height ?? (large ? 240.0 : MileafSpace.detailChartHeight)) +
        bandReserve;
    final axisStyle = type.caption.copyWith(color: colors.textFaint);
    final scaler = MediaQuery.textScalerOf(context);
    final domain = batteryValueDomain(series);
    final labels = _axisLabels(domain);
    final axisPad = _axisPad(labels, axisStyle, scaler);
    final line = MileafDataDomain.energy.strong(colors);
    final selectedIndex = nearestSampleIndex(series.samples, selectedAt);
    final previous = previousReadableIndex(series.samples, selectedIndex);
    final next = nextReadableIndex(series.samples, selectedIndex);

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
                  painter: _BatteryHistoryPainter(
                    series: series,
                    selectedAt: selectedAt,
                    domain: domain,
                    axisLabels: labels,
                    axisPad: axisPad,
                    axisStyle: axisStyle,
                    textScaler: scaler,
                    colors: colors,
                    line: line,
                    tickLabel: tickLabel,
                    activityBands: activityBands,
                    highlightedEventId: highlightedEventId,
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

/// 纵轴取值域：真实数据两端各留一小段呼吸位；百分比夹在 0–100。
/// 只影响坐标刻度，不改变任何观测值。
typedef BatteryValueDomain = ({double low, double high, double step});

BatteryValueDomain batteryValueDomain(BatterySeries series) {
  final values = <double>[
    for (final sample in series.samples)
      if (sample.value != null) sample.value!.toDouble(),
  ];
  final percent = series.metric.unit == '%';
  if (values.isEmpty) {
    return (low: 0, high: percent ? 100 : 1, step: percent ? 50 : 1);
  }
  var low = values.reduce(math.min);
  var high = values.reduce(math.max);
  final span = high - low;
  final pad = span == 0 ? math.max(1.0, high.abs() * .1) : span * .15;
  low -= pad;
  high += pad;
  if (percent) {
    low = low.clamp(0.0, 100.0);
    high = high.clamp(0.0, 100.0);
    // 百分比的最小可视跨度，避免单点 0%/100% 时刻度退化成重复的整数。
    if (high - low < 8) {
      high = math.min(100.0, low + 8);
      low = math.max(0.0, high - 8);
    }
  } else {
    low = math.max(0.0, low);
    if (high - low < 1) high = low + 1;
  }
  final step = _niceStep((high - low) / 2);
  low = (low / step).floorToDouble() * step;
  high = (high / step).ceilToDouble() * step;
  if (percent) {
    low = low.clamp(0.0, 100.0);
    high = high.clamp(0.0, 100.0);
  }
  if (high - low < step) high = low + step;
  return (low: low, high: high, step: step);
}

/// 刻度步长只取 1/2/5×10ⁿ，与共享图表口径一致。
double _niceStep(double raw) {
  if (raw <= 0 || !raw.isFinite) return 1;
  final magnitude = math
      .pow(10, (math.log(raw) / math.ln10).floor())
      .toDouble();
  final fraction = raw / magnitude;
  final factor = fraction <= 1
      ? 1
      : fraction <= 2
      ? 2
      : fraction <= 5
      ? 5
      : 10;
  return factor * magnitude;
}

List<String> _axisLabels(BatteryValueDomain domain) {
  final decimals = domain.step >= 1 ? 0 : 1;
  return [
    grouped(domain.high, decimals: decimals),
    grouped((domain.low + domain.high) / 2, decimals: decimals),
    grouped(domain.low, decimals: decimals),
  ];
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

/// 事件带在测量与绘制时共用同一套几何：泳道高度、带与曲线间距、底部预留。
class _ActivityBandLayout {
  const _ActivityBandLayout(this.lanes);

  final int lanes;

  double get gap => lanes == 0 ? 0.0 : MileafSpace.s8;

  double get height =>
      lanes == 0 ? 0.0 : lanes * MileafSpace.s8 + (lanes - 1) * MileafSpace.s4;

  double get reserve => lanes == 0 ? 0.0 : gap + height + MileafSpace.s8;
}

class _BatteryHistoryPainter extends CustomPainter {
  _BatteryHistoryPainter({
    required this.series,
    required this.selectedAt,
    required this.domain,
    required this.axisLabels,
    required this.axisPad,
    required this.axisStyle,
    required this.textScaler,
    required this.colors,
    required this.line,
    required this.tickLabel,
    required this.activityBands,
    required this.highlightedEventId,
  });

  final BatterySeries series;
  final DateTime selectedAt;
  final BatteryValueDomain domain;
  final List<String> axisLabels;
  final double axisPad;
  final TextStyle axisStyle;
  final TextScaler textScaler;
  final MileafColors colors;
  final Color line;
  final String Function(DateTime time) tickLabel;
  final List<ActivityChartSpan> activityBands;
  final String? highlightedEventId;

  @override
  void paint(Canvas canvas, Size size) {
    // 坐标文字随字号放大，留白按实际字高计算，避免 200% 大字时互相压字。
    final axisSize = _measureAxis('10000', axisStyle, textScaler);
    final topPad = math.max(
      MileafSpace.s8,
      axisSize.height / 2 + MileafSpace.inline2,
    );
    // 底部先为事件带留出泳道，再留出完整一行刻度文字，X 轴不与 Y 刻度挤角。
    final bandLayout = _ActivityBandLayout(activityLaneCount(activityBands));
    final laneCount = bandLayout.lanes;
    final bandGap = bandLayout.gap;
    final bandReserve = bandLayout.reserve;
    final bottomPad = math.max(
      MileafSpace.s24,
      axisSize.height + MileafSpace.s8 + bandReserve,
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

    // 无覆盖区间：中性色带，只表示站点这段没有覆盖，不表示耗电。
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

    // 选中活动：在整个绘图区用淡色块 + 细边标出它的显示交集。
    for (final span in activityBands) {
      if (span.eventId != highlightedEventId) continue;
      final left = xOf(span.start);
      final right = math.min(plot.right, math.max(left + 1, xOf(span.end)));
      final rect = Rect.fromLTRB(left, plot.top, right, plot.bottom);
      final hue = activityKindHue(span.kind);
      canvas.drawRect(
        rect,
        Paint()..color = hue.solid(colors).withValues(alpha: .16),
      );
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = MileafChartGrammar.selectionLine
          ..color = hue.strong(colors),
      );
      break;
    }

    // 中部参考线：帮助读高度，不参与读数。
    final guidePaint = Paint()
      ..color = colors.line
      ..strokeWidth = MileafChartGrammar.selectionLine;
    final midY = plot.center.dy;
    canvas.drawLine(
      Offset(plot.left, midY),
      Offset(plot.right, midY),
      guidePaint,
    );
    canvas.drawLine(
      Offset(plot.left, plot.bottom),
      Offset(plot.right, plot.bottom),
      guidePaint,
    );

    // 主线：只在连续段内连线。
    final linePaint = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = MileafChartMetrics.lineStroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final pointPaint = Paint()..color = line;
    for (final run in series.runs) {
      if (run.length >= 2) {
        final path = Path()..moveTo(xOf(run.first.at), yOf(run.first.value!));
        for (final sample in run.skip(1)) {
          path.lineTo(xOf(sample.at), yOf(sample.value!));
        }
        canvas.drawPath(path, linePaint);
      }
      for (final sample in run) {
        canvas.drawCircle(
          Offset(xOf(sample.at), yOf(sample.value!)),
          MileafChartMetrics.pointRadius,
          pointPaint,
        );
      }
    }

    // 选中：1 像素竖线 + 带描边的当前点。
    final selectedIndex = nearestSampleIndex(series.samples, selectedAt);
    if (selectedIndex != null && series.samples[selectedIndex].hasValue) {
      final sample = series.samples[selectedIndex];
      final x = xOf(sample.at);
      canvas.drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        Paint()
          ..color = colors.textFaint
          ..strokeWidth = MileafChartGrammar.selectionLine,
      );
      final y = yOf(sample.value!);
      canvas.drawCircle(
        Offset(x, y),
        MileafChartMetrics.currentPoint + MileafChartMetrics.currentRing,
        Paint()..color = colors.surface,
      );
      canvas.drawCircle(
        Offset(x, y),
        MileafChartMetrics.currentPoint,
        Paint()..color = line,
      );
    }

    // 图下事件带：每条活动只看它与曲线时间范围的交集。最多三条泳道，
    // 更多重叠由 activityMaxChartLanes 的折叠规则处理；短事件保留最小宽度。
    if (laneCount > 0) {
      final laneHeight = MileafSpace.s8;
      final bandTop = plot.bottom + bandGap;
      for (final span in activityBands) {
        final lane = span.lane.clamp(0, laneCount - 1);
        final top = bandTop + lane * (laneHeight + MileafSpace.s4);
        final left = xOf(span.start);
        final right = math.min(plot.right, math.max(left + 2, xOf(span.end)));
        final hue = activityKindHue(span.kind);
        final highlighted = span.eventId == highlightedEventId;
        final color = highlighted ? hue.strong(colors) : hue.solid(colors);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(left, top, right, top + laneHeight),
            const Radius.circular(MileafRadius.xs),
          ),
          Paint()..color = color.withValues(alpha: highlighted ? 1 : .72),
        );
      }
    }

    // 坐标文字：X 轴首中末三处，Y 轴右缘三档。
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
    final tickLabels = [for (final time in times) tickLabel(time)];
    final tickSizes = [
      for (final text in tickLabels) _measureAxis(text, axisStyle, textScaler),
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
          // 空间只够两端：中间刻度宁可不画，也不与首末刻度叠字。
          continue;
        }
      }
      label(
        tickLabels[index],
        Offset(
          xOf(times[index]),
          plot.bottom + bandReserve + axisSize.height / 2 + MileafSpace.s4,
        ),
        align: align,
      );
    }
  }

  @override
  bool shouldRepaint(_BatteryHistoryPainter oldDelegate) =>
      oldDelegate.series != series ||
      oldDelegate.selectedAt != selectedAt ||
      oldDelegate.colors != colors ||
      oldDelegate.domain != domain ||
      oldDelegate.textScaler != textScaler ||
      oldDelegate.axisStyle != axisStyle ||
      oldDelegate.highlightedEventId != highlightedEventId ||
      !listEquals(oldDelegate.activityBands, activityBands);
}
