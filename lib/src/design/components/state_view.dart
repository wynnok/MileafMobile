import 'package:flutter/material.dart';

import '../icons.dart';
import '../layout.dart';
import '../motion.dart';
import '../semantic.dart';
import '../tokens.dart';
import '../typography.dart';

enum StateViewKind { empty, error, loading }

/// Formal empty / error / loading presentation; never a fake all-zero chart.
///
/// R31：整页（默认）用 28 图形、`title2`、`subheadline` 说明与一个操作；
/// 模块内（[compact] true）用 24 图形与 `headline`/`footnote`，自然高度，
/// 适合放进模块卡。
class StateView extends StatelessWidget {
  const StateView({
    super.key,
    required this.kind,
    this.title = '',
    this.message,
    this.actionLabel,
    this.onAction,
    this.actionSemanticLabel,
    this.icon,
    this.onHero = false,
    this.compact = false,
    this.statusLine,
    this.textActionLabel,
    this.onTextAction,
    this.textActionSemanticLabel,
  });

  final StateViewKind kind;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// D-AP08-03：读屏对象名。传「重试读取概览」这类完整对象名，可见文字
  /// 仍用 [actionLabel]；不传时维持原语义（只朗读可见文字）。
  final String? actionSemanticLabel;
  final MileafIconName? icon;
  final bool onHero;

  /// 模块内状态（R31）：更小的图形与文字，自然高度。
  final bool compact;

  /// MG09 三要素之二：时间或原因行（footnote，如「数据截至 14:02」），
  /// 位于说明与动作之间；不传就不出现。
  final String? statusLine;

  /// MG09 三要素之三：文字动作槽（compact 态的下一步动作）。
  /// accentStrong 前景，命中区域不小于 44（[MileafSpace.touch]）。
  final String? textActionLabel;
  final VoidCallback? onTextAction;

  /// D-AP08-03：文字动作槽的读屏对象名。
  final String? textActionSemanticLabel;

  /// Prism S16.3：整页空/错状态的图标 28（原 48 在圆底盘里偏重）。
  static const double _pageIconSize = 28;

