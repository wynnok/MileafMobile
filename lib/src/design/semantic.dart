import 'package:flutter/material.dart';

import 'tokens.dart';

/// Semantic colour layer for「行笺」appearance v2.
///
/// Pages consume these tokens (or the components built on them); they never
/// reference primitive hex values directly. Every colour is neutral except the
/// accent, which has two strengths: [accent] for graphics (≥3:1) and
/// [accentStrong] for text and solid fills (≥4.5:1).
@immutable
class MileafColors extends ThemeExtension<MileafColors> {
  const MileafColors({
    required this.isDark,
    required this.canvas,
    required this.hero,
    required this.surface,
    required this.surfaceRaised,
    required this.text,
    required this.textMuted,
    required this.textFaint,
    required this.textOnAccent,
    required this.accent,
    required this.accentStrong,
    required this.accentPressed,
    required this.accentSoft,
    required this.accentHero,
    required this.reference,
    required this.warning,
    required this.error,
    required this.line,
    required this.lineStrong,
    required this.heroText,
    required this.heroMuted,
    required this.heroFaint,
    required this.nav,
    required this.navigationSurface,
    required this.navigationRaised,
    required this.navigationActive,
    required this.navigationPress,
    required this.scrim,
    required this.skeleton,
    required this.sheetShadow,
  });

  Color get textSecondary => textMuted;

  /// 顶栏镜片与底栏 glassLens 系列独立。
  Color get lens => isDark ? MileafPalette.lensDark : MileafPalette.lensLight;

  /// 浅色画布上的小字继续用 warning，警告图形用 V02。
  Color get warningGraphic =>
      isDark ? warning : MileafPalette.warningGraphicLight;

  Color get controlBorder => isDark
      ? MileafPalette.controlBorderDark
      : MileafPalette.controlBorderLight;

  /// Neutral inset track with a tinted selected lens.
  Color get segmentTrack =>
      isDark ? MileafPalette.controlTrackDark : MileafPalette.segmentTrackLight;
  Color get segmentSelected => isDark
      ? MileafPalette.segmentSelectedDark
      : MileafPalette.segmentSelectedLight;
  Color get segmentBorder =>
      isDark ? MileafPalette.segmentBorderDark : controlBorder;

  /// Prism §5.6：内容卡片的外描边与极轻阴影；卡片面用 [surface]。
  Color get cardBorder => line;
  List<BoxShadow> get cardShadow =>
      isDark ? MileafElevation.cardDark : MileafElevation.cardLight;

  Color get navigationSolid => isDark ? navigationRaised : navigationSurface;

  /// 实色底栏上的选中底。底栏本身就是 surface，所以这里用分段轨道的中性档，
  /// 否则会出现「白底浮白块」——选中只剩颜色，没有位置标记。
  Color get navigationSelection => isDark
      ? MileafPalette.navigationSelectionDark
      : MileafPalette.navigationSelectionLight;

  /// ADR 0023 S18.3：底栏冻结——描边不跟随 Prism 的 line/lineStrong。
  Color get navigationBorder => isDark
      ? MileafPalette.navigationBorderDark
      : MileafPalette.navigationBorderLight;

  /// 根底栏未选目的地的文字与图标：玻璃与实色两条路径共用，只服务根底栏。
  Color get navigationLabel => isDark
      ? MileafPalette.navigationLabelDark
      : MileafPalette.navigationLabelLight;
  Color get navigationHighlight =>
      isDark ? MileafPalette.navHighlightDark : MileafPalette.navHighlightLight;
  List<BoxShadow> get navigationShadow =>
      isDark ? MileafElevation.navigationDark : MileafElevation.navigationLight;

  /// 液态玻璃（ADR 0013）：玻璃体上下沿、顶部受光带、下沿弯月、端头增厚。
  ///
  /// 玻璃只叠加本模式的中性色——浅色用白、深色用近黑——所以它只会把
  /// 背后内容朝 canvas 方向推，正文与图标对比不因透明度下降。
  Color get glassFillTop =>
      isDark ? MileafPalette.glassDarkTop : MileafPalette.glassLightTop;
  Color get glassFillBottom =>
      isDark ? MileafPalette.glassDarkBottom : MileafPalette.glassLightBottom;
  Color get glassSheen =>
      isDark ? MileafPalette.glassDarkSheen : MileafPalette.glassLightSheen;
  Color get glassMeniscus => isDark
      ? MileafPalette.glassDarkMeniscus
      : MileafPalette.glassLightMeniscus;

