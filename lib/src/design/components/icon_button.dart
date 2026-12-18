import 'package:flutter/material.dart';

import '../icons.dart';
import '../layout.dart';
import '../tokens.dart';
import 'button.dart'
    show MileafPressScale, MileafControlMetrics, MileafPressOverlay;
import 'module.dart';

/// R27 图标按钮的填充形态。
enum MileafIconButtonFill {
  /// 无填充：只在按压与焦点时才出现面。
  none,

  /// 画布上的圆钮用不透明 segmentTrack 色面。
  track,

  /// Prism S05.8：画布与顶栏上的圆钮用 card 面 + 0.5 边界 + Action 蓝图标，
  /// 与原型里期间行右侧的白色刷新圆钮一致。
  surface,
}

/// R27 / Prism S05.8 图标圆钮：视觉 40、图标 20、命中按平台触控尺寸（iOS 44 / Android 48）。
/// 按压无涟漪（§4 M01），禁用 38% textFaint，选中用 accentSoft 底与 accent 图标。
class MileafIconButton extends StatefulWidget {
  const MileafIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.color,
    this.size = MileafIconMetrics.nav,
    this.selected = false,
    this.fill = MileafIconButtonFill.none,
  });

  final MileafIconName icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final double size;
  final bool selected;
  final MileafIconButtonFill fill;

  @override
  State<MileafIconButton> createState() => _MileafIconButtonState();
}

class _MileafIconButtonState extends State<MileafIconButton> {
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = MileafModuleCard.controlColors(context);
    final enabled = widget.onPressed != null;
    final step =
        widget.fill == MileafIconButtonFill.track &&
        (widget.icon == MileafIconName.back ||
            widget.icon == MileafIconName.chevron);
    final color = !enabled
        ? colors.textFaint.withValues(alpha: .38)
        : widget.selected
        ? colors.accent
        : widget.color ??
              (widget.fill == MileafIconButtonFill.surface
                  ? colors.accentStrong
                  : colors.textMuted);
    final fill = widget.selected
        ? colors.accentSoft
        : switch (widget.fill) {
            MileafIconButtonFill.track => colors.segmentTrack,
            MileafIconButtonFill.surface => colors.surface,
            MileafIconButtonFill.none => null,
          };
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        selected: widget.selected,
        label: widget.tooltip,
        child: SizedBox.square(
          dimension: MileafLayout.touchTarget(context),
          child: Focus(
            onFocusChange: (value) => setState(() => _focused = value),
            child: Material(
              color: Colors.transparent,
              // 命中用整块方形（A08）；视觉为 40，步进为 32。
              child: InkWell(
                onTap: widget.onPressed,
                onHighlightChanged: enabled
                    ? (value) => setState(() => _pressed = value)
                    : null,
                customBorder: const CircleBorder(),
                highlightColor: Colors.transparent,
                splashColor: Colors.transparent,
                child: Center(
                  child: MileafPressScale(
                    pressed: _pressed,
                    child: SizedBox.square(
                      dimension: step
                          ? MileafSpace.s32
                          : MileafControlMetrics.iconVisual,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (fill != null)
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: fill,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colors.line,
                                  width: MileafStroke.painted,
                                ),
                              ),
                              child: const SizedBox.expand(),
                            ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: _focused
                                  ? Border.all(
                                      color: colors.focusRing,
                                      width: 2,
                                    )
                                  : null,
                            ),
                            child: const SizedBox.expand(),
                          ),
                          MileafIcon(
                            widget.icon,
                            size: step ? MileafIconMetrics.inline : widget.size,
                            stroke: MileafIconMetrics.controlStroke,
                            color: color,
                          ),
                          Positioned.fill(
                            child: MileafPressOverlay(
                              visible: _pressed,
                              color: colors.pressOverlay,
                              shape: const CircleBorder(),
                            ),
                          ),
                        ],
                      ),
                    ),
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