  /// Prism S16.3：整页图标的柔和底座边长 56、圆角 16（方底座与 S05.7
  /// 的图标底座语言一致，不再是 S16.1 时期的重圆盘）。
  static const double _pageIconBase = 56;
  static const double _pageIconRadius = 16;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    if (kind == StateViewKind.loading) {
      final label = title.isEmpty ? '正在加载' : title;
      return Semantics(
        label: label,
        excludeSemantics: true,
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: compact ? MileafSpace.s16 : MileafSpace.s32,
            horizontal: compact ? 0 : MileafSpace.s20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SkeletonBlock(width: 160, height: 14),
              const SizedBox(height: MileafSpace.s12),
              const SkeletonBlock(width: 220, height: 10),
              const SizedBox(height: MileafSpace.s8),
              const SkeletonBlock(width: 120, height: 10),
              if (title.isNotEmpty) ...[
                const SizedBox(height: MileafSpace.s8),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: (compact ? type.footnote : type.subheadline).copyWith(
                    color: colors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    // R23.3：错误状态的标题用 text，只有图形与表单校验文字用 error。
    final tone = kind == StateViewKind.error
        ? colors.error
        : onHero
        ? colors.heroMuted
        : colors.textSecondary;
    final titleColor = onHero ? colors.heroText : colors.text;
    final messageColor = onHero ? colors.heroMuted : colors.textSecondary;
    final glyph =
        icon ??
        (kind == StateViewKind.error
            ? MileafIconName.info
            : MileafIconName.route);
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: compact ? MileafSpace.s16 : MileafSpace.s32,
        horizontal: compact ? 0 : MileafSpace.s20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Prism S16.3：整页空/错状态给图标一个柔和同色底座，模块内保持裸图标。
          if (compact)
            MileafIcon(glyph, size: MileafIconMetrics.header, color: tone)
          else
            Container(
              width: _pageIconBase,
              height: _pageIconBase,
              decoration: BoxDecoration(
                color: onHero
                    ? colors.heroText.withValues(alpha: .12)
                    : kind == StateViewKind.error
                    ? colors.error.withValues(alpha: .1)
                    : colors.accentSoft,
                borderRadius: BorderRadius.circular(_pageIconRadius),
              ),
              alignment: Alignment.center,
              child: MileafIcon(glyph, size: _pageIconSize, color: tone),
            ),
          SizedBox(height: compact ? MileafSpace.s12 : MileafSpace.s16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: (compact ? type.headline : type.title2).copyWith(
              color: titleColor,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: MileafSpace.s8),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: (compact ? type.footnote : type.subheadline).copyWith(
                color: messageColor,
              ),
            ),
          ],
          if (statusLine != null) ...[
            const SizedBox(height: MileafSpace.s4),
            Text(
              statusLine!,
              textAlign: TextAlign.center,
              style: type.footnote.copyWith(color: messageColor),
            ),
          ],
          if (onAction != null && actionLabel != null) ...[
            const SizedBox(height: MileafSpace.s12),
            Semantics(
              label: actionSemanticLabel,
              button: true,
              child: TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ),
          ],
          if (onTextAction != null && textActionLabel != null) ...[
            const SizedBox(height: MileafSpace.s4),
            Semantics(
              label: textActionSemanticLabel,
              button: true,
              child: TextButton(
                onPressed: onTextAction,
                style: TextButton.styleFrom(
                  foregroundColor: colors.accentStrong,
                  minimumSize: const Size(MileafSpace.touch, MileafSpace.touch),
                ),
                child: Text(textActionLabel!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// MG09 受限色彩集合：neutral / warning / error / accent 四档，缺省 neutral。
///
/// 页面不得传任意颜色：四档与 DM01 的 [MileafStatusTone] 一一对应，取色统一
/// 转发到 `MileafStatusToneColorResolver.resolveColor`（MG02 全站唯一映射表），
/// 本枚举不再持有自己的映射。
///
/// Deprecated（仅文档标注，避免全库调用点产生诊断）：DM05–DM07 页面包接线时
/// 把参数与调用点直接改用 [MileafStatusTone]，随后删除本枚举。
enum BannerTone { neutral, warning, error, accent }

/// [BannerTone] 到 DM01 状态枚举的转发（对齐状态见实施记录 §7）。
extension BannerToneStatusForward on BannerTone {
  MileafStatusTone get statusTone => switch (this) {
    BannerTone.neutral => MileafStatusTone.neutral,
    BannerTone.warning => MileafStatusTone.warning,
    BannerTone.error => MileafStatusTone.error,
    BannerTone.accent => MileafStatusTone.accent,
  };
}

/// Inline status strip used for stale data and failed resources.
///
/// R31/M11：出现与消失用高度 200ms 与透明度 160ms；状态条在正文流里展开，
/// 不推动阅读锚点之上的内容。
///
/// MG09 三要素：现状句（[InlineBanner.message]）+ 可选时间或原因行
/// （[InlineBanner.statusLine]）+ 可选动作槽（[InlineBanner.actionLabel]）；
/// 色彩收为 [BannerTone] 受限四档。
class InlineBanner extends StatelessWidget {
  const InlineBanner({
    super.key,
    required this.message,
    this.tone = BannerTone.neutral,
    this.actionLabel,
    this.onAction,
    this.actionSemanticLabel,
    this.liveRegion = true,
    this.visible = true,
    this.statusLine,
    this.icon,
  });

  final String message;
  final BannerTone tone;

  /// MG09 三要素之二：时间或原因行（footnote），正文之下；不传就不出现。
  final String? statusLine;
  final MileafIconName? icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// D-AP08-03：动作按钮的读屏对象名（如「重试读取充电数据」）。
  final String? actionSemanticLabel;
  final bool liveRegion;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final color = tone.statusTone.resolveColor(colors);
    // Prism S16：状态条是内容卡的一种，不再用通栏上下发丝线。柔和同色底 +
    // 0.5 边界 + 16 圆角，和卡片语言一致；文字降到 15，避免比标题还重。
    final surface = switch (tone) {
      BannerTone.neutral => colors.surface,
      BannerTone.accent => colors.accentSoft,
      BannerTone.warning || BannerTone.error => Color.alphaBlend(
        color.withValues(alpha: .10),
        colors.surface,
      ),
    };
    final stacked =
        MileafLayout.largeText(context) || (actionLabel?.length ?? 0) > 4;
    final action = onAction == null || actionLabel == null
        ? null
        : Semantics(
            label: actionSemanticLabel,
            button: true,
            child: TextButton(
              style: ButtonStyle(
                textStyle: WidgetStatePropertyAll(type.control),
              ),
              onPressed: onAction,
              child: Text(actionLabel!, textAlign: TextAlign.center),
            ),
          );
    final content = Container(
      margin: const EdgeInsets.only(bottom: MileafSpace.s12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(MileafSpace.s16),
        border: Border.all(color: colors.line, width: MileafStroke.painted),
      ),
      padding: const EdgeInsets.fromLTRB(
        MileafSpace.s12,
        MileafSpace.s8,
        MileafSpace.s12,
        MileafSpace.s8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              MileafIcon(
                icon ?? MileafIconName.info,
                stroke: MileafIconMetrics.controlStroke,
                size: MileafIconMetrics.inline,
                color: color,
              ),
              SizedBox(width: stacked ? MileafSpace.s4 : MileafSpace.s8),
              Expanded(
                child: Semantics(
                  liveRegion: liveRegion,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        message,
                        // V04：状态条正文保持 text，语义色只交给状态图标，
                        // 避免浅色 10% 同色底把状态文字压到 4.5 以下。
                        style: type.subheadline.copyWith(color: colors.text),
                      ),
                      if (statusLine != null) ...[
                        const SizedBox(height: MileafSpace.s4),
                        Text(
                          statusLine!,
                          style: type.footnote.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (!stacked && action != null) action,
            ],
          ),
          if (stacked && action != null) action,
        ],
      ),
    );
    return AnimatedSize(
      duration: MileafLayout.motion(context, MileafDurations.statusHeight),
      curve: MileafCurves.fold,
      alignment: Alignment.topCenter,
      child: AnimatedOpacity(
        duration: MileafLayout.motion(context, MileafDurations.statusOpacity),
        curve: MileafCurves.fade,
        opacity: visible ? 1 : 0,
        child: visible
            ? content
            : const SizedBox(width: double.infinity, height: 0),
      ),
    );
  }
}

/// Static skeleton (R07/R08): a fixed shape in the skeleton tone, so first
/// load shows the module's real structure without an infinite pulse or a
/// shimmer sweep; reduce motion needed no special case because nothing moves.
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({
    super.key,
    required this.width,
    required this.height,
    this.radius = MileafRadius.xs,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: context.colors.skeleton,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}