  /// 端头增厚：胶囊两端的弯曲侧壁沿视线方向更厚，受光更亮（只压左右两端）。
  Color get glassLip =>
      isDark ? MileafPalette.glassDarkLip : MileafPalette.glassLightLip;

  /// 受光边缘：顶边最亮、两侧衰减、底沿最暗。
  GlassEdge get glassEdge => isDark
      ? const GlassEdge(
          top: MileafPalette.glassRimDarkTop,
          side: MileafPalette.glassRimDarkSide,
          bottom: MileafPalette.glassRimDarkBottom,
          inner: MileafPalette.glassInnerDark,
        )
      : const GlassEdge(
          top: MileafPalette.glassRimLightTop,
          side: MileafPalette.glassRimLightSide,
          bottom: MileafPalette.glassRimLightBottom,
          inner: MileafPalette.glassInnerLight,
        );

  /// 实体色面用较细的受光边，反光集中在上沿。
  GlassEdge get tintedGlassEdge => isDark
      ? const GlassEdge(
          top: Color(0x38FFFFFF),
          side: Color(0x1AFFFFFF),
          bottom: Color(0x14000000),
          inner: Color(0x0D000000),
        )
      : const GlassEdge(
          top: Color(0xF5FFFFFF),
          side: Color(0x140E1319),
          bottom: Color(0x200E1319),
          inner: Color(0x100E1319),
        );

  /// 选中镜片：比底栏更密的一层玻璃，自带更亮的顶边与自己的受光带。
  ///
  /// 受光带只在底栏镜片打开（`MileafGlassLens(sheen: true)`）；顶栏的车辆胶囊与
  /// 设置圆钮贴在磨砂顶栏上、不叠在内容上，仍按规格 §3 的顶栏取值。
  Color get glassLensSheen => isDark
      ? MileafPalette.glassDarkLensSheen
      : MileafPalette.glassLightLensSheen;

  Color get glassLensTop =>
      isDark ? MileafPalette.glassDarkLensTop : MileafPalette.glassLightLensTop;
  Color get glassLensBottom => isDark
      ? MileafPalette.glassDarkLensBottom
      : MileafPalette.glassLightLensBottom;
  GlassEdge get glassLensEdge => isDark
      ? const GlassEdge(
          top: MileafPalette.glassLensRimDarkTop,
          side: MileafPalette.glassLensRimDarkSide,
          bottom: MileafPalette.glassLensRimDarkBottom,
          inner: MileafPalette.glassLensInnerDark,
        )
      : const GlassEdge(
          top: MileafPalette.glassLensRimLightTop,
          side: MileafPalette.glassLensRimLightSide,
          bottom: MileafPalette.glassLensRimLightBottom,
          inner: MileafPalette.glassLensInnerLight,
        );

  List<BoxShadow> get glassShadow => isDark
      ? MileafElevation.glassNavigationDark
      : MileafElevation.glassNavigationLight;
  List<BoxShadow> get glassLensShadow =>
      isDark ? MileafElevation.glassLensDark : MileafElevation.glassLensLight;

  /// Dark: neutral cold black, one accent for graphics and text.
  const MileafColors.dark()
    : isDark = true,
      canvas = MileafPalette.canvasDark,
      hero = MileafPalette.slate900,
      surface = MileafPalette.slate900,
      surfaceRaised = MileafPalette.slate850,
      text = MileafPalette.mist0,
      textMuted = MileafPalette.mist400,
      textFaint = MileafPalette.mist600,
      textOnAccent = MileafPalette.slate950,
      accent = MileafPalette.brandForegroundDark,
      accentStrong = MileafPalette.brandForegroundDark,
      accentPressed = MileafPalette.brandForegroundDark,
      accentSoft = MileafPalette.accentSoftDark,
      accentHero = MileafPalette.brandForegroundDark,
      reference = MileafPalette.steel300,
      warning = MileafPalette.amber400,
      error = MileafPalette.red400,
      line = MileafPalette.lineDark,
      lineStrong = MileafPalette.lineStrongDark,
      heroText = MileafPalette.mist0,
      heroMuted = MileafPalette.mist400,
      heroFaint = MileafPalette.mist600,
      nav = MileafPalette.navDark,
      navigationSurface = MileafPalette.navigationSurfaceDark,
      navigationRaised = MileafPalette.navigationRaisedDark,
      navigationActive = MileafPalette.navigationActiveDark,
      navigationPress = MileafPalette.navigationPressDark,
      scrim = MileafPalette.scrimDark,
      skeleton = MileafPalette.skeletonDark,
      sheetShadow = MileafElevation.sheetDark;

