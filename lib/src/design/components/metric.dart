import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../layout.dart';
import '../motion.dart';
import '../semantic.dart';
import '../tokens.dart';
import '../typography.dart';
import 'module.dart';

/// The three numeric tiers allowed for a result. Values never shrink below
/// `metricMd` (24) at large text sizes.
///
/// `range` 是 Prism 概览车况卡的核心续航档（44/600，ADR 0023 §5.5）。
enum MetricValueScale { range, display, metricLg, metricMd, metricSm }

/// Numeric result with its unit, rendered as one `TextSpan` per part and
/// measured before drawing so 200% text reflows instead of clipping.
///
/// MG08/PD13：数值内容变更统一 120ms 交叉淡化（M08 扩展为「任何焦点值内容
/// 变更」）；`transitionBuilder` 只动 opacity，`layoutBuilder` 把新旧值叠在
/// 同一 Stack 里按原对齐方向对齐——高度取两侧最大值，不跳高度。交叉淡化期间
/// 旧值经 `ExcludeSemantics` 移出语义树，同一时刻只有一个数值可被朗读。
/// 减少动效时长归零，内容直接切换。
class MileafNumber extends StatefulWidget {
  const MileafNumber({
    super.key,
    this.value,
    this.unit,
    this.scale = MetricValueScale.metricMd,
    this.onHero = false,
    this.color,
    this.unitColor,
    this.alignEnd = false,
  });

  /// Already grouped/formatted value; null renders an em dash.
  final String? value;
  final String? unit;
  final MetricValueScale scale;
  final bool onHero;
  final Color? color;
  final Color? unitColor;
  final bool alignEnd;

  @override
  State<MileafNumber> createState() => _MileafNumberState();
}

class _MileafNumberState extends State<MileafNumber> {
  List<TextStyle> _tiers(BuildContext context) {
    final type = context.type;
    // A missing value must not become a giant em-dash bar in display size.
    if (widget.value == null) return [type.metricMd];
    final all = switch (widget.scale) {
      MetricValueScale.range => [
        type.range,
        type.display,
        type.metricLg,
        type.metricMd,
      ],
      MetricValueScale.display => [type.display, type.metricLg, type.metricMd],
      MetricValueScale.metricLg => [type.metricLg, type.metricMd],
      MetricValueScale.metricMd => [type.metricMd],
      MetricValueScale.metricSm => [type.metricSm],
    };
    if (MileafModuleCard.onSolid(context) &&
        MileafLayout.largeText(context) &&
        (widget.scale == MetricValueScale.display ||
            widget.scale == MetricValueScale.range)) {
      return all.skip(1).toList();
    }
    return all;
  }

  // Prism S03.3：单位按读数档位配对，不抢读数。原型 .num small 为 16/500，
  // 专题卡 21 的读数配 13/500，19 的三列指标配 12/400。
  TextStyle _unitStyle(BuildContext context) => switch (widget.scale) {
    MetricValueScale.range ||
    MetricValueScale.display ||
    MetricValueScale.metricLg => context.type.body.copyWith(
      fontSize: 16,
      fontWeight: MileafType.weightMedium,
    ),
    MetricValueScale.metricMd => context.type.footnote.copyWith(
      fontWeight: MileafType.weightMedium,
    ),
    MetricValueScale.metricSm => context.type.caption,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final solid = MileafModuleCard.onSolid(context);
    final numberColor = solid
        ? colors.text
        : widget.color ?? (widget.onHero ? colors.heroText : colors.text);
    final resolvedUnit = widget.unit == null || widget.unit!.isEmpty
        ? null
        : widget.unit;
    final text = widget.value ?? '—';
    final unitStyle = _unitStyle(context).copyWith(
      color: solid
          ? colors.textMuted
          : widget.unitColor ??
                (widget.onHero ? colors.heroMuted : colors.textSecondary),
    );
    // 原型里 km / kWh 与读数的间距是 .num small 的 5px 外边距；% 属于读数
    // 本身的一部分，贴着数字不空格（「92%」而非「92 %」）。
    final unitText = resolvedUnit == null
        ? null
        : resolvedUnit.startsWith('%')
        ? resolvedUnit
        : ' $resolvedUnit';
    final textScaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        // R21.5：数值与单位永不拆行。放不下时由网格先改两列、再改一列；
        // 实色卡最窄档仍放不下时允许横滚完整读数。
        var fits = false;
        final tiers = _tiers(context);
        var chosen = tiers.last;
        for (final tier in tiers) {
          final candidate = tier.copyWith(color: numberColor);
          if (!maxWidth.isFinite) {
            chosen = candidate;
            break;
          }
          final painter = TextPainter(
            text: TextSpan(
              text: text,
              style: candidate,
              children: [
                if (unitText != null)
                  TextSpan(text: unitText, style: unitStyle),
              ],
            ),
            textDirection: TextDirection.ltr,
            textScaler: textScaler,
            maxLines: 1,
          )..layout();
          fits = painter.width <= maxWidth + .5;
          painter.dispose();
          chosen = candidate;
          if (fits) break;
        }
        final reading = AnimatedSwitcher(
          // M08/PD13：焦点值内容变更 120ms 交叉淡化；减动效归零后直接切换。
          duration: MileafLayout.motion(context, MileafDurations.value),
          switchInCurve: MileafCurves.fade,
          switchOutCurve: MileafCurves.fade,
          transitionBuilder: (child, animation) =>
              FadeTransition(opacity: animation, child: child),
          layoutBuilder: (currentChild, previousChildren) => Stack(
            alignment: widget.alignEnd
                ? Alignment.centerRight
                : Alignment.centerLeft,
            children: [
              // 当前值排首位：widget 遍历（find/语义）永远先命中新值。
              ?currentChild,
              // 切换期间旧值移出语义树：读屏单一来源（MG08）。
              for (final child in previousChildren)
                ExcludeSemantics(child: child),
            ],
          ),
          child: Text.rich(
            // 内容不变不触发动画；内容变更才换 key 走淡化。
            key: ValueKey('$text|$resolvedUnit'),
            TextSpan(
              text: text,
              style: chosen,
              children: [
                if (unitText != null)
                  TextSpan(text: unitText, style: unitStyle),
              ],
            ),
            textAlign: widget.alignEnd ? TextAlign.end : TextAlign.start,
            maxLines: 1,
          ),
        );
        if (solid && maxWidth.isFinite && !fits) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: reading,
          );
        }
        return reading;
      },
    );
  }
}

