import 'package:flutter/material.dart';

import '../brand_mark.dart';

/// Prism S05.5：行内「光学对齐」——用实际字体度量算偏移，不再手写固定 Padding。
///
/// 行首图标（或 32 图标底座）与标题「不在一线」几乎都来自 `Padding(top: s4)`：
/// 那个常数只对某一对字号 + 某一图标高度成立；换组件（20 图标 / 32 底座）、
/// 换字号（headline 17 与 title2 22 同行）或系统放大字体后，误差立刻可见。
/// 这里一次算清两件事：
///
/// - [onFirstLine]：把 [height] 高的图形压到 [style] 首行的视觉中心；
/// - [baselineShift]：让同一行里两种字号的文字共用一条基线（首行顶对齐时）。
///
/// 度量随 `MediaQuery.textScalerOf` 变化，大字号下无需另写分支。
abstract final class MileafOptics {
  static TextPainter _painter(TextStyle style, TextScaler scaler) {
    return TextPainter(
      // 中英混排样本：中文字面高、拉丁字母有升部与降部，取到的行盒与基线
      // 与真实内容一致（纯 'Ag' 会低估中文行盒）。
      text: TextSpan(text: '${BrandMark.productName}Ag', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
  }

  /// 一整行的行盒高度（含上下半行距）。
  static double lineHeight(TextStyle style, TextScaler scaler) {
    final painter = _painter(style, scaler);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// 首行基线到行盒顶的距离。
  static double ascent(TextStyle style, TextScaler scaler) {
    final painter = _painter(style, scaler);
    final distance = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    painter.dispose();
    return distance;
  }

  /// 同一行里 [style] 相对 [reference] 需要的下移量（两者共基线）。
  ///
  /// 正向表示 [style] 的字面更小、需要往下压；负向由调用方决定是否裁掉
  /// （负值时不该用内边距，应改为在 [reference] 一侧补）。
  static double baselineShift(
    BuildContext context, {
    required TextStyle style,
    required TextStyle reference,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final inherited = DefaultTextStyle.of(context).style;
    return ascent(inherited.merge(reference), scaler) -
        ascent(inherited.merge(style), scaler);
  }

  /// 把 [height] 高的行首图形（图标、图标底座）压到 [style] 首行的视觉中心。
  ///
  /// [extraShift] 用于该行文字本身已被 [baselineShift] 下移的情形。
  ///
  /// 图形比行盒高时（32 图标底座配 17/24 标题）不能靠内边距下移——那只会
  /// 越压越低。此时把图形约束成「一行高」再让它居中溢出上下各一半，底座
  /// 中心才真正落在首行中线上：这是 S05.5「图标与文字同线」的实现口径。
  static Widget onFirstLine(
    BuildContext context, {
    required TextStyle style,
    required double height,
    double extraShift = 0,
    required Widget child,
  }) {
    final line = lineHeight(style, MediaQuery.textScalerOf(context));
    final dy = extraShift + (line - height) / 2;
    if (dy > -0.01) return down(dy, child);
    // 行盒比图形矮：占位取「一行高」，图形本身按 [height] 居中溢出上下各
    // 一半（不裁切）。两轴都必须显式给尺寸——OverflowBox 的默认上限取自父
    // 约束，在无界宽（Row 的 mainAxisSize.min 等）下会触发断言。
    return SizedBox(
      width: height,
      height: line,
      child: OverflowBox(
        minWidth: height,
        maxWidth: height,
        minHeight: height,
        maxHeight: height,
        alignment: Alignment.center,
        child: child,
      ),
    );
  }

  /// 下移 [dy]（负值不移动：负值时另一侧必须补，避免裁切命中区）。
  static Widget down(double dy, Widget child) {
    if (dy <= 0.01) return child;
    return Padding(
      padding: EdgeInsets.only(top: dy),
      child: child,
    );
  }
}
