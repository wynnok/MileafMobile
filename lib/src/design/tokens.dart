import 'package:flutter/material.dart';

/// Primitive palette for the「行笺」appearance v2 system (ADR 0006, Spec §2.2).
///
/// Raw colour values are only allowed here (and in [MileafElevation]); pages
/// and components consume the semantic tokens in `semantic.dart`.
///
abstract final class MileafPalette {
  const MileafPalette._();

  /// ADR 0024 V02。无域图表的副色与动作色保持至少 1.4:1。
  static const brand = Color(0xFF2B54F5);
  static const brandSeriesLight = Color(0xFF1088C2);
  static const brandSeriesDark = Color(0xFF387DF0);
  static const brandStrongLight = brand;
  static const brandForegroundDark = Color(0xFF789BFF);

  static const lensLight = Color(0xE6FFFFFF);
  static const lensDark = Color(0xEB1C202C);
  static const focusSecondaryLight = Color.fromRGBO(255, 255, 255, .90);
  static const focusSecondaryDark = Color.fromRGBO(255, 255, 255, .84);
  static const focusDividerLight = Color.fromRGBO(255, 255, 255, .22);
  static const focusDividerDark = Color.fromRGBO(255, 255, 255, .18);
  static const focusCapsuleLight = Color.fromRGBO(0, 0, 0, .16);
  static const focusCapsuleDark = Color.fromRGBO(255, 255, 255, .14);
  static const focusRimLight = Color.fromRGBO(255, 255, 255, .16);
  static const focusRimDark = focusCapsuleDark;

  /// Material 导航主题也冻结在切换前的解析值。
  static const navIndicatorLight = Color(0xFFEAF2FF);
  static const navIndicatorDark = Color(0xFF1A3150);
  static const navCaptionLight = Color(0xFF475569);
  static const navCaptionDark = Color(0xFFB4C0D0);
  static const navIconLight = Color(0xFF59697D);
  static const navIconDark = Color(0xFFA4B2C6);

  /// Existing destination and interaction colours reserved for the bottom bar.
  static const navigationActiveLight = Color(0xFF0B62C4);
  static const navigationActiveDark = Color(0xFF64A8FF);
  static const navigationPressLight = Color(0xFFDCEBFD);
  static const navigationPressDark = Color(0x2964A8FF);

  /// 深色中性：hero / canvas / surface / surfaceRaised。
  static const slate1000 = Color(0xFF060B12);
  static const slate950 = Color(0xFF0B0C10);
  static const slate900 = Color(0xFF15171F);
  static const slate850 = Color(0xFF1B2431);

  /// 浅色中性：canvas / surface。
  static const canvasLight = Color(0xFFF5F5F7);
  static const canvasDark = slate950;
  static const cardLight = Color(0xFFFFFFFF);
  static const cardDark = slate900;
  static const segmentTrackLight = Color(0xFFE9ECF2);
  static const controlTrackDark = Color(0xFF202431);
  static const segmentSelectedLight = Color(0xFFFFFFFF);
  static const segmentSelectedDark = Color(0xFF2D3347);
  static const segmentBorderDark = Color.fromRGBO(255, 255, 255, .12);
  static const navigationSurfaceDark = Color(0xFF12161C);
  static const navigationRaisedDark = Color(0xFF191E25);
  static const navigationSelectionLight = Color(0xFFE6E9ED);
  static const navigationSelectionDark = Color(0xFF343C46);

  static const paper0 = Color(0xFFFFFFFF);

  /// 深色正文与 hero 内三级文字。
  static const mist0 = Color(0xFFF5F7FA);
  static const mist400 = Color(0xFFB4BCCB);
  static const mist500 = Color(0xFFA4B2C6);
  static const mist550 = Color(0xFFA4B2C6);
  static const mist600 = Color(0xFF939CAE);

  /// 浅色正文。
  static const graphite900 = Color(0xFF111318);
  static const graphite600 = Color(0xFF4B5262);
  static const graphite500 = Color(0xFF5F6778);

  /// V02 必要控件边界。
  static const controlBorderLight = Color(0xFF798294);
  static const controlBorderDark = Color(0xFF737D92);

  /// 参照/基线，两模式都是中性石墨。
  /// Prism：浅色参照文字需 4.5:1（原 4.39 差一档），加深到 5.09。
  static const steel500 = Color(0xFF5B6A7D);
  static const steel300 = Color(0xFF8B98AB);

  /// V02 警告图形。旧页直接用 warning 在 canvas 写小字，保留深一档。
  static const warningGraphicLight = Color(0xFFB35900);
  static const amber500 = Color(0xFF8A5C00);
  static const amber400 = Color(0xFFFFC94D);
  static const red600 = Color(0xFFD42A3B);
  static const red400 = Color(0xFFFF7382);

  /// 浅色 hero 锚点。Spec §2.2 的 slate 档位只覆盖深色，浅色 hero 是独立取值。
  static const heroLight = Color(0xFFFFFFFF);