/// label → value + unit → note, with an optional trailing widget (delta).
class MetricBlock extends StatelessWidget {
  const MetricBlock({
    super.key,
    this.label,
    this.value,
    this.unit,
    this.note,
    this.trailing,
    this.scale = MetricValueScale.metricMd,
    this.onHero = false,
    this.onTap,
    this.selected = false,
    this.semanticLabel,
    this.alignEnd = false,
    this.hue,
  });

  /// CL12：这一格的数据身份色相。给了就把**读数**染成 `hue.strong`（浅色
  /// 5.90:1 / 深色 7.42:1，正文门槛之上），标签与旁注保持中性——彩色只落在
  /// 数字上，网格的 2×2 排布与字号阶梯都不动（CL15）。
  final MileafHue? hue;

  final String? label;
  final String? value;
  final String? unit;
  final String? note;
  final Widget? trailing;
  final MetricValueScale scale;
  final bool onHero;
  final VoidCallback? onTap;
  final bool selected;
  final String? semanticLabel;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    // R23.1（apple-polish）：功能文字只有 text/textSecondary 两级；标签是
    // 字段名，不再用 textFaint（只留占位/禁用/装饰）。hero 卡维持 heroFaint。
    final labelColor = onHero ? colors.heroFaint : colors.textSecondary;
    final noteColor = onHero ? colors.heroMuted : colors.textMuted;
    final cross = alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final number = MileafNumber(
      value: value,
      unit: unit,
      scale: scale,
      onHero: onHero,
      alignEnd: alignEnd,
      // CL08：缺失值本身就是「不知道」，不属于该域的数据——不上色。
      // 这条放在组件里而不是 20 个调用点：调用方传 hue 是「这一格是什么数据」，
      // 有没有数据要由组件自己判。
      //
      // 洗色卡内的各档彩色读数走 strong。画布上的大读数仍可取 solid。
      color: value == null
          ? null
          : (scale == MetricValueScale.metricSm ||
                    MileafCardSurfaceScope.contains(context)
                ? hue?.strong(colors)
                : hue?.solid(colors)),
    );
    final text = Column(
      crossAxisAlignment: cross,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(
            label!,
            textAlign: alignEnd ? TextAlign.end : TextAlign.start,
            style: type.subheadline.copyWith(color: labelColor),
          ),
          const SizedBox(height: MileafSpace.s4),
        ],
        number,
        if (note != null) ...[
          const SizedBox(height: MileafSpace.s4),
          Text(
            note!,
            textAlign: alignEnd ? TextAlign.end : TextAlign.start,
            style: type.footnote.copyWith(color: noteColor),
          ),
        ],
      ],
    );
    Widget content;
    if (trailing == null) {
      content = text;
    } else if (MileafLayout.largeText(context)) {
      content = Column(
        crossAxisAlignment: cross,
        mainAxisSize: MainAxisSize.min,
        children: [
          text,
          const SizedBox(height: MileafSpace.s8),
          Align(
            alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
            child: trailing,
          ),
        ],
      );
    } else {
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: text),
          const SizedBox(width: MileafSpace.s12),
          trailing!,
        ],
      );
    }
    final semantics =
        semanticLabel ??
        '${label == null ? '' : '$label '}${value ?? '—'}${unit == null ? '' : ' $unit'}';
    return Semantics(
      container: true,
      button: onTap != null,
      enabled: onTap != null,
      selected: onTap == null ? null : selected,
      label: semantics,
      excludeSemantics: true,
      onTap: onTap,
      child: onTap == null
          ? content
          : Material(
              color: selected ? colors.accentSoft : Colors.transparent,
              borderRadius: MileafRadius.smAll,
              child: InkWell(
                onTap: onTap,
                borderRadius: MileafRadius.smAll,
                highlightColor: colors.accentSoft,
                child: Padding(
                  padding: const EdgeInsets.all(MileafSpace.s8),
                  child: content,
                ),
              ),
            ),
    );
  }
}

