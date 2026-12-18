import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../layout.dart';
import '../semantic.dart';
import '../tokens.dart';
import '../typography.dart';
import 'module.dart';

/// V06 实色焦点与普通面分别取色。start 非空时绘制真实区间。
class BatteryArc extends StatelessWidget {
  const BatteryArc({
    super.key,
    required this.level,
    this.start,
    this.label = '电量',
    this.size,
    this.stroke,
    this.onHero = false,
    this.showLabel = true,
    this.labelInside = false,
    this.semanticsLabel,
    this.hue,
  });

  final num? level;
  final num? start;
  final String label;
  final double? size;

  /// 环描边宽度。普通面 2.5，实色焦点 7.5。
  final double? stroke;
  final bool onHero;
  final bool showLabel;

  /// 环心读数下方的一行小标签（Prism 概览电量环：92% 下面写「电量」）。
  /// 圆心的内圆放不下时自动省略，语义标签仍朗读它。
  final bool labelInside;
  final String? semanticsLabel;

  final MileafHue? hue;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final hue = this.hue;
    final Size resolved = Size.square(
      size ??
          (MileafLayout.largeText(context)
              ? MileafBatteryMetrics.largeTextSize
              : MileafBatteryMetrics.size),
    );
    final solid = onHero && MileafModuleCard.onSolid(context);
    final arcColor = solid
        ? colors.accentHero
        : hue?.solid(colors) ?? (onHero ? colors.accentHero : colors.accent);
    final stroke =
        this.stroke ??
        (solid ? MileafSpace.ringStroke : MileafBatteryMetrics.stroke);
    final trackColor = solid
        ? colors.heroText.withValues(
            alpha: colors.isDark
                ? MileafBatteryMetrics.heroTrackDark
                : MileafBatteryMetrics.heroTrackLight,
          )
        : colors.segmentTrack;
    final semantics =
        semanticsLabel ??
        (start == null
            ? '电池电量 ${level == null ? '未知' : '${level!.toStringAsFixed(0)}%'}'
            : '电量区间 ${start == null ? '未知' : '${start!.toStringAsFixed(0)}%'} 至 '
                  '${level == null ? '未知' : '${level!.toStringAsFixed(0)}%'}，尺度0至100%');
    final large = MileafLayout.largeText(context);
    // 大字下环内放不下读数，数值移到环外（沿既有行为）；标签只在小字出现。
    final separate = large && showLabel;
    final gauge = CustomPaint(
      painter: _BatteryArcPainter(
        level: level,
        start: start,
        arc: arcColor,
        track: trackColor,
        stroke: stroke,
        inset: solid && resolved.width == MileafBatteryMetrics.size,
      ),
      child: separate
          ? null
          : Center(
              child: _ArcValue(
                level: level,
                onHero: onHero,
                diameter: resolved.width,
                stroke: stroke,
                label: labelInside ? label : null,
                labelColor: onHero ? colors.heroMuted : colors.textSecondary,
              ),
            ),
    );
    final arc = SizedBox.fromSize(size: resolved, child: gauge);
    final labelText = Text(
      label,
      textAlign: TextAlign.center,
      style: type.subheadline.copyWith(
        color: onHero ? colors.heroMuted : colors.textSecondary,
      ),
    );
    return Semantics(
      container: true,
      label: semantics,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          arc,
          if (separate)
            // CP03：百分号紧贴数值；数值单独成 Text，读屏与测试都以它为止。
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  level == null ? '—' : level!.toStringAsFixed(0),
                  style: type.metricMd.copyWith(
                    color: onHero ? colors.heroText : colors.text,
                  ),
                ),
                if (level != null)
                  Text(
                    '%',
                    style: type.subheadline.copyWith(
                      color: onHero ? colors.heroMuted : colors.textSecondary,
                    ),
                  ),
              ],
            ),
          if (showLabel && !large) ...[
            const SizedBox(height: MileafSpace.s4),
            labelText,
          ],
        ],
      ),
    );
  }
}

/// 环内读数：只有数值与单位（R22：单位 subheadline textSecondary）。
class _ArcValue extends StatelessWidget {
  const _ArcValue({
    required this.level,
    required this.onHero,
    required this.diameter,
    required this.stroke,
    this.label,
    this.labelColor,
  });

  final num? level;
  final bool onHero;
  final double diameter;
  final double stroke;
  final String? label;
  final Color? labelColor;