  /// Alpha-based lines and overlays; kept here so pages never mix their own.
  static const lineDark = Color(0x1AE2E8F8);
  static const lineStrongDark = Color(0x2CE2E8F8);
  static const lineLight = Color(0x14111318);
  static const lineStrongLight = Color(0x24111318);
  static const navDark = Color(0xE60A0B0D); // 10,11,13 · 90%
  static const navLight = Color(0xE0FFFFFF); // 88%
  static const navHighlightDark = Color(0x1AFFFFFF); // 10%
  static const navHighlightLight = Color(0x59FFFFFF); // 35%
  static const scrimDark = Color(0x80000000); // 50%
  static const scrimLight = Color(0x590A101A); // 35%
  static const skeletonDark = Color(0x12F1F5F9); // 7%
  static const skeletonLight = Color(0x101E3353); // 6%
  static const accentSoftDark = Color(0xFF1D2645); // 行动柔光面
  static const accentSoftLight = Color(0xFFEBF0FF);

  /// 按压叠色沿用 Prism 前的取值：底栏按压高光直接吃这一档，而底栏冻结
  /// （ADR 0023 S18.3），所以不能跟着 Prism 的中性色一起改。
  static const pressOverlayDark = Color(0x0AF2F4F7); // 4%
  static const pressOverlayLight = Color(0x0F0E1319); // 6%

  /// V04 普通卡片阴影。
  static const cardShadowLight = Color(0x080D1224);
  static const cardShadowDark = Color(0x38000000);

  /// 液态玻璃底栏（ADR 0013，2026-11-18 按「液态玻璃再透一层」重定）。
  ///
  /// 五组值分别是「玻璃体上下沿」、顶部受光带、下沿弯月增厚、两侧端头折射
  /// 增厚，以及选中镜片；再往后是内外两圈受光边缘。
  ///
  /// 浅色以白、深色以近黑叠色，因此玻璃只会把浅色内容提亮、把深色内容压暗；
  /// 标签带的叠色总量压在 ≤32%（浅）/ ≤52%（深）以内，背后的色块还能透出来
  /// （L10），正文对比靠未选目的地的深一档文字补足（L03/L04）。深色现值为
  /// 50.7%，只剩 1.3pp 余量——再加浓深色就要同时重跑渲染对比断言。
  static const glassLightTop = Color(0x1FFFFFFF); // 白 · 12%
  static const glassLightBottom = Color(0x33FFFFFF); // 白 · 20%
  static const glassLightSheen = Color(0x40FFFFFF); // 白 · 25%
  static const glassLightMeniscus = Color(0x14FFFFFF); // 白 · 8%
  static const glassLightLip = Color(0x100E1319); // 14,19,25 · 6%
  static const glassLightLensTop = Color(0x8CFFFFFF); // 白 · 55%
  static const glassLightLensBottom = Color(0x66FFFFFF); // 白 · 40%
  static const glassLightLensSheen = Color(0x66FFFFFF); // 白 · 40%

  static const glassDarkTop = Color(0x4A0A0B0D); // 10,11,13 · 29%
  static const glassDarkBottom = Color(0x730A0B0D); // 45%
  static const glassDarkSheen = Color(0x1FFFFFFF); // 白 · 12%
  static const glassDarkMeniscus = Color(0x4D000000); // 黑 · 30%
  static const glassDarkLip = Color(0x1AFFFFFF); // 白 · 10%
  static const glassDarkLensTop = Color(0x14FFFFFF); // 白 · 8%
  static const glassDarkLensBottom = Color(0x0DFFFFFF); // 白 · 5%
  static const glassDarkLensSheen = Color(0x1AFFFFFF); // 白 · 10%

  /// 底栏未选目的地的文字与图标：玻璃变薄以后，背景透上来的明度范围变大，
  /// 次级灰（textMuted）在透出的蓝色图表上不足 4.5:1，故单设一档更实的
  /// 中性色（浅色压深、深色提亮），只服务根底栏。
  static const navigationLabelLight = Color(0xFF3A444E);
  static const navigationLabelDark = Color(0xFFC9D3DD);

  /// 底栏选中镜片描边：ADR 0023 S18.3 冻结，值与 Prism 前的 line/lineStrong
  /// 逐值相同。Prism 把 [lineLight]/[lineDark] 换成冷蓝档后，底栏若继续读
  /// 共享描边就会被间接改色，故单列一档只服务底栏。
  static const navigationBorderLight = Color(0x1A0E1319); // 10%
  static const navigationBorderDark = Color(0x24F2F4F7); // 14%

  /// 浅色玻璃压在亮内容上：白色边线在浅底上等于没有边界，所以下半圈改用
  /// 石墨（折射收暗），只有顶边还是受光的高光。
  static const glassRimLightTop = Color(0xF2FFFFFF); // 95%
  static const glassRimLightSide = Color(0x240E1319); // 14,19,25 · 14%
  static const glassRimLightBottom = Color(0x330E1319); // 20%

