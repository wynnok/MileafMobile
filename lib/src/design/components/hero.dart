import 'package:flutter/material.dart';

import '../icons.dart';
import '../layout.dart';
import '../semantic.dart';
import '../tokens.dart';
import '../typography.dart';
import 'button.dart';
import 'module.dart';

/// The one current-state block per page.
///
/// Prism（ADR 0023）：业务焦点卡使用页面 [MileafColors.focused] 给出的语义
/// 色面，22 圆角（[MileafRadius.card]），不再自己加一圈水平内缩——页面边距
/// 由页面统一给 16。状态图形（bolt / moon / offline）仍由 [child] 自带。
class MileafHero extends StatelessWidget {
  const MileafHero({super.key, required this.child, this.semanticLabel});

  final Widget child;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final surface = Material(
      color: colors.hero,
      borderRadius: MileafRadius.cardAll,
      clipBehavior: Clip.hardEdge,
      child: semanticLabel == null
          ? child
          : Semantics(container: true, label: semanticLabel, child: child),
    );
    return surface;
  }
}

/// R31/P01 车况状态图形：充电中闪电、休眠月亮、离线离线图形；不再用圆点。
enum VehicleStatusKind { charging, sleeping, offline }

/// R31/P01：状态图形到 AP01 自绘图标的映射（页面按车况状态选其一）。
MileafIconName vehicleStatusIcon(VehicleStatusKind kind) => switch (kind) {
  VehicleStatusKind.charging => MileafIconName.bolt,
  VehicleStatusKind.sleeping => MileafIconName.moon,
  VehicleStatusKind.offline => MileafIconName.offline,
};

/// Default card box used by the design gallery. Real pages may pass their own
/// vertical rhythm through [MileafHero].
EdgeInsets mileafHeroPadding(BuildContext context) => const EdgeInsets.fromLTRB(
  MileafSpace.cardPad,
  MileafSpace.s20,
  MileafSpace.cardPad,
  MileafSpace.s20,
);

/// V04 只读徽章与入口。中性回退不借用反白色。
class MileafFocusPill extends StatefulWidget {
  const MileafFocusPill.badge({
    super.key,
    required this.label,
    this.icon,
    this.detail,
  }) : onPressed = null;
  const MileafFocusPill.action({
    super.key,
    required this.label,
    required MileafIconName this.icon,
    required VoidCallback this.onPressed,
  }) : detail = null;
  final String? detail;
  final String label;
  final MileafIconName? icon;
  final VoidCallback? onPressed;

  @override
  State<MileafFocusPill> createState() => _MileafFocusPillState();
}

class _MileafFocusPillState extends State<MileafFocusPill> {
  bool _pressed = false;
  bool _focused = false;
  static const gap = 5.0;
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final solid = MileafModuleCard.onSolid(context);
    final action = widget.onPressed != null;
    final ink = solid || !action ? colors.text : colors.accentStrong;
    final style = context.type.footnote.copyWith(
      height: 1.45,
      color: ink,
      fontWeight: action ? MileafType.weightMedium : MileafType.weightSemiBold,
    );
    final label = Text(widget.label, style: style);
    final pill = Container(
      decoration: BoxDecoration(
        color: solid ? colors.accentSoft : colors.segmentTrack,
        borderRadius: MileafRadius.fullAll,
      ),
      foregroundDecoration: _focused
          ? BoxDecoration(
              borderRadius: MileafRadius.fullAll,
              border: Border.all(color: ink, width: 2),
            )
          : null,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (action)
            Positioned.fill(
              child: MileafPressOverlay(
                visible: _pressed,
                color: colors.pressOverlay,
              ),
            ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 10,
              vertical: action ? gap : MileafSpace.s4,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon case final icon?) ...[
                  MileafIcon(
                    icon,
                    size: 15,
                    color: ink,
                    stroke: MileafIconMetrics.controlStroke,
                  ),
                  const SizedBox(width: gap),
                ],
                Flexible(
                  child: widget.detail == null
                      ? label
                      : Wrap(
                          spacing: gap,
                          children: [
                            label,
                            Text(
                              widget.detail!,
                              style: style.copyWith(
                                color: colors.textMuted,
                                fontWeight: MileafType.weightMedium,
                              ),
                            ),
                          ],
                        ),
                ),
                if (action) ...[
                  // 原型尾箭头向文字收近 2，抵消字形左侧留白。
                  const SizedBox(width: gap - MileafSpace.inline2),
                  MileafIcon(
                    MileafIconName.chevron,
                    size: 13,
                    color: ink,
                    stroke: MileafIconMetrics.controlStroke,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (!action) return pill;
    final touch = MileafLayout.touchTarget(context);
    return Semantics(
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onPressed,
          onHighlightChanged: (value) => setState(() => _pressed = value),
          onFocusChange: (value) => setState(() => _focused = value),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: touch, minWidth: touch),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: MileafPressScale(pressed: _pressed, child: pill),
            ),
          ),
        ),
      ),
    );
  }
}