  Widget _valueRow(
    String valueText,
    TextStyle style, {
    required bool withUnit,
    required TextStyle unitStyle,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Text(valueText, style: style),
      if (withUnit) Text('%', style: unitStyle),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final valueColor = onHero ? colors.heroText : colors.text;
    final unitColor = onHero ? colors.heroMuted : colors.textSecondary;
    final maxWidth = diameter * .62;
    final valueText = level == null ? '—' : level!.toStringAsFixed(0);
    final valueStyle = type.metricMd.copyWith(
      fontSize: MileafBatteryMetrics.valueSize,
      letterSpacing: -1,
      height: MileafBatteryMetrics.valueHeight / MileafBatteryMetrics.valueSize,
      color: valueColor,
    );
    final smallStyle = valueStyle.copyWith(fontSize: 21, height: 1.2);
    final unitStyle = type.subheadline.copyWith(
      fontSize: 15,
      fontWeight: MileafType.weightSemiBold,
      color: unitColor,
    );
    // 单位挤不下时落到数值下方，用 R22 的紧凑标注角色（caption）而不是正文
    // 角色：环内是密集区，subheadline 在 200% 会把圆心顶破。
    final wrappedUnitStyle = type.caption.copyWith(color: unitColor);
    final scaler = MediaQuery.textScalerOf(context);
    bool fits(TextStyle style, {required bool unit}) {
      final painter = TextPainter(
        text: TextSpan(
          text: valueText,
          style: style,
          children: [if (unit) TextSpan(text: '%', style: unitStyle)],
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final ok = painter.width <= maxWidth;
      painter.dispose();
      return ok;
    }

    double heightOf(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final height = painter.height;
      painter.dispose();
      return height;
    }

    var style = valueStyle;
    var withUnit = level != null && fits(valueStyle, unit: true);
    if (!withUnit && level != null) {
      // R29/D-AP08-05：环内只放数值与紧贴的 %。数值 + % 放不下时，先试
      // 缩一号的数值保住紧贴单位，而不是把 % 挪到下一行。
      if (fits(smallStyle, unit: true)) {
        style = smallStyle;
        withUnit = true;
      } else if (!fits(valueStyle, unit: false)) {
        style = smallStyle;
        withUnit = fits(smallStyle, unit: true);
      }
    }
    // 圆心的内圆高度：数值 + 换行单位 +（可选）标签放不下时宁可省掉标签行，
    // 也绝不让圆心溢出（单位与标签仍由语义标签朗读）。
    final innerHeight =
        math.min(diameter, MileafBatteryMetrics.heroRadius * 2 + stroke) -
        stroke * 2;
    final belowLabelStyle = type.caption.copyWith(
      fontSize: 12,
      color: labelColor,
    );
    final valueHeight = heightOf(valueText, style);
    final needsUnit = !withUnit && level != null;
    final unitHeight = needsUnit
        ? MileafSpace.inline2 + heightOf('%', wrappedUnitStyle)
        : 0.0;
    final unitBelow = needsUnit && valueHeight + unitHeight <= innerHeight;
    final labelText = label;
    final labelBelow =
        labelText != null &&
        labelText.isNotEmpty &&
        valueHeight +
                (unitBelow ? unitHeight : 0) +
                MileafSpace.inline2 +
                heightOf(labelText, belowLabelStyle) <=
            innerHeight;
    // Prism S05.5：仪表直径固定，200% 字号下数值本身已高于环内圆时，
    // 宁可把「68%」整体等比压进环心，也不能只剩「68」丢掉百分号
    //（百分号由语义标签补充朗读）。这是固定尺寸仪表自身的显示约束，
    // 不是用限制字号掩盖页面布局溢出。
    final scaleToFit = !withUnit && level != null && !unitBelow;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // CP03：百分号紧贴数值（68%）。数值与单位分成两个 Text，
        // 让 battery_finder 仍以数值本身为键。
        if (scaleToFit)
          // 宽度也要收紧到内圆：只限高时「68%」会横向越出圆环（200% 字号）。
          SizedBox(
            width: maxWidth,
            height: innerHeight,
            child: FittedBox(
              alignment: Alignment.center,
              fit: BoxFit.scaleDown,
              child: _valueRow(
                valueText,
                style,
                withUnit: true,
                unitStyle: unitStyle,
              ),
            ),
          )
        else
          _valueRow(valueText, style, withUnit: withUnit, unitStyle: unitStyle),
        if (unitBelow)
          Text('%', textAlign: TextAlign.center, style: wrappedUnitStyle),
        if (labelBelow && !scaleToFit)
          Text(labelText, textAlign: TextAlign.center, style: belowLabelStyle),
      ],
    );
  }
}

class _BatteryArcPainter extends CustomPainter {
  const _BatteryArcPainter({
    required this.level,
    required this.start,
    required this.arc,
    required this.inset,
    required this.track,
    required this.stroke,
  });

  final num? level;
  final num? start;
  final bool inset;
  final Color arc;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = (size.shortestSide - stroke) / 2;
    final radius = inset
        ? math.min(MileafBatteryMetrics.heroRadius, outer)
        : outer;
    final center = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: center, radius: radius);
    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);
    if (level == null) return;
    final from = (start ?? 0).toDouble().clamp(0, 100).toDouble();
    final to = level!.toDouble().clamp(0, 100).toDouble();
    final lower = math.min(from, to);
    final upper = math.max(from, to);
    final sweep = (upper - lower) / 100 * math.pi * 2;
    if (sweep <= 0) return;
    final arcPaint = Paint()
      ..color = arc
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      -math.pi / 2 + lower / 100 * math.pi * 2,
      sweep,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _BatteryArcPainter old) =>
      old.inset != inset ||
      old.level != level ||
      old.start != start ||
      old.arc != arc ||
      old.track != track ||
      old.stroke != stroke;
}