  /// 浅色玻璃的内缘必须更暗：玻璃压在亮内容上时，折射让边缘收暗。
  static const glassInnerLight = Color(0x2B0E1319); // 14,19,25 · 17%

  static const glassRimDarkTop = Color(0x59FFFFFF); // 35%
  static const glassRimDarkSide = Color(0x29FFFFFF); // 16%
  static const glassRimDarkBottom = Color(0x1AFFFFFF); // 10%
  static const glassInnerDark = Color(0x1FFFFFFF); // 12%

  static const glassLensRimLightTop = Color(0xF0FFFFFF); // 94%
  static const glassLensRimLightSide = Color(0x59FFFFFF); // 35%
  static const glassLensRimLightBottom = Color(0x29FFFFFF); // 16%
  static const glassLensInnerLight = Color(0x1C0E1319); // 14,19,25 · 11%

  static const glassLensRimDarkTop = Color(0x4DFFFFFF); // 30%
  static const glassLensRimDarkSide = Color(0x24FFFFFF); // 14%
  static const glassLensRimDarkBottom = Color(0x14FFFFFF); // 8%
  static const glassLensInnerDark = Color(0x17FFFFFF); // 9%
}

/// Data foregrounds, chart mark fills, and paired card surfaces (VH24–VH25).
class MileafHueRamp {
  const MileafHueRamp._({
    required this.marker,
    required this.heroAccentLight,
    required this.heroAccentDark,
    required this.graphicLight,
    required this.textLight,
    required this.graphicDark,
    required this.textDark,
    required this.cardLight,
    required this.focusLight,
    required this.cardDark,
    required this.focusDark,
    required this.trackLight,
    required this.trackDark,
  });

  final Color marker;
  final Color heroAccentLight;
  final Color heroAccentDark;
  final Color graphicLight;
  final Color textLight;
  final Color graphicDark;
  final Color textDark;
  final Color cardLight;
  final Color focusLight;
  final Color cardDark;
  final Color focusDark;
  final Color trackLight;
  final Color trackDark;

  /// Secondary AC/DC series on the energy chart and its matching legend.
  static const mintSeriesLight = Color(0xFF045E42);

  static const mintSeriesDark = Color(0xFF00A870);

  /// Journey：行程、里程与驾驶。
  static const sky = MileafHueRamp._(
    marker: Color(0xFF7DD3FC),
    graphicLight: Color(0xFF0C7CE8),
    textLight: Color(0xFF0558B8),
    graphicDark: Color(0xFF38C0FF),
    textDark: Color(0xFF70D4FF),
    cardLight: Color(0xFFE6F2FF),
    focusLight: Color(0xFF0A61DC),
    cardDark: Color(0xFF112542),
    focusDark: Color(0xFF123B8A),
    heroAccentLight: Color(0xFFA6DCFF),
    heroAccentDark: Color(0xFF7AD6FF),
    trackLight: Color(0xFFBFDCF2),
    trackDark: Color(0xFF1E3B55),
  );

  /// Energy：电量、电池与充电。
  static const mint = MileafHueRamp._(
    marker: Color(0xFF6EE7B7),
    graphicLight: Color(0xFF009665),
    textLight: Color(0xFF046E4D),
    graphicDark: Color(0xFF2BE3A0),
    textDark: Color(0xFF5FF0BA),
    cardLight: Color(0xFFE3F9F0),
    focusLight: Color(0xFF067557),
    cardDark: Color(0xFF0E2C25),
    focusDark: Color(0xFF0A4D3C),
    heroAccentLight: Color(0xFF80FAD0),
    heroAccentDark: Color(0xFF52F2B8),
    trackLight: Color(0xFFB9E6D5),
    trackDark: Color(0xFF245545),
  );

  /// Efficiency：电耗与能效。
  static const teal = MileafHueRamp._(
    marker: Color(0xFF76E1DD),
    graphicLight: Color(0xFF008C9C),
    textLight: Color(0xFF046B78),
    graphicDark: Color(0xFF34DCEB),
    textDark: Color(0xFF6EEBF5),
    cardLight: Color(0xFFE0F6F9),
    focusLight: Color(0xFF056F7D),
    cardDark: Color(0xFF0E2B33),
    focusDark: Color(0xFF0B4954),
    heroAccentLight: Color(0xFF8DF0FA),
    heroAccentDark: Color(0xFF6EF0FA),
    trackLight: Color(0xFFB3DEDB),
    trackDark: Color(0xFF1B4A4C),
  );

  /// Cost：账目、金额与费用。
  static const coral = MileafHueRamp._(
    marker: Color(0xFFFDBA74),
    graphicLight: Color(0xFFDF4824),
    textLight: Color(0xFFB83616),
    graphicDark: Color(0xFFFF7657),
    textDark: Color(0xFFFF9A82),
    cardLight: Color(0xFFFFECE6),
    focusLight: Color(0xFFC2391A),
    cardDark: Color(0xFF311819),
    focusDark: Color(0xFF7A241E),
    heroAccentLight: Color(0xFFFFD0C2),
    heroAccentDark: Color(0xFFFFA894),
    trackLight: Color(0xFFF6D5BE),
    trackDark: Color(0xFF4A3324),
  );