  /// Light uses the same content hierarchy as the rest of the page.
  const MileafColors.light()
    : isDark = false,
      canvas = MileafPalette.canvasLight,
      hero = MileafPalette.cardLight,
      surface = MileafPalette.cardLight,
      surfaceRaised = MileafPalette.cardLight,
      text = MileafPalette.graphite900,
      textMuted = MileafPalette.graphite600,
      textFaint = MileafPalette.graphite500,
      textOnAccent = MileafPalette.paper0,
      accent = MileafPalette.brand,
      accentStrong = MileafPalette.brandStrongLight,
      accentPressed = MileafPalette.brandStrongLight,
      accentSoft = MileafPalette.accentSoftLight,
      accentHero = MileafPalette.brand,
      reference = MileafPalette.steel500,
      warning = MileafPalette.amber500,
      error = MileafPalette.red600,
      line = MileafPalette.lineLight,
      lineStrong = MileafPalette.lineStrongLight,
      heroText = MileafPalette.graphite900,
      heroMuted = MileafPalette.graphite600,
      heroFaint = MileafPalette.graphite500,
      nav = MileafPalette.navLight,
      navigationSurface = MileafPalette.paper0,
      navigationRaised = MileafPalette.paper0,
      navigationActive = MileafPalette.navigationActiveLight,
      navigationPress = MileafPalette.navigationPressLight,
      scrim = MileafPalette.scrimLight,
      skeleton = MileafPalette.skeletonLight,
      sheetShadow = MileafElevation.sheetLight;

  final bool isDark;
  final Color canvas;
  final Color hero;
  final Color surface;
  final Color surfaceRaised;
  final Color text;
  final Color textMuted;
  final Color textFaint;
  final Color textOnAccent;

  /// Graphics only: chart lines, progress, indicators, icons, switches.
  final Color accent;

  /// Text and solid fills: links, selected labels, primary button fill.
  final Color accentStrong;

  /// Pressed accent. Unused since §7.2 routes press feedback to `accentSoft`;
  /// kept only so this batch does not change the token surface (AV08 may drop it).
  final Color accentPressed;

  final Color accentSoft;
  final Color accentHero;
  final Color reference;
  final Color warning;
  final Color error;
  final Color line;
  final Color lineStrong;
  final Color heroText;
  final Color heroMuted;
  final Color heroFaint;
  final Color nav;
  final Color navigationSurface;
  final Color navigationRaised;
  final Color navigationActive;
  final Color navigationPress;
  final Color scrim;
  final Color skeleton;
  final List<BoxShadow> sheetShadow;

  static MileafColors of(BuildContext context) {
    final colors = Theme.of(context).extension<MileafColors>();
    assert(colors != null, 'MileafColors extension missing from ThemeData');
    return colors ??
        (Theme.of(context).brightness == Brightness.dark
            ? const MileafColors.dark()
            : const MileafColors.light());
  }

  /// Shared chart fallback series. Data-specific charts resolve their own hues.
  Color get seriesPrimary => accent;
  Color get seriesSecondary =>
      isDark ? MileafPalette.brandSeriesDark : MileafPalette.brandSeriesLight;
  Color get seriesNeutral => textFaint;

  Color seriesColor(int index, {MileafHue? hue}) => switch (index % 3) {
    0 => hue?.solid(this) ?? seriesPrimary,
    1 => hue?.secondarySeries(this) ?? seriesSecondary,
    _ => seriesNeutral,
  };

