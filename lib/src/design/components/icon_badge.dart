import 'package:flutter/material.dart';

import '../icons.dart';
import '../semantic.dart';
import '../tokens.dart';

/// Prism §5.7 彩色图标底座：32×32 的柔和同色底 + 语义色描边图标。
///
/// 卡片、专题入口、设置分组都用它表达「这一块属于哪个业务域」，而不是把
/// 图标本身染成高饱和色。色相默认 Journey（sky）；[size] / [iconSize] 可覆盖
/// 大字与紧凑场景，V05 圆角 10。
class MileafIconBadge extends StatelessWidget {
  const MileafIconBadge(
    this.icon, {
    super.key,
    this.hue = MileafHue.sky,
    this.size = MileafSpace.iconBase,
    this.iconSize = MileafIconMetrics.badge,
    this.semanticLabel,
  });

  final MileafIconName icon;
  final MileafHue hue;
  final double size;
  final double iconSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final badge = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: hue.surface(colors),
        borderRadius: MileafRadius.smAll,
      ),
      alignment: Alignment.center,
      child: MileafIcon(
        icon,
        size: iconSize,
        color: hue.solid(colors),
        stroke: MileafIconMetrics.controlStroke,
        semanticLabel: semanticLabel,
      ),
    );
    return badge;
  }
}