  /// Rhythm：时间、规律与节奏。
  static const plum = MileafHueRamp._(
    marker: Color(0xFFC3A6FF),
    graphicLight: Color(0xFF6E44F5),
    textLight: Color(0xFF532EC9),
    graphicDark: Color(0xFFA685FF),
    textDark: Color(0xFFC4ADFF),
    cardLight: Color(0xFFEFEAFF),
    focusLight: Color(0xFF5B37D6),
    cardDark: Color(0xFF211A3D),
    focusDark: Color(0xFF3B2485),
    heroAccentLight: Color(0xFFD2C2FF),
    heroAccentDark: Color(0xFFCCB8FF),
    trackLight: Color(0xFFD8CBFA),
    trackDark: Color(0xFF3F3560),
  );

  /// Neutral：长期观察与背景（中性灰蓝）。
  static const mutedPlum = MileafHueRamp._(
    marker: Color(0xFF94A3B8),
    graphicLight: Color(0xFF546078),
    textLight: Color(0xFF414B61),
    graphicDark: Color(0xFF94A1BA),
    textDark: Color(0xFFB9C3D8),
    cardLight: Color(0xFFECEFF5),
    focusLight: Color(0xFF3E485C),
    cardDark: Color(0xFF1C202C),
    focusDark: Color(0xFF262D3D),
    heroAccentLight: Color(0xFFCBD3E6),
    heroAccentDark: Color(0xFFCBD5E8),
    trackLight: Color(0xFFD8E0EA),
    trackDark: Color(0xFF2B3646),
  );

  /// Climate：温度与环境。
  static const sand = MileafHueRamp._(
    marker: Color(0xFFFCD34D),
    graphicLight: Color(0xFFC76B00),
    textLight: Color(0xFF944D00),
    graphicDark: Color(0xFFFFC445),
    textDark: Color(0xFFFFD87A),
    cardLight: Color(0xFFFEF4DC),
    focusLight: Color(0xFF9C5100),
    cardDark: Color(0xFF2D2211),
    focusDark: Color(0xFF613B0C),
    heroAccentLight: Color(0xFFFFE199),
    heroAccentDark: Color(0xFFFFE08F),
    trackLight: Color(0xFFEBDBB4),
    trackDark: Color(0xFF43371F),
  );
}

/// 4px base spacing. Named steps are the only values pages may use.
abstract final class MileafSpace {
  const MileafSpace._();

  static const inline2 = 2.0;
  static const row14 = 14.0;

  /// Prism（ADR 0023 spec S04.1）：区块之间 16–24，取 24。
  static const section = 24.0;

  /// Prism spec S04.1 间距刻度：页面只使用这些有名档位（2 只用于基线微调并注释原因）。
  static const canonical = <double>[2, 4, 8, 12, 16, 20, 24, 32, 40, 48];

  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s32 = 32.0;
  static const s40 = 40.0;
  static const s48 = 48.0;

  /// Fixed structural measurements from the spec.
  static const heroTop = 16.0;
  static const heroBottom = 16.0;

  /// Generic list row floor (R05); rows that render as inputs use
  /// [inputMinHeight] instead. P16's vehicle-row floor of 56 stays satisfied.
  static const rowMin = 72.0;

  /// Text input floor (R05: 最小52，字16).
  static const inputMinHeight = 52.0;
  static const touch = 44.0;
  static const touchAndroid = 48.0;
  static const navHeight = 64.0;
  static const primaryButtonHeight = 48.0;
  static const rhythmHeight = 88.0;

  /// Prism 原型根页柱图的绘图区高（含 X 轴与读数行共约 124）；宽屏另升档。
  static const rootChartHeight = 92.0;
  static const chartHeight = 160.0;
  static const detailChartHeight = 200.0;
  static const chartHeightWide = 160.0;

  /// hero card geometry (Spec §5.1): card outer margin and fixed inner pad.
  static const cardInset = 12.0;
  static const cardPad = 16.0;

  /// Prism 控件与图形尺寸（ADR 0023 spec S04.1 / S08）。
  static const segmentHeight = 40.0;
  static const segmentInset = 3.0;
  static const topCapsuleHeight = 36.0;
  static const refreshSize = 40.0;
  static const iconBase = 32.0;
  static const ringDiameter = 92.0;
  static const ringStroke = 7.5;
  static const socBarHeight = 8.0;
}

/// R24 形状语言：内容容器用圆角矩形（半径用既有 [MileafRadius.lg]，
/// 不新增 token），控件用胶囊，图标按钮用圆形。
abstract final class MileafShape {
  const MileafShape._();

  /// 胶囊：分段轨道与选中底、主次按钮、下拉、标签。
  static const capsule = StadiumBorder();

  /// 圆形：图标按钮、图表步进、地图控件。
  static const circle = CircleBorder();
}

