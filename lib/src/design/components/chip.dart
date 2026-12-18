import 'package:flutter/material.dart';

import '../layout.dart';
import '../motion.dart';
import '../semantic.dart';
import '../tokens.dart';
import '../typography.dart';
import 'button.dart'
    show MileafPressScale, MileafControlMetrics, MileafPressOverlay;
import 'module.dart';

/// 分段控件的测试与图板用稳定 Key（不含业务数据）。
abstract final class MileafChipKeys {
  const MileafChipKeys._();

  /// 共享轨道容器。
  static const track = ValueKey('segment-track');

  /// 轨道里唯一的选中底（胶囊）。
  static const selected = ValueKey('segment-selected');

  /// 单个分段的胶囊本体（视觉 34/40 高，命中区在它外面的透明带里）。
  static ValueKey<String> capsule(String label) =>
      ValueKey('segment-capsule-$label');
}

/// R27 分段控件：胶囊轨道（[MileafColors.segmentTrack]）+ 唯一胶囊选中底
/// （[MileafColors.segmentSelected]；浅色加 y1/blur4 阴影，深色无阴影）。
///
/// 几何：轨道视觉高 40、选中底 34；命中区用平台触控尺寸（iOS 44 / Android 48）
/// 透明扩展。选中 600，浅色用动作色，深色用正文色。
class StatusChip extends StatefulWidget {
  const StatusChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.enabled = true,
    this.onHero = false,
    this.semanticLabel,
    this.hue,
    this.compact = false,
  });

  final String label;
  final String? semanticLabel;
  final bool selected;
  final VoidCallback? onTap;
  final bool enabled;
  final bool onHero;

  /// 静态标签的业务色相（如 AC/DC 用 energy）。给了色相时标签底色取
  /// `hue.surface`、文字取 `hue.strong`；分段控件与选中态不受影响。
  final MileafHue? hue;

  /// Prism S05.8：静态内联标签（AC/DC、类型等）。
  ///
  /// 紧凑模式取 22 高的视觉盒、无 44pt
  /// 触控盒、不可点击也无按压/焦点态，只保留语义标签；这样它与行首
  /// 17/24 标题首行、进行中胶囊的中心严格同线。分段控件与可点击标签
  /// 保持默认尺寸，不要传 true。
  final bool compact;

  @override
  State<StatusChip> createState() => _StatusChipState();
}

class _StatusChipState extends State<StatusChip> {
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = MileafModuleCard.controlColors(context);
    final type = context.type;
    final selected = widget.selected;
    final enabled = widget.enabled && widget.onTap != null;
    final onHero = widget.onHero;
    final track = ChipTrackScope.maybeOf(context);
    final grouped = track != null;
    final Color background;
    if (grouped) {
      // 共享轨道只画一次选中底，分段本体保持透明。
      background = Colors.transparent;
    } else if (selected) {
      background = colors.segmentSelected;
    } else if (widget.hue != null) {
      background = widget.hue!.surface(colors);
    } else {
      background = colors.segmentTrack;
    }
    final Color foreground;
    if (!widget.enabled) {
      foreground = colors.textSecondary;
    } else if (selected) {
      // 深色选中片是浅色文字（原型 .dark .chosen #f1f7ff），浅色仍是行动蓝。
      foreground = onHero
          ? colors.heroText
          : colors.isDark
          ? colors.text
          : colors.accentStrong;
    } else if (widget.hue != null) {
      foreground = widget.hue!.strong(colors);
    } else {
      foreground = onHero ? colors.heroMuted : colors.textSecondary;
    }
    final compact = widget.compact;
    // Prism S03.4 标签：12/600、高 22、圆角 8（原型 .tag），用于 AC/DC 等
    // 附注标签；分组分段仍用胶囊与 14/600。
    final style =
        (compact
                ? type.caption.copyWith(fontWeight: MileafType.weightSemiBold)
                : selected
                ? type.controlSelected
                : type.control)
            .copyWith(color: foreground);
    final radius = compact
        ? MileafRadius.tagAll
        : BorderRadius.circular(MileafRadius.full);
    // 明暗切换时成对换色，同一主题内仍保留选中动画。
    final capsule = KeyedSubtree(
      key: ValueKey(colors.isDark),
      child: AnimatedContainer(
        key: MileafChipKeys.capsule(widget.label),
        duration: MileafLayout.motion(context, MileafDurations.selection),
        curve: MileafCurves.selection,
        constraints: BoxConstraints(
          minHeight: compact
              ? MileafControlMetrics.tagHeight
              : track?.capsuleHeight ??
                    MileafControlMetrics.segmentSelectedHeight,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: radius,
          boxShadow: selected && !grouped
              ? MileafControlMetrics.selectionShadow(colors)
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact || track?.compactInsets == true
                    ? MileafSpace.s8
                    : MileafSpace.s12,
                vertical: compact ? MileafSpace.inline2 : MileafSpace.s4,
              ),
              child: Text(
                widget.label,
                style: style,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
            Positioned.fill(
              child: MileafPressOverlay(
                visible: _pressed,
                color: colors.pressOverlay,
              ),
            ),
          ],
        ),
      ),
    );
    if (compact) {
      return Semantics(
        label: widget.semanticLabel ?? widget.label,
        excludeSemantics: true,
        child: capsule,
      );
    }
    return Semantics(
      button: widget.onTap != null,
      selected: selected,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.label,
      excludeSemantics: true,
      onTap: enabled ? widget.onTap : null,
      child: Focus(
        onFocusChange: (value) => setState(() => _focused = value),
        child: SizedBox(
          height: MileafLayout.touchTarget(context),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: enabled ? widget.onTap : null,
              onHighlightChanged: enabled
                  ? (value) => setState(() => _pressed = value)
                  : null,
              customBorder: const StadiumBorder(),
              // §4 M01：无涟漪，按压只用 MileafPressOverlay 计时的覆盖层。
              highlightColor: Colors.transparent,
              splashColor: Colors.transparent,
              child: Center(
                widthFactor: 1,
                child: Container(
                  foregroundDecoration: _focused
                      ? BoxDecoration(
                          borderRadius: radius,
                          border: Border.all(color: colors.focusRing, width: 2),
                        )
                      : null,
                  child: MileafPressScale(pressed: _pressed, child: capsule),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Marks chips whose selected surface is painted once by the shared track.
class ChipTrackScope extends InheritedWidget {
  const ChipTrackScope({
    super.key,
    required super.child,
    this.capsuleHeight,
    this.compactInsets = false,
  });
  final bool compactInsets;

  /// 轨道为整行算出的统一胶囊高（≥36）；分段照此对齐，避免大字下长短不齐。
  final double? capsuleHeight;

  static ChipTrackScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChipTrackScope>();

  @override
  bool updateShouldNotify(ChipTrackScope oldWidget) =>
      oldWidget.capsuleHeight != capsuleHeight ||
      oldWidget.compactInsets != compactInsets;
}