  /// 实心按钮随明暗成对换档，独立于实色焦点的链接色和主题插值。
  Color get primaryAction =>
      isDark ? MileafPalette.brandForegroundDark : MileafPalette.brand;
  Color get onPrimaryAction =>
      isDark ? MileafPalette.slate950 : MileafPalette.paper0;

  /// Focus ring is the only 2px accent stroke.
  Color get focusRing => accentStrong;

  /// 4% (dark) / 6% (light) press overlay on content rows.
  Color get pressOverlay =>
      isDark ? MileafPalette.pressOverlayDark : MileafPalette.pressOverlayLight;

  /// 同类内容卡统一底色。混合数据组共享低彩度中性面。
  Color cardSurface([MileafHue? hue]) {
    if (hue == null) {
      return isDark ? MileafPalette.cardDark : MileafPalette.cardLight;
    }
    return isDark ? hue._ramp.cardDark : hue._ramp.cardLight;
  }

  /// V03–V04 实色焦点一次解析整组，亮图形不参与正文取色。
  ({
    Color fill,
    Color text,
    Color muted,
    Color heroAccent,
    Color divider,
    Color capsule,
    Color rim,
  })
  focusCard(MileafHue hue) => (
    fill: isDark ? hue._ramp.focusDark : hue._ramp.focusLight,
    text: MileafPalette.paper0,
    muted: isDark
        ? MileafPalette.focusSecondaryDark
        : MileafPalette.focusSecondaryLight,
    heroAccent: isDark ? hue._ramp.heroAccentDark : hue._ramp.heroAccentLight,
    divider: isDark
        ? MileafPalette.focusDividerDark
        : MileafPalette.focusDividerLight,
    capsule: isDark
        ? MileafPalette.focusCapsuleDark
        : MileafPalette.focusCapsuleLight,
    rim: focusRim,
  );

  Color get focusRim =>
      isDark ? MileafPalette.focusRimDark : MileafPalette.focusRimLight;

  /// 焦点的底色与前景按同一亮度档切换。
  MileafColors focused(MileafHue hue) {
    final palette = focusCard(hue);
    return copyWith(
      canvas: palette.fill,
      hero: palette.fill,
      surface: palette.fill,
      text: palette.text,
      textMuted: palette.muted,
      textFaint: palette.muted,
      heroText: palette.text,
      heroMuted: palette.muted,
      heroFaint: palette.muted,
      accent: palette.text,
      accentStrong: palette.text,
      accentHero: palette.heroAccent,
      accentSoft: palette.capsule,
      line: palette.divider,
      lineStrong: palette.divider,
    );
  }

  @override
  MileafColors copyWith({
    bool? isDark,
    Color? canvas,
    Color? hero,
    Color? surface,
    Color? surfaceRaised,
    Color? text,
    Color? textMuted,
    Color? textFaint,
    Color? textOnAccent,
    Color? accent,
    Color? accentStrong,
    Color? accentPressed,
    Color? accentSoft,
    Color? accentHero,
    Color? reference,
    Color? warning,
    Color? error,
    Color? line,
    Color? lineStrong,
    Color? heroText,
    Color? heroMuted,
    Color? heroFaint,
    Color? nav,
    Color? scrim,
    Color? skeleton,
    List<BoxShadow>? sheetShadow,
  }) => MileafColors(
    isDark: isDark ?? this.isDark,
    canvas: canvas ?? this.canvas,
    hero: hero ?? this.hero,
    surface: surface ?? this.surface,
    surfaceRaised: surfaceRaised ?? this.surfaceRaised,
    text: text ?? this.text,
    textMuted: textMuted ?? this.textMuted,
    textFaint: textFaint ?? this.textFaint,
    textOnAccent: textOnAccent ?? this.textOnAccent,
    accent: accent ?? this.accent,
    accentStrong: accentStrong ?? this.accentStrong,
    accentPressed: accentPressed ?? this.accentPressed,
    accentSoft: accentSoft ?? this.accentSoft,
    accentHero: accentHero ?? this.accentHero,
    reference: reference ?? this.reference,
    warning: warning ?? this.warning,
    error: error ?? this.error,
    line: line ?? this.line,
    lineStrong: lineStrong ?? this.lineStrong,
    heroText: heroText ?? this.heroText,
    heroMuted: heroMuted ?? this.heroMuted,
    heroFaint: heroFaint ?? this.heroFaint,
    nav: nav ?? this.nav,
    navigationSurface: navigationSurface,
    navigationRaised: navigationRaised,
    navigationActive: navigationActive,
    navigationPress: navigationPress,
    scrim: scrim ?? this.scrim,
    skeleton: skeleton ?? this.skeleton,
    sheetShadow: sheetShadow ?? this.sheetShadow,
  );