/// R24：分隔线一律一物理像素（BorderSide(width: 0)）。
abstract final class MileafStroke {
  const MileafStroke._();

  /// 发丝线宽：BorderSide 的 width 取 0（一物理像素）。
  static const hairline = 0.0;

  /// 绘制用发丝厚度：Container / SizedBox 单边分隔线取 0.5pt（2x 屏为 1 物理
  /// 像素）。BorderSide 仍用 [hairline]（width 0 随 dpr 自适应）。
  static const painted = 0.5;
}

abstract final class MileafRadius {
  const MileafRadius._();

  static const none = Radius.zero;
  static const noneAll = BorderRadius.zero;
  static const xs = 4.0;
  static const sm = 10.0;
  static const md = 12.0;
  static const lg = 20.0;
  static const surface = 22.0;
  static const sheet = 28.0;
  static const full = 999.0;

  /// Prism：主卡 22、普通卡 20、嵌套 12–16、标签 8、图标底座 11。
  static const card = 22.0;
  static const iconBase = 11.0;
  static const tag = 8.0;

  static const xsAll = BorderRadius.all(Radius.circular(xs));
  static const smAll = BorderRadius.all(Radius.circular(sm));
  static const mdAll = BorderRadius.all(Radius.circular(md));
  static const lgAll = BorderRadius.all(Radius.circular(lg));
  static const surfaceAll = BorderRadius.all(Radius.circular(surface));
  static const cardAll = BorderRadius.all(Radius.circular(card));
  static const iconBaseAll = BorderRadius.all(Radius.circular(iconBase));
  static const tagAll = BorderRadius.all(Radius.circular(tag));
  static const lgTop = BorderRadius.vertical(top: Radius.circular(lg));
  static const sheetTop = BorderRadius.vertical(top: Radius.circular(sheet));
  static const fullAll = BorderRadius.all(Radius.circular(full));
}

abstract final class MileafDurations {
  const MileafDurations._();

  /// §4 M01：按压覆盖层即时出现、松手 120ms easeOut 消退（PD11 修订
  /// ADR0011 R07 / ADR0012 R16 的 100ms）。
  static const press = Duration(milliseconds: 120);

  /// R16 M02：互斥选中移动 180ms。
  static const selection = Duration(milliseconds: 180);

  /// R16 M03：内容经过顶栏时，仅叠色在 120ms 内收敛。
  static const chrome = Duration(milliseconds: 120);

  /// R16 M06：折叠 chevron 160ms。保留 tab 别名供既有调用迁移。
  static const chevron = Duration(milliseconds: 160);
  static const tab = chevron;

  /// §4 M06：折叠内容高度 200ms easeOutCubic。
  static const foldHeight = Duration(milliseconds: 200);

  /// §4 M06：折叠内容透明度 120ms。
  static const foldOpacity = Duration(milliseconds: 120);

  /// 180ms 整页入场时长。`MileafPageEnter` 已改为即时直出（U03，ADR0011），
  /// 仅剩 `map/map_privacy_page.dart`（U10 范围）的自绘折叠 chevron 消费；
  /// U10 在 P12 迁移该 chevron 后删除本 token 与 `MileafCurves.enter`。
  static const enter = Duration(milliseconds: 180);

  /// R16 M05：弹层进入 280ms、退出 220ms。
  static const sheetIn = Duration(milliseconds: 280);
  static const sheetOut = Duration(milliseconds: 220);
  static const sheet = sheetIn;

  /// R16 M08：局部快照更新 120ms，数值在首帧即时正确。
  static const value = Duration(milliseconds: 120);

  /// §4 M09：切换指标或期间时读数头与图 120ms 淡入。
  static const metricFade = Duration(milliseconds: 120);

  /// §4 M10：大内容查看器出现 150ms、消失 120ms。
  static const viewerIn = Duration(milliseconds: 150);
  static const viewerOut = Duration(milliseconds: 120);

  /// §4 M11：行内状态条高度 200ms、透明度 160ms。
  static const statusHeight = Duration(milliseconds: 200);
  static const statusOpacity = Duration(milliseconds: 160);

  /// 主题（浅深）切换动画，200ms。非 M01–M12 动效，收口 main.dart 裸值时入表。
  static const themeSwitch = Duration(milliseconds: 200);
}

/// Only two shadow levels exist: sheet/overlay and toast.
abstract final class MileafElevation {
  const MileafElevation._();

  static const cardLight = [
    BoxShadow(
      color: MileafPalette.cardShadowLight,
      offset: Offset(0, 2),
      blurRadius: 10,
    ),
  ];
  static const cardDark = [
    BoxShadow(
      color: MileafPalette.cardShadowDark,
      offset: Offset(0, 4),
      blurRadius: 14,
    ),
  ];
  static const focusLight = [
    BoxShadow(
      color: Color(0x240D1224),
      offset: Offset(0, 8),
      blurRadius: 20,
      spreadRadius: -6,
    ),
  ];
  static const focusDark = [
    BoxShadow(
      color: Color(0x55000000),
      offset: Offset(0, 8),
      blurRadius: 22,
      spreadRadius: -6,
    ),
  ];
  static const lens = [
    BoxShadow(color: Color(0x0C0D1224), offset: Offset(0, 2), blurRadius: 8),
  ];
  static const segment = [
    BoxShadow(color: Color(0x180D1224), offset: Offset(0, 1), blurRadius: 4),
  ];