/// Prism §5.6 的三列数据：标签 13/次要文字在上，读数 19/600 在下。
///
/// 与 [MetricBlock] 的差别只在层级：这是卡片内成组读数的一列（行程记录、
/// 充电记录、汇总卡），标签更弱、读数更小，因此不抢焦点卡的大号主值。
class MetricColumn extends StatelessWidget {
  const MetricColumn({
    super.key,
    required this.label,
    this.value,
    this.unit,
    this.hue,
    this.color,
    this.labelColor,
    this.semanticLabel,
    this.note,
    this.alignEnd = false,
    this.inlineWhenLarge = false,
  });

  final String label;
  final String? value;
  final String? unit;

  /// 给了色相就把读数染成 hue.strong（洗色卡内）或 hue.solid（画布上）。
  final MileafHue? hue;
  final Color? color;
  final Color? labelColor;
  final String? semanticLabel;

  /// 单位口径旁注（如「币种未记录」），排在读数下一行。
  final String? note;
  final bool alignEnd;

  /// 大字纵排时，允许标签与完整读数并排，宽度不足则自然换行。
  final bool inlineWhenLarge;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    // 同一 [MetricStrip] 里只要有一列带旁注，所有列都留出旁注行高：
    // 三列读数落在同一条基线上，不会因为一列多一行而高矮不齐。
    final reserveNote = _MetricStripNoteScope.maybeOf(context);
    final tone =
        color ??
        (value == null
            ? null
            : MileafCardSurfaceScope.contains(context)
            ? hue?.strong(colors)
            : hue?.solid(colors));
    final title = Text(
      label,
      maxLines: MileafModuleCard.onSolid(context) ? null : 1,
      overflow: MileafModuleCard.onSolid(context)
          ? TextOverflow.visible
          : TextOverflow.ellipsis,
      textAlign: alignEnd ? TextAlign.end : TextAlign.start,
      style: type.footnote.copyWith(
        color: MileafModuleCard.onSolid(context)
            ? colors.textMuted
            : labelColor ?? colors.textMuted,
      ),
    );
    final reading = MileafNumber(
      value: value,
      unit: unit,
      scale: MetricValueScale.metricSm,
      alignEnd: alignEnd,
      color: tone,
    );
    return Semantics(
      container: true,
      label: _spoken(),
      excludeSemantics: true,
      child:
          inlineWhenLarge &&
              MileafLayout.largeText(context) &&
              note == null &&
              !reserveNote
          ? Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: MileafSpace.s8,
              runSpacing: MileafSpace.s4,
              children: [title, reading],
            )
          : Column(
              crossAxisAlignment: alignEnd
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                title,
                const SizedBox(height: MileafSpace.s4),
                reading,
                if (note case final text?) ...[
                  const SizedBox(height: MileafSpace.s4),
                  Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: alignEnd ? TextAlign.end : TextAlign.start,
                    style: type.caption.copyWith(color: colors.textMuted),
                  ),
                ] else if (reserveNote) ...[
                  const SizedBox(height: MileafSpace.s4),
                  const SizedBox(height: MileafType.captionHeight),
                ],
              ],
            ),
    );
  }

  String _spoken() {
    if (semanticLabel != null) return semanticLabel!;
    final number = value ?? '—';
    final suffix = unit == null || value == null ? '' : ' $unit';
    final extra = note == null ? '' : '，$note';
    return '$label $number$suffix$extra';
  }
}