  @override
  MileafColors lerp(covariant MileafColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    // 卡片色面按亮暗分档，正文与同一分档同步换色。
    final content = t < .5 ? this : other;
    return MileafColors(
      isDark: content.isDark,
      canvas: mix(canvas, other.canvas),
      hero: mix(hero, other.hero),
      surface: content.surface,
      surfaceRaised: mix(surfaceRaised, other.surfaceRaised),
      text: content.text,
      textMuted: content.textMuted,
      textFaint: content.textFaint,
      textOnAccent: mix(textOnAccent, other.textOnAccent),
      accent: mix(accent, other.accent),
      accentStrong: mix(accentStrong, other.accentStrong),
      accentPressed: mix(accentPressed, other.accentPressed),
      accentSoft: mix(accentSoft, other.accentSoft),
      accentHero: mix(accentHero, other.accentHero),
      reference: mix(reference, other.reference),
      warning: mix(warning, other.warning),
      error: mix(error, other.error),
      line: mix(line, other.line),
      lineStrong: mix(lineStrong, other.lineStrong),
      heroText: mix(heroText, other.heroText),
      heroMuted: mix(heroMuted, other.heroMuted),
      heroFaint: mix(heroFaint, other.heroFaint),
      nav: mix(nav, other.nav),
      navigationSurface: mix(navigationSurface, other.navigationSurface),
      navigationRaised: mix(navigationRaised, other.navigationRaised),
      navigationActive: mix(navigationActive, other.navigationActive),
      navigationPress: mix(navigationPress, other.navigationPress),
      scrim: mix(scrim, other.scrim),
      skeleton: mix(skeleton, other.skeleton),
      sheetShadow:
          BoxShadow.lerpList(sheetShadow, other.sheetShadow, t) ?? const [],
    );
  }
}

/// 一圈受光边缘：顶边、两侧、底沿，以及压在下半圈的内缘细线。
///
/// 浅色玻璃压在亮内容上时边缘收暗（内缘取石墨），深色玻璃压在暗内容上时
/// 边缘提亮（内缘取白）；同一个 [GlassEdge] 因此能表达两种极性。
@immutable
class GlassEdge {
  const GlassEdge({
    required this.top,
    required this.side,
    required this.bottom,
    required this.inner,
  });

  final Color top;
  final Color side;
  final Color bottom;
  final Color inner;

  @override
  bool operator ==(Object other) =>
      other is GlassEdge &&
      other.top == top &&
      other.side == side &&
      other.bottom == bottom &&
      other.inner == inner;

  @override
  int get hashCode => Object.hash(top, side, bottom, inner);
}

extension MileafColorsContext on BuildContext {
  /// Shorthand for the semantic palette: `context.colors.accent`.
  MileafColors get colors => MileafColors.of(this);
}

/// Shared colour roles for data marks, text and card surfaces (ADR 0021).
enum MileafHue {
  sky(MileafHueRamp.sky),
  mint(MileafHueRamp.mint),
  teal(MileafHueRamp.teal),
  coral(MileafHueRamp.coral),
  mutedPlum(MileafHueRamp.mutedPlum),
  plum(MileafHueRamp.plum),
  sand(MileafHueRamp.sand);

  const MileafHue(this._ramp);

  final MileafHueRamp _ramp;

  Color activitySelection(MileafColors colors) =>
      solid(colors).withValues(alpha: .16);

  Color activityBand(MileafColors colors, {required bool highlighted}) =>
      highlighted ? strong(colors) : solid(colors).withValues(alpha: .72);

  /// The fill of an outlined chart marker.
  Color get marker => _ramp.marker;