  static const controlGlassLight = [
    BoxShadow(color: Color(0x170E1319), offset: Offset(0, 3), blurRadius: 12),
  ];
  static const controlGlassDark = [
    BoxShadow(color: Color(0x44000000), offset: Offset(0, 3), blurRadius: 12),
  ];

  static const sheetDark = [
    BoxShadow(color: Color(0x59000000), offset: Offset(0, 12), blurRadius: 40),
  ];
  static const sheetLight = [
    BoxShadow(
      color: Color(0x1A0E1319), // 14,19,25 · 10%
      offset: Offset(0, 12),
      blurRadius: 40,
    ),
  ];
  static const toast = [
    BoxShadow(color: Color(0x40000000), offset: Offset(0, 6), blurRadius: 20),
  ];
  static const navigationDark = [
    BoxShadow(color: Color(0x47000000), offset: Offset(0, 4), blurRadius: 16),
  ];
  static const navigationLight = [
    BoxShadow(color: Color(0x1A0E1319), offset: Offset(0, 4), blurRadius: 16),
  ];

  /// 浮动玻璃离页面的距离：一层柔和大范围晕影 + 一道贴合边缘的窄影。
  static const glassNavigationLight = [
    BoxShadow(
      color: Color(0x1A0E1319),
      offset: Offset(0, 10),
      blurRadius: 28,
      spreadRadius: -6,
    ),
    BoxShadow(
      color: Color(0x0F0E1319),
      offset: Offset(0, 2),
      blurRadius: 6,
      spreadRadius: -2,
    ),
  ];
  static const glassNavigationDark = [
    BoxShadow(
      color: Color(0x59000000),
      offset: Offset(0, 10),
      blurRadius: 28,
      spreadRadius: -6,
    ),
    BoxShadow(
      color: Color(0x33000000),
      offset: Offset(0, 2),
      blurRadius: 6,
      spreadRadius: -2,
    ),
  ];
  static const glassLensLight = [
    BoxShadow(color: Color(0x140E1319), offset: Offset(0, 2), blurRadius: 10),
    BoxShadow(color: Color(0x0A0E1319), offset: Offset(0, 1), blurRadius: 3),
  ];
  static const glassLensDark = [
    BoxShadow(color: Color(0x33000000), offset: Offset(0, 2), blurRadius: 10),
    BoxShadow(color: Color(0x1F000000), offset: Offset(0, 1), blurRadius: 3),
  ];
}

abstract final class MileafMaterialMetrics {
  const MileafMaterialMetrics._();

  static const navigationBlur = 18.0;

  /// 液态玻璃：模糊把背后的字融掉、把色块留成光斑；过饱和放大色相，让玻璃
  /// 读起来是「有颜色的透明」而不是灰纱。
  ///
  /// 36σ 时 64 高的胶囊里只剩一片平涂（「毛玻璃不像」的直接原因）；22σ 仍读
  /// 不出字，但块面的走向还在，透出来的是「隐约的内容」而不是一层灰纱。过饱和
  /// 取 1.5：品牌蓝仍是栏上唯一的信号色（1.8 会把整条栏染蓝，见实施记录 §7.3 第 6 条）。
  static const lensBlur = 18.0;
  static const glassBlur = 22.0;
  static const glassSaturation = 1.5;
  static const controlGlassOpacity = .90;
  static const controlGlassBottomOpacity = .93;
  static const floatingSheetScrimLight = .18;
  static const floatingSheetScrimDark = .30;
  static const cardGlassSheenLight = .32;
  static const cardGlassSheenDark = .025;
  static const cardGlassSheenReach = .42;
  static const cardGlassSheenCore = .08;

  /// 受光边缘以物理像素为单位的倍数，缩放后仍是一条线。
  static const glassRimStroke = 1.2;
  static const glassInnerStroke = 0.9;
  static const glassLensRimStroke = 1.0;

  /// 顶部受光带覆盖范围与下沿弯月起点的相对高度。
  static const glassSheenReach = .55;
  static const glassMeniscusStart = .58;

  /// 受光带里最亮的一条「镜面线」的厚度（相对高度）：顶边是一条硬光，往下
  /// 才散开成柔光。
  static const glassSheenCore = .16;

  /// 镜面线末端保留的 alpha 比例：硬光之后是这一档的半光，再往 [glassSheenReach]
  /// 散尽。painter 与「透光率上限」的模型共用，避免两处各写一个数。
  static const glassSheenCoreAlpha = .45;

  /// 选中镜片自己的受光带：镜片更矮、光落得更短，镜面线也更薄。
  static const glassLensSheenReach = .5;
  static const glassLensSheenCore = .12;

