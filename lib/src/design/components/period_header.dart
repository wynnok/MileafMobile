import 'package:flutter/material.dart';

import '../../copy/dates.dart' show rangeSeparator;
import '../icons.dart';
import '../semantic.dart';
import '../tokens.dart';
import '../typography.dart';
import 'icon_badge.dart';
import 'hero.dart';
import 'module.dart';
import 'optical.dart';

/// 卡头的一段区间：看得见的 DF3 写法与读得出的读法（连接号读作「至」）。
typedef PeriodRange = ({String text, String reading});

/// 焦点卡头：期间名（`headline`）+ 区间（`footnote`，次要色）。
///
/// Prism S05.7：卡头可带一个 32 的图标底座（[leading]），名称与区间仍按
/// 剩余宽度排；底座只在「图标表达业务域」时传（概览趋势卡的路线、
/// 行程汇总卡的路线），纯文字的卡头不传。
///
/// Apple 焕新 R21.4：区间只在这里出现一次。排法由实际宽度决定，不再用
/// 「150% 起改两行」的字号阈值近似：一行放得下时区间靠右、与卡片内容右沿同线；
/// 放不下时整段落到期间名下一行（`s4` 行距、左对齐）。两个文本框各自成行，
/// 日期不会被卡片内容宽的一半挤成「…11月18 / 日」这样的孤字；整段区间再放不下
/// 一行时，只在 DF3 的连接号后换行（「10月20日–」/「11月18日」）。
///
/// 跨年等长区间（连接号前半段本身超过一行）仍由 `Text` 按字折行——那已是本
/// 组件能给出的最窄形态，不做缩字号。
class MileafPeriodHeader extends StatelessWidget {
  const MileafPeriodHeader({
    super.key,
    required this.label,
    this.range,
    this.leading,
    this.trailing,
  });

  /// 名称前的图标底座；为空时不占位。
  final Widget? leading;

  /// 期间名（「近 30 天」「近 7 天驾驶」…）；期间控件已经写过，不再重复。
  final String label;

  /// 区间；读值未到时为空，不占位。
  final PeriodRange? range;

  /// 卡头右端的次要读数（统计趋势卡的「5 趟」等）；为空时不占位。
  ///
  /// 与区间同一套基线补偿：不能靠 Row 居中，否则 13 的字会浮在 17 行盒的
  /// 中线上（Prism S05.5）。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final colors = context.colors;
    final range = this.range;
    final leading = this.leading;
    final trailing = this.trailing;
    if (MileafModuleCard.onSolid(context)) {
      // 迁移期间接住上层传入的旧前景。期间徽章与日期可以整块换行。
      final title = leading is MileafIcon
          ? MileafFocusPill.badge(label: label, icon: leading.name)
          : Text(label, style: type.headline);
      return Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: MileafSpace.s8,
        runSpacing: MileafSpace.s4,
        children: [
          if (leading != null && leading is! MileafIcon) leading,
          Semantics(header: true, child: title),
          if (range != null)
            LayoutBuilder(
              builder: (context, box) => _RangeText(
                range,
                style: type.footnote.copyWith(color: colors.textMuted),
                available: box.maxWidth,
              ),
            ),
          ?trailing,
        ],
      );
    }

    // Prism S05.5：区间是 13/18，名称是 17/24；Wrap 只能顶对齐，靠基线差补一次，
    // 让「本月驾驶」与「3月1日–30日」落在同一条基线上（大字号下随缩放变化）。
    final rangeShift = MileafOptics.baselineShift(
      context,
      style: type.footnote,
      reference: type.headline,
    );
    // Wrap 按内容收缩；铺满可用宽度后 spaceBetween 才把区间推到右沿。约束为
    // 无限时（不会出现在卡片里）退回内容宽度，不抛错。
    final header = LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        return SizedBox(
          width: available.isFinite ? available : null,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.start,
            spacing: MileafSpace.s8,
            runSpacing: MileafSpace.s4,
            children: [
              Semantics(
                header: true,
                child: Text(
                  label,
                  style: type.headline.copyWith(color: colors.text),
                ),
              ),
              if (range != null)
                MileafOptics.down(
                  rangeShift,
                  _RangeText(
                    range,
                    style: type.footnote.copyWith(color: colors.textSecondary),
                    available: available,
                  ),
                ),
            ],
          ),
        );
      },
    );
    if (leading == null && trailing == null) return header;
    // Prism S05.7：图标与标题首行对齐而不是与整块居中对齐——大字号下标题
    // 折成两行时，居中的图标会掉到两行之间。上下偏移由行盒高度算出（32 底座与
    // 20 图标都适用），不再用固定的 s4 近似。
    final leadingHeight = switch (leading) {
      MileafIconBadge(:final size) => size,
      MileafIcon(:final size) => size,
      _ => MileafIconMetrics.cardIcon,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (leading != null) ...[
          MileafOptics.onFirstLine(
            context,
            style: type.headline,
            height: leadingHeight,
            child: leading,
          ),
          const SizedBox(width: MileafSpace.s12),
        ],
        Expanded(child: header),
        if (trailing != null) ...[
          const SizedBox(width: MileafSpace.s8),
          MileafOptics.down(rangeShift, trailing),
        ],
      ],
    );
  }
}

/// 区间：放得下一行就是一段文字；放不下时只在连接号后分成两行。
///
/// 两种情况都按读法朗读（DF3：连接号读作「至」），不把区间念成两半。
class _RangeText extends StatelessWidget {
  const _RangeText(this.range, {required this.style, required this.available});

  final PeriodRange range;
  final TextStyle style;
  final double available;

  @override
  Widget build(BuildContext context) {
    final split = range.text.indexOf(rangeSeparator);
    final painter = TextPainter(
      text: TextSpan(text: range.text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final oneLine = painter.width <= available;
    painter.dispose();
    // 没有连接号（单日等）时没有可用的断点，只能整段交给 Text 自己排。
    final visual = oneLine || split < 0 || split == range.text.length - 1
        ? Text(range.text, style: style)
        : Wrap(
            runSpacing: 0,
            children: [
              Text(range.text.substring(0, split + 1), style: style),
              Text(range.text.substring(split + 1), style: style),
            ],
          );
    return Semantics(
      label: range.reading,
      excludeSemantics: true,
      child: visual,
    );
  }
}