/// 一列 [MetricColumn] 的横向条带；列间画发丝分隔（Prism §5.6）。
///
/// 大字下退化为纵向堆叠，分隔线同时转成行间线，避免大字号时三列挤压。
class MetricStrip extends StatelessWidget {
  const MetricStrip({
    super.key,
    required this.children,
    this.dividers = true,
    this.spacing = MileafSpace.s12,
  });

  final List<Widget> children;
  final bool dividers;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final line = SizedBox(
      width: MileafStroke.painted,
      height: MileafSpace.s32,
      child: ColoredBox(color: colors.lineStrong),
    );
    final reserveNote = children.any(
      (child) => child is MetricColumn && child.note != null,
    );
    final body = _buildBody(context, colors, line);
    return _MetricStripNoteScope(reserve: reserveNote, child: body);
  }

  Widget _buildBody(BuildContext context, MileafColors colors, Widget line) {
    if (MileafLayout.largeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < children.length; index++) ...[
            if (index > 0 && dividers) ...[
              SizedBox(height: spacing),
              Container(height: MileafStroke.painted, color: colors.lineStrong),
              SizedBox(height: spacing),
            ] else if (index > 0)
              SizedBox(height: spacing),
            children[index],
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < children.length; index++) ...[
          if (index > 0 && dividers)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: spacing),
              child: line,
            )
          else if (index > 0)
            SizedBox(width: spacing),
          Expanded(child: children[index]),
        ],
      ],
    );
  }
}

/// 把「这一条读数带里有一列带旁注」传给每一列，用于保留统一的旁注行高。
class _MetricStripNoteScope extends InheritedWidget {
  const _MetricStripNoteScope({required this.reserve, required super.child});

  final bool reserve;

  static bool maybeOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_MetricStripNoteScope>()
          ?.reserve ??
      false;

  @override
  bool updateShouldNotify(_MetricStripNoteScope oldWidget) =>
      reserve != oldWidget.reserve;
}

/// 数值网格（R21.5）。
///
/// 两列网格可用 metricMd，三列网格只用 metricSm；数值与单位放不下时网格先改
/// 两列、再改一列（按最小格宽收列），大字下直接单列堆叠。
/// Children keep their natural height; no card and no equal-height stretching.
class MetricGrid extends StatelessWidget {
  const MetricGrid({
    super.key,
    required this.children,
    this.columns = 2,
    this.spacing = MileafSpace.s12,
  });

  final List<Widget> children;

  /// R21.5：三列网格只用 metricSm；两列网格可用 metricMd。
  final int columns;

  /// R24：卡片网格格与格之间 12。
  final double spacing;

  /// R21.5 收列阈值：一格至少容纳「1,198.6 km」这类 metricSm 数值加单位。
  /// 低于该宽度时先改两列、再改一列，而不是把单位折到第二行或裁掉数值。
  static const double minCellWidth = 100;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final maxWidth = constraints.maxWidth;
      if (!maxWidth.isFinite) {
        return Wrap(spacing: spacing, runSpacing: spacing, children: children);
      }
      final count = children.isEmpty ? 1 : children.length;
      final fit = (maxWidth + spacing) ~/ (minCellWidth + spacing);
      final effective = MileafLayout.largeText(context)
          ? 1
          : math.min(columns, math.min(count, math.max(1, fit)));
      final width = (maxWidth - (effective - 1) * spacing) / effective;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

/// Comparison direction: arrow + value + reference label, never red/green.
class MetricDelta extends StatelessWidget {
  const MetricDelta({
    super.key,
    required this.text,
    this.label,
    this.up,
    this.onHero = false,
  });

  final String text;
  final String? label;

  /// `true` up, `false` down, `null` no arrow (e.g. “与参照持平”).
  final bool? up;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final arrow = up == null ? null : (up! ? '↑' : '↓');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (arrow != null) ...[
              Text(
                arrow,
                style: type.body.copyWith(
                  color: colors.accentHero,
                  fontWeight: MileafType.weightSemiBold,
                ),
              ),
              const SizedBox(width: MileafSpace.s4),
            ],
            Text(
              text,
              style: type.body.copyWith(
                color: onHero ? colors.heroText : colors.text,
                fontWeight: MileafType.weightSemiBold,
              ),
            ),
          ],
        ),
        if (label != null) ...[
          const SizedBox(height: MileafSpace.inline2),
          Text(
            label!,
            textAlign: TextAlign.end,
            style: type.footnote.copyWith(
              color: onHero ? colors.heroMuted : colors.textMuted,
            ),
          ),
        ],
      ],
    );
  }
}