  /// 两侧端头增厚的横向范围（相对宽度）：胶囊两端沿视线方向更厚，折射把
  /// 背后内容压暗/提亮一档，边界由此读出「弯曲」。
  static const glassLipReach = .085;

  /// 内缘细线从多高开始出现（只压在下半圈）。
  static const glassInnerReach = .42;

  /// 挖孔投影的外扩余量，要盖住最大偏移（10）与最大模糊（28）。
  static const glassShadowMargin = 96.0;

  /// BoxShadow.blurRadius 与 MaskFilter sigma 的换算。
  static const glassShadowSigmaScale = .5;

  /// 镜片移动时的起步横向拉伸（L05）。
  static const glassLensStretch = 1.06;
}

/// Font sizes, line heights, weights and tracking from Spec §3.2.
abstract final class MileafType {
  const MileafType._();

  /// Prism §5.5：大型核心指标 36。
  static const displaySize = 36.0;
  static const displayHeight = 42.0;
  static const displayTracking = -0.025;

  /// Prism §5.5：概览核心续航 44（全应用最大读数）。
  static const rangeSize = 44.0;
  static const rangeHeight = 50.0;
  static const rangeTracking = -0.03;

  static const metricLgSize = 32.0;
  static const metricLgHeight = 38.0;
  static const metricLgTracking = -0.02;

  /// Prism §5.5：专题主要数据 21。
  static const metricMdSize = 21.0;
  static const metricMdHeight = 27.0;
  static const metricMdTracking = -0.01;

  /// R22 角色表（PD04，ADR0014）：根页标题展开态。迁移来源：pageTitle 28/34。
  /// Prism §5.5：根页面标题 32。
  static const largeTitleSize = 32.0;
  static const largeTitleHeight = 38.0;
  static const largeTitleTracking = -0.01;

  /// R22：卡片外区块标题、详情身份标题、整页空状态标题。
  /// 迁移来源：title 20/28 的区块、身份、空状态用法。
  static const title2Size = 22.0;
  static const title2Height = 28.0;
  static const title2Tracking = 0.0;

  /// R22：卡片标题、记录行标题、收起后的顶栏标题、二级导航标题、弹层标题、
  /// 主按钮文字。迁移来源：navigationTitle 18/26 与 title 的卡片/弹层用法。
  static const headlineSize = 17.0;
  static const headlineHeight = 24.0;
  static const headlineTracking = 0.0;

  /// R22：三列网格与详情关键值行、记录尾值、详情与专题读数头。
  /// 迁移来源：metricMd 在三列与记录处的用法。
  /// Prism §5.5：三列指标 19。
  static const metricSmSize = 19.0;
  static const metricSmHeight = 25.0;
  static const metricSmTracking = -0.01;

  /// R22：字段名、元信息、图例、单位、读数上下文；分组标题用 500 变体。
  /// 迁移来源：label 14/20/500。
  static const subheadlineSize = 15.0;
  static const subheadlineHeight = 21.0;
  static const subheadlineTracking = 0.0;

  /// R22：分段、次按钮、小胶囊、下拉；选中态 600。迁移来源：label 的控件用法。
  /// Prism §5.5：操作按钮与分段文字 14。
  static const controlSize = 14.0;
  static const controlHeight = 20.0;
  static const controlTracking = 0.0;

  /// R22：限定语、脚注、更新时间、分组脚注、页尾。迁移来源：micro 12/18。
  static const footnoteSize = 13.0;
  static const footnoteHeight = 18.0;
  static const footnoteTracking = 0.0;

  /// R22：图轴刻度、紧凑标注。迁移来源：micro 用于图轴处。
  static const captionSize = 12.0;
  static const captionHeight = 16.0;
  static const captionTracking = 0.0;

  static const navLabelSize = 12.0;
  static const navLabelHeight = 16.0;

  static const bodySize = 17.0;
  static const bodyHeight = 25.0;

  /// Technical table values and form error text.
  static const detailSize = 12.0;
  static const detailHeight = 18.0;

  static const weightRegular = FontWeight.w400;
  static const weightMedium = FontWeight.w500;
  static const weightSemiBold = FontWeight.w600;

  static const family = 'Inter';

  /// CJK falls back to the platform UI font; no second display family.
  static const fallback = <String>[
    'PingFang SC',
    'Noto Sans CJK SC',
    'Heiti SC',
    'sans-serif',
  ];
}

/// Icon geometry (24 grid, 1.5 stroke) and brand mark measurements.
abstract final class MileafIconMetrics {
  const MileafIconMetrics._();

  static const grid = 24.0;
  static const stroke = 1.5;
  static const controlStroke = 1.75;
  static const badge = 19.0;