  Color solid(MileafColors colors) =>
      colors.isDark ? _ramp.graphicDark : _ramp.graphicLight;

  Color strong(MileafColors colors) =>
      colors.isDark ? _ramp.textDark : _ramp.textLight;

  /// 业务语义色面（Prism §5.2 JourneySurface / EnergySurface 等）。
  Color surface(MileafColors colors) =>
      colors.isDark ? _ramp.cardDark : _ramp.cardLight;

  /// 进度轨道、SOC 区间底色等浅一档的同色相档位。
  Color track(MileafColors colors) =>
      colors.isDark ? _ramp.trackDark : _ramp.trackLight;

  /// 色面上的文字（= strong，语义别名，便于页面就近读取）。
  Color onSurface(MileafColors colors) => strong(colors);

  /// Paired series for comparisons within the same data domain.
  Color secondarySeries(MileafColors colors) => this == mint
      ? (colors.isDark
            ? MileafHueRamp.mintSeriesDark
            : MileafHueRamp.mintSeriesLight)
      : strong(colors);
}

/// Data identity determines colour consistently across pages.
enum MileafDataDomain { journey, energy, efficiency, cost, climate, dwell }

extension MileafDataDomainTone on MileafDataDomain {
  MileafHue get hue => switch (this) {
    MileafDataDomain.journey => MileafHue.sky,
    MileafDataDomain.energy => MileafHue.mint,
    MileafDataDomain.efficiency => MileafHue.teal,
    MileafDataDomain.cost => MileafHue.coral,
    MileafDataDomain.climate => MileafHue.sand,
    MileafDataDomain.dwell => MileafHue.mutedPlum,
  };

  Color solid(MileafColors colors) => hue.solid(colors);
  Color strong(MileafColors colors) => hue.strong(colors);
}

/// MG02（days-matter-migration.md §4）状态取色的受限枚举。
///
/// 这是 DM04 StateView / InlineBanner 色彩参数的数据源：页面只能表达
/// 「这个状态属于哪一类」，不能直接传任意颜色；具体取色由
/// [MileafStatusToneColorResolver] 按当前 [MileafColors] 统一解析。
///
/// 全站唯一映射表（MG02）：
///
/// | 状态 | tone | 解析色 |
/// | --- | --- | --- |
/// | 进行中 / 加载 | [MileafStatusTone.accent] | `accentStrong` |
/// | 警示（数据异常、Key 失效） | [MileafStatusTone.warning] | `warningGraphic` |
/// | 失败 / 破坏 | [MileafStatusTone.error] | `error` |
/// | 缺失 / 未知 / 未记录 | [MileafStatusTone.neutral] | `textSecondary` |
///
/// 缺失 / 未知 / 未记录数据**禁止任何彩色**：一律中性（textSecondary，
/// 配「—」或口径旁注），由守卫测试在 token 级钉住（neutral 解析结果
/// 不得等于 accent / warning / error）。进行中胶囊维持中性底
///（[MileafColors.segmentTrack]），只有状态文字/图形走 accent。
///
/// 参照 / 基线（`reference`）**不入本枚举**：它是图表读值的对比角色，
/// 不是状态角色——需要表达「参照」时由图表与读值组件直接使用
/// [MileafColors.reference]，不经状态枚举转发，避免「参照」被误当成
/// 一种状态信号。
enum MileafStatusTone { neutral, accent, warning, error }

/// [MileafStatusTone] 的取色解析：给定 tone 与当前 [MileafColors]，
/// 返回该状态应使用的语义色。
///
/// accent 态解析为 [MileafColors.accentStrong]（文字级强度，对内容底
/// ≥4.5:1）；图形级 [MileafColors.accent] 不进入状态取色。签名保持
/// 简单稳定（tone + MileafColors → Color）：DM04 的 StateView /
/// InlineBanner 参数枚举以此为准，后续扩展不得改变现有四值的解析结果。
extension MileafStatusToneColorResolver on MileafStatusTone {
  Color resolveColor(MileafColors colors) => switch (this) {
    MileafStatusTone.neutral => colors.textSecondary,
    MileafStatusTone.accent => colors.accentStrong,
    MileafStatusTone.warning => colors.warningGraphic,
    MileafStatusTone.error => colors.error,
  };
}