  /// back 字形可见笔画的前缘（24 网格格数）：尖点 9.4 − 描边半径 1.5/2。
  ///
  /// 返回箭头的可见笔画比其他图标窄（x 9.4–15.6），图标箱前缘对齐内容时
  /// 箭头看起来仍缩进一截。调用方把图标箱前缘放在内容左缘后，再平移
  /// `backGlyphLead / grid * size` 即让可见笔画前缘与内容左缘重合（R26）。
  static const double backGlyphLead = 8.65;
  static const inline = 16.0;
  static const nav = 20.0;
  static const header = 24.0;
  static const cardIcon = 20.0;
  static const stateIcon = 22.0;
  static const brandDefault = 19.0;
  static const brandMin = 18.0;
  static const brandDotDiameter = 2.7;
}

/// Chart geometry from Spec §8; no chart package is introduced.
abstract final class MileafChartMetrics {
  const MileafChartMetrics._();

  /// 主线 2.0 → 2.6（ADR 0017 / CL53）：填充加深之后，同宽度的线会被自己的面
  /// 吞掉；线宽与面的对比一起提，图表才读得出「这是两条不同的信息」。
  static const lineStroke = 2.6;

  /// R06：参照线 1.5 虚线 4/4，比主线细一档。
  static const referenceStroke = 1.5;
  static const microStroke = 1.2;

  /// 旧口径：同色 16% 淡填充。仍被页面自绘图表（续航波动带等）使用，
  /// 也仍是「没有色相」时的回落值。
  static const areaMaxOpacity = .16;
  static const areaMinOpacity = .0;

  /// 新口径（ADR 0017 / CL53）：亮面 40%→6% 渐变。40% 是反解出来的上限——
  /// 再深，压在上面的 strong 线就掉到 4.5:1 以下（图表读数与线同屏按更严的
  /// 那一档算）。只给接了色相的共享图表用，页面自绘图表不跟着变。
  static const fillMaxOpacity = .40;
  static const fillMinOpacity = .06;
  static const currentPoint = 4.0;
  static const currentHalo = 8.0;
  static const pointRadius = 2.5;

  /// 当前点 = 亮面圆心 + strong 描边（CL54）：亮面自身对白底只有 2.1–2.5:1，
  /// 不能单独作为承界图形；外圈 strong 把边界补齐，圆心才允许用最亮的那个色。
  static const currentRing = 1.5;
  static const stemStroke = 4.0;
  static const stemEndpoint = 3.5;

  /// A real zero under a bar: a dot on the baseline, never a sliver of volume.
  static const zeroDot = 1.5;

  /// 柱宽 16 → 10（Prism §5.13）：原型是细柱 + 明确的柱间距，读数靠选中
  /// 状态与坐标轴承担，不靠柱面积。细柱也避免少柱区间（近 7 天）显得笨重。
  static const barMaxWidth = 10.0;
  static const barSlotCoverage = .6;

  /// Prism §5.13：柱状图自然圆角。
  static const barRadius = 4.0;
  static const axisLabelSize = 12.0;
  static const referenceDash = <double>[4, 4];
  static const yTicks = 3;
}

/// 88px battery arc (72 at 200%); 2.5 stroke, 10% track, 22 centre text.
abstract final class MileafBatteryMetrics {
  const MileafBatteryMetrics._();

  /// Prism S07.3：环直径 92（与 [MileafSpace.ringDiameter] 同一来源）。
  static const size = MileafSpace.ringDiameter;
  static const largeTextSize = size;
  static const stroke = 2.5;
  static const heroRadius = 40.5;
  static const heroTrackLight = .16;
  static const heroTrackDark = .20;
  static const instrumentStroke = 4.0;
  static const valueSize = 25.0;
  static const valueHeight = 30.0;
}

/// Share ring geometry from Spec `charging-method-share-ring` §5.2 / §10.1.
///
/// A 12px donut split by AC / DC known energy. Dimensions step with the width
/// and the text scale; the centre may disappear before any number may shrink.
abstract final class MileafShareRingMetrics {
  const MileafShareRingMetrics._();

  static const diameterNarrow = 96.0;
  static const diameter = 104.0;
  static const diameterWide = 116.0;
  static const diameterLargeText = 120.0;
  static const stroke = 12.0;

  /// Gap between segments, in arc pixels (converted with the radius).
  static const gap = 3.0;
  static const centerPad = 8.0;
  static const legendRow = 44.0;
  static const dot = 8.0;
}

/// Brand lockup measurements from Spec §6.2.
abstract final class MileafBrand {
  const MileafBrand._();

  static const wordSize = 15.0;
  static const wordTracking = 0.3;
  static const latinSize = 7.0;
  static const latinTracking = 0.24;
  static const gap = 9.0;
  static const latinGap = 10.0;
}

/// Widths from Spec §10.1.
abstract final class MileafBreakpoints {
  const MileafBreakpoints._();

  static const compact = 320.0;
  static const base = 360.0;
  static const wide = 390.0;
  static const maxContent = 560.0;
  static const sheetMax = 520.0;

  /// `MediaQuery.textScalerOf(context).scale(14) >= 21` (about 150%).
  static const largeTextThreshold = 21.0;
  static const largeTextReference = 14.0;
}
