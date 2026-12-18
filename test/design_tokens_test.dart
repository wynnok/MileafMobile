import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/design/brand_mark.dart';
import 'package:mileaf/src/design/icons.dart';
import 'package:mileaf/src/design/layout.dart';
import 'package:mileaf/src/design/semantic.dart';
import 'package:mileaf/src/design/theme.dart';
import 'package:mileaf/src/design/tokens.dart';
import 'package:mileaf/src/design/typography.dart';

import 'support/color_math.dart';

/// CIELAB lightness (0–100): the only scale the §3.3 lightness steps use.
double lightness(Color color) {
  final y = luminance(color);
  final f = y > 216 / 24389
      ? math.pow(y, 1 / 3).toDouble()
      : (24389 / 27 * y + 16) / 116;
  return 116 * f - 16;
}

/// `minimum` is 4.5 for text and 3.0 for graphics (Spec §1 R3).
void _expectContrast(
  String name,
  Color foreground,
  Color background,
  double expected, {
  double minimum = 4.5,
}) {
  final value = contrastRatio(foreground, background);
  expect(
    value,
    closeTo(expected, .06),
    reason: '$name 对比度应与 Spec §3 一致（实测 $value）',
  );
  expect(value, greaterThanOrEqualTo(minimum), reason: '$name 未达 WCAG 阈值');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('V02 双主题中性面、交互、状态和玻璃逐值匹配', () {
    for (final brightness in Brightness.values) {
      final theme = mileafTheme(brightness);
      final c = theme.extension<MileafColors>()!;
      expect(
        [
          c.canvas,
          c.surface,
          c.text,
          c.textMuted,
          c.textFaint,
          c.accent,
          c.textOnAccent,
          c.accentSoft,
          c.segmentTrack,
          c.segmentSelected,
          c.line,
          c.lineStrong,
          c.lens,
          c.controlBorder,
          MileafStatusTone.warning.resolveColor(c),
          c.error,
        ],
        (c.isDark
                ? [
                    0xFF0B0C10,
                    0xFF15171F,
                    0xFFF5F7FA,
                    0xFFB4BCCB,
                    0xFF939CAE,
                    0xFF789BFF,
                    0xFF0B0C10,
                    0xFF1D2645,
                    0xFF202431,
                    0xFF2D3347,
                    0x1AE2E8F8,
                    0x2CE2E8F8,
                    0xEB1C202C,
                    0xFF737D92,
                    0xFFFFC94D,
                    0xFFFF7382,
                  ]
                : [
                    0xFFF5F5F7,
                    0xFFFFFFFF,
                    0xFF111318,
                    0xFF4B5262,
                    0xFF5F6778,
                    0xFF2B54F5,
                    0xFFFFFFFF,
                    0xFFEBF0FF,
                    0xFFE9ECF2,
                    0xFFFFFFFF,
                    0x14111318,
                    0x24111318,
                    0xE6FFFFFF,
                    0xFF798294,
                    0xFFB35900,
                    0xFFD42A3B,
                  ])
            .map(Color.new),
      );
      expect(c.accentStrong, c.accent);
      expect(c.cardSurface(), c.surface);
      expect(theme.colorScheme.primary, c.accentStrong);
      expect(theme.colorScheme.onPrimary, c.textOnAccent);
      expect(theme.checkboxTheme.side!.color, c.controlBorder);
    }
  });

  test('冻结底栏实色、玻璃、按压和 Material 导航主题', () {
    for (final brightness in Brightness.values) {
      final theme = mileafTheme(brightness);
      final c = theme.extension<MileafColors>()!;
      final nav = theme.navigationBarTheme;
      expect(
        [
          c.nav,
          c.navigationSolid,
          c.navigationSelection,
          c.navigationBorder,
          c.navigationActive,
          c.navigationLabel,
          c.navigationPress,
          c.pressOverlay,
          c.glassFillTop,
          c.glassFillBottom,
          c.glassSheen,
          c.glassMeniscus,
          c.glassLip,
          c.glassLensTop,
          c.glassLensBottom,
          c.glassLensSheen,
          c.navigationHighlight,
          c.glassEdge.top,
          c.glassEdge.side,
          c.glassEdge.bottom,
          c.glassEdge.inner,
          c.glassLensEdge.top,
          c.glassLensEdge.side,
          c.glassLensEdge.bottom,
          c.glassLensEdge.inner,
          nav.indicatorColor,
          nav.labelTextStyle!.resolve({})!.color,
          nav.iconTheme!.resolve({})!.color,
        ],
        (c.isDark
                ? [
                    0xE60A0B0D,
                    0xFF191E25,
                    0xFF343C46,
                    0x24F2F4F7,
                    0xFF64A8FF,
                    0xFFC9D3DD,
                    0x2964A8FF,
                    0x0AF2F4F7,
                    0x4A0A0B0D,
                    0x730A0B0D,
                    0x1FFFFFFF,
                    0x4D000000,
                    0x1AFFFFFF,
                    0x14FFFFFF,
                    0x0DFFFFFF,
                    0x1AFFFFFF,
                    0x1AFFFFFF,
                    0x59FFFFFF,
                    0x29FFFFFF,
                    0x1AFFFFFF,
                    0x1FFFFFFF,
                    0x4DFFFFFF,
                    0x24FFFFFF,
                    0x14FFFFFF,
                    0x17FFFFFF,
                    0xFF1A3150,
                    0xFFB4C0D0,
                    0xFFA4B2C6,
                  ]
                : [
                    0xE0FFFFFF,
                    0xFFFFFFFF,
                    0xFFE6E9ED,
                    0x1A0E1319,
                    0xFF0B62C4,
                    0xFF3A444E,
                    0xFFDCEBFD,
                    0x0F0E1319,
                    0x1FFFFFFF,
                    0x33FFFFFF,
                    0x40FFFFFF,
                    0x14FFFFFF,
                    0x100E1319,
                    0x8CFFFFFF,
                    0x66FFFFFF,
                    0x66FFFFFF,
                    0x59FFFFFF,
                    0xF2FFFFFF,
                    0x240E1319,
                    0x330E1319,
                    0x2B0E1319,
                    0xF0FFFFFF,
                    0x59FFFFFF,
                    0x29FFFFFF,
                    0x1C0E1319,
                    0xFFEAF2FF,
                    0xFF475569,
                    0xFF59697D,
                  ])
            .map(Color.new),
      );
      expect(nav.backgroundColor, c.nav);
    }
  });
  group('Spec §3 对比度', () {
    test('深色语义色', () {
      const c = MileafColors.dark();
      _expectContrast('text/canvas', c.text, c.canvas, 18.21);
      _expectContrast('muted/canvas', c.textMuted, c.canvas, 10.24);
      _expectContrast('faint/canvas', c.textFaint, c.canvas, 7.08);
      _expectContrast('accent/canvas', c.accent, c.canvas, 7.38, minimum: 3);
      _expectContrast('accentStrong/canvas', c.accentStrong, c.canvas, 7.38);
      _expectContrast('reference/canvas', c.reference, c.canvas, 6.68);
      _expectContrast('warning/canvas', c.warning, c.canvas, 12.77);
      _expectContrast('error/canvas', c.error, c.canvas, 7.47);
      _expectContrast('textOnAccent/accent', c.textOnAccent, c.accent, 7.38);
    });

    test('浅色语义色', () {
      const c = MileafColors.light();
      _expectContrast('text/canvas', c.text, c.canvas, 17.07);
      _expectContrast('muted/canvas', c.textMuted, c.canvas, 7.19);
      _expectContrast('faint/canvas', c.textFaint, c.canvas, 5.22);
      _expectContrast('accent/canvas', c.accent, c.canvas, 5.23, minimum: 3);
      _expectContrast('accentStrong/canvas', c.accentStrong, c.canvas, 5.23);
      _expectContrast('reference/canvas', c.reference, c.canvas, 5.07);
      _expectContrast('warning/canvas', c.warning, c.canvas, 5.35);
      _expectContrast('error/canvas', c.error, c.canvas, 4.60);
      _expectContrast(
        'textOnAccent/accentStrong',
        c.textOnAccent,
        c.accentStrong,
        5.69,
      );
    });

    test('两种模式的 hero 使用同调内容表面', () {
      const c = MileafColors.light();
      expect(c.hero, isNot(c.canvas));
      expect(c.hero, c.surface);
      expect(c.heroText, c.text);
      expect(c.heroMuted, c.textMuted);
      expect(contrastRatio(c.heroText, c.hero), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(c.heroMuted, c.hero), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(c.heroFaint, c.hero), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(c.accentHero, c.hero), greaterThanOrEqualTo(3));
      const dark = MileafColors.dark();
      expect(dark.hero, dark.surface);
      expect(dark.heroText, dark.text);
      expect(dark.heroMuted, dark.textMuted);
      expect(
        contrastRatio(dark.heroText, dark.hero),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(dark.heroMuted, dark.hero),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(dark.heroFaint, dark.hero),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('明度阶：画布与内容表面在两种外观都可辨', () {
      const dark = MileafColors.dark();
      const light = MileafColors.light();
      expect(
        lightness(light.surface) - lightness(light.canvas),
        greaterThanOrEqualTo(3),
        reason: '浅色 canvas→surface 必须读得出「面」',
      );
      expect(light.hero, light.surface);
      expect(
        lightness(dark.surface) - lightness(dark.canvas),
        greaterThanOrEqualTo(3),
      );
      expect(dark.hero, dark.surface);
    });

    test('图表系列、参照与当前点在两种底色上都可读（Spec §8 / AV06）', () {
      for (final colors in const [MileafColors.dark(), MileafColors.light()]) {
        final mode = colors.isDark ? '深色' : '浅色';
        for (final (name, background) in [
          ('canvas', colors.canvas),
          ('surface', colors.surface),
        ]) {
          expect(
            contrastRatio(colors.seriesPrimary, background),
            greaterThanOrEqualTo(3),
            reason: '$mode 主系列在 $name 上未达图形 3:1',
          );
          expect(
            contrastRatio(colors.seriesSecondary, background),
            greaterThanOrEqualTo(3),
            reason: '$mode 次系列在 $name 上未达图形 3:1（accent 50% 只有 1.8/2.8）',
          );
          expect(
            contrastRatio(colors.reference, background),
            greaterThanOrEqualTo(3),
            reason: '$mode 参照线在 $name 上未达图形 3:1',
          );
          expect(
            contrastRatio(colors.seriesNeutral, background),
            greaterThanOrEqualTo(3),
            reason: '$mode 中性序列在 $name 上未达图形 3:1',
          );
          expect(
            contrastRatio(colors.textFaint, background),
            greaterThanOrEqualTo(4.5),
            reason: '$mode 轴标签在 $name 上未达文本 4.5:1',
          );
        }
        // 主/次系列不能合并成一个读法。
        expect(
          contrastRatio(colors.seriesPrimary, colors.seriesSecondary),
          greaterThanOrEqualTo(1.4),
          reason: '$mode 主次系列明度几乎相同',
        );
        // hero 内图表：accentHero 系列 + heroFaint 轴标签。
        expect(
          contrastRatio(colors.accentHero, colors.hero),
          greaterThanOrEqualTo(3),
          reason: '$mode hero 内系列在 hero 上未达图形 3:1',
        );
        expect(
          contrastRatio(colors.heroFaint, colors.hero),
          greaterThanOrEqualTo(4.5),
          reason: '$mode hero 内轴标签未达文本 4.5:1',
        );
      }
    });

    test('使用日历的未知、零值、有里程格及按压态日期与读数均达 4.5', () {
      for (final colors in const [MileafColors.dark(), MileafColors.light()]) {
        for (final fill in [
          colors.surface,
          colors.segmentTrack,
          colors.accentSoft,
        ]) {
          for (final bg in [
            fill,
            compositeOver(colors.pressOverlay, colors.pressOverlay.a, fill),
          ]) {
            for (final ink in [colors.textSecondary, colors.text]) {
              expect(contrastRatio(ink, bg), greaterThanOrEqualTo(4.5));
            }
          }
        }
      }
    });

    test('比较与状态不靠红绿，线只用于非文本装饰', () {
      const dark = MileafColors.dark();
      final reference = contrastRatio(dark.reference, dark.canvas);
      final warning = contrastRatio(dark.warning, dark.canvas);
      final error = contrastRatio(dark.error, dark.canvas);
      expect({reference > 4.5, warning > 4.5, error > 4.5}, {true});
      // Lines are decorative 1px strokes and never carry information alone.
      expect(dark.line.a, lessThan(.3));
      expect(dark.lineStrong.a, lessThan(.3));
    });
  });

  group('token 完整性', () {
    test('间距为 4px 基准的有名档位', () {
      // Prism spec S04.1：刻度 4/8/12/16/20/24/32/40/48；区块间距落在 24。
      final spacing = <double>[
        MileafSpace.s4,
        MileafSpace.s8,
        MileafSpace.s12,
        MileafSpace.s16,
        MileafSpace.s20,
        MileafSpace.s24,
        MileafSpace.s32,
        MileafSpace.s40,
        MileafSpace.s48,
      ];
      expect(spacing, [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 32.0, 40.0, 48.0]);
      expect(MileafSpace.section, MileafSpace.s24);
      for (final step in spacing) {
        expect(step % 4, 0);
      }
      expect(MileafSpace.touch, 44);
      expect(MileafSpace.touchAndroid, 48);
      expect(MileafSpace.navHeight, 64);
      // R01：不再假定固定 84 的滚动余量（contentBottom 已移除，由各页按
      // 实际底栏高度+安全区+16 计算）；R05/P12：列表行下限 56→72。
      expect(MileafSpace.rowMin, 72);
      // R05：输入最小 52。
      expect(MileafSpace.inputMinHeight, 52);
    });

    test('圆角与动效时长锁定', () {
      expect(
        [
          MileafRadius.none.x,
          MileafRadius.xs,
          MileafRadius.sm,
          MileafRadius.md,
          MileafRadius.lg,
          MileafRadius.surface,
          MileafRadius.card,
          MileafRadius.iconBase,
          MileafRadius.tag,
          MileafRadius.sheet,
          MileafRadius.full,
        ],
        [0.0, 4.0, 10.0, 12.0, 20.0, 22.0, 22.0, 11.0, 8.0, 28.0, 999.0],
      );
      // Prism S05.4：主卡 22、图标底座 11、标签 8。
      expect(MileafRadius.card, 22);
      expect(MileafRadius.iconBase, 11);
      expect(MileafRadius.tag, 8);
      // R07 时长合同（原值 120/160/180/220/240/500）：
      // AP01（§4 M01/PD11）：press 100→120（按压覆盖层消退 120ms easeOut，
      // 修订 R07 的 100ms）；value 220→160（局部快照更新 160ms）、
      // chart 500 删除（图表首次/刷新 0，无绘制生长，A13）、skeleton 1200
      // 删除（U03：静态骨架，无无限脉冲）。enter 180 保留：MileafPageEnter
      // 已改为即时直出（U03），仅剩 map_privacy_page 自绘 chevron 消费，
      // 待 U10 P12 迁移后随 MileafCurves.enter 一并删除。
      expect(
        {
          MileafDurations.press.inMilliseconds,
          MileafDurations.tab.inMilliseconds,
          MileafDurations.selection.inMilliseconds,
          MileafDurations.enter.inMilliseconds,
          MileafDurations.value.inMilliseconds,
          MileafDurations.sheetIn.inMilliseconds,
          MileafDurations.sheetOut.inMilliseconds,
        },
        {120, 160, 180, 220, 280},
      );
      // R06：参照线 1.5 虚线 4/4，比 2px 主线细一档。
      expect(MileafChartMetrics.referenceStroke, 1.5);
    });

    test('五级字号与尺寸变体', () {
      // Prism S05.5：range 44 / display 36 / largeTitle 32 / metricMd 21。
      expect(MileafType.rangeSize, 44);
      expect(MileafType.displaySize, 36);
      expect(MileafType.metricLgSize, 32);
      expect(MileafType.metricMdSize, 21);
      expect(MileafType.largeTitleSize, 32);
      expect(MileafType.title2Size, 22);
      expect(MileafType.headlineSize, 17);
      expect(MileafType.bodySize, 17);
      expect(MileafType.subheadlineSize, 15);
      expect(MileafType.footnoteSize, 13);
      expect(MileafType.captionSize, 12);
      expect(MileafType.displayTracking, -.025);
      expect(MileafType.rangeTracking, -.03);
      expect(MileafType.headlineTracking, 0);
    });

    test('每个字号 level 都带 tabular figures', () {
      final type = MileafTextStyles.resolve(const MileafColors.dark());
      for (final style in [
        type.display,
        type.metricLg,
        type.metricMd,
        type.title2,
        type.body,
        type.subheadline,
        type.footnote,
      ]) {
        expect(style.fontFamily, 'Inter');
        expect(style.fontFamilyFallback, contains('PingFang SC'));
        expect(
          style.fontFeatures?.any((f) => f.feature == 'tnum'),
          isTrue,
          reason: '所有数字必须 tabular',
        );
      }
    });

    test('语义色取自 primitive，两模式 hero 与 surface 一致', () {
      const dark = MileafColors.dark();
      const light = MileafColors.light();
      expect(dark.hero, MileafPalette.slate900);
      expect(dark.canvas, MileafPalette.canvasDark);
      expect(light.hero, MileafPalette.paper0);
      expect(light.canvas, MileafPalette.canvasLight);
      expect(light.surface, MileafPalette.paper0);
      expect(light.accent, MileafPalette.brand);
      expect(light.accentStrong, MileafPalette.brandStrongLight);
      expect(light.accentHero, MileafPalette.brand);
      expect(dark.accent, MileafPalette.brandForegroundDark);
      // Dark merges the two accent strengths by design (Spec §1 R3).
      expect(dark.accentStrong, dark.accent);
    });

    test('线条与叠加层的透明度与 Spec §3 一致', () {
      // Alpha is the only thing these tokens carry; a wrong percentage is a
      // whole-page layering error that contrast maths cannot catch.
      int pct(Color color) => (color.a * 100).round();
      const dark = MileafColors.dark();
      const light = MileafColors.light();
      expect([pct(dark.line), pct(dark.lineStrong)], [10, 17]);
      expect([pct(light.line), pct(light.lineStrong)], [8, 14]);
      expect([pct(dark.nav), pct(light.nav)], [90, 88]);
      expect([pct(dark.scrim), pct(light.scrim)], [50, 35]);
      expect([pct(dark.skeleton), pct(light.skeleton)], [7, 6]);
      expect(dark.accentSoft, MileafPalette.accentSoftDark);
      expect([pct(dark.accentSoft)], [100]);
      expect(light.accentSoft, MileafPalette.accentSoftLight);
      // 按压叠色沿用 Prism 前取值：底栏按压高光吃这一档，而底栏冻结
      // （ADR 0023 S18.3），所以 6% 不能被 Prism 的 5% 顶掉。
      expect([pct(dark.pressOverlay), pct(light.pressOverlay)], [4, 6]);
      // R04/R05 supersede the old 60% overlay with a ≥3:1 focus boundary.
      expect(dark.focusRing, dark.accentStrong);
    });

    test('accentStrong 参与 copyWith 与主题插值', () {
      const dark = MileafColors.dark();
      const light = MileafColors.light();
      expect(
        light.copyWith(accentStrong: dark.accentStrong).accentStrong,
        dark.accentStrong,
      );
      final mid = dark.lerp(light, .5);
      // Without `accentStrong` in `lerp` the 200ms theme switch would jump.
      expect(
        mid.accentStrong,
        Color.lerp(dark.accentStrong, light.accentStrong, .5),
      );
      expect(mid.accentStrong, isNot(dark.accentStrong));
      expect(mid.accentStrong, isNot(light.accentStrong));
    });

    test('hero 卡片几何与中性浅色阴影已就位', () {
      expect(MileafSpace.cardInset, 12);
      expect(MileafSpace.cardPad, 16);
      // Spec §5.2: light sheet shadow is neutral 10% graphite, not warm grey.
      expect(MileafElevation.sheetLight.single.color, const Color(0x1A0E1319));
      expect(MileafElevation.sheetLight.single.blurRadius, 40);
      expect(MileafElevation.sheetLight.single.offset, const Offset(0, 12));
    });

    test('主题挂载语义与字号扩展，两种亮度都挂 canvas 底', () {
      final dark = mileafTheme(Brightness.dark);
      expect(dark.scaffoldBackgroundColor, const MileafColors.dark().canvas);
      expect(dark.extension<MileafColors>(), isA<MileafColors>());
      expect(dark.extension<MileafTextStyles>()?.headline.fontSize, 17);
      final light = mileafTheme(Brightness.light);
      expect(light.scaffoldBackgroundColor, const MileafColors.light().canvas);
      expect(
        light.textTheme.bodyMedium?.fontFamily,
        'Inter',
        reason: 'Material 文本也使用锁定字体',
      );
    });

    test('页面不再引用旧 lakeTheme', () {
      final offenders = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .where((file) => file.readAsStringSync().contains('lakeTheme'))
          .map((file) => file.path)
          .toList();
      expect(offenders, isEmpty);
    });
  });

  group('Inter 字体资产', () {
    testWidgets('三字重与 OFL 随包并可加载', (tester) async {
      for (final file in [
        'Inter-Regular.ttf',
        'Inter-Medium.ttf',
        'Inter-SemiBold.ttf',
      ]) {
        final data = await rootBundle.load('assets/fonts/$file');
        expect(data.lengthInBytes, greaterThan(100000), reason: file);
      }
      final license = await rootBundle.loadString('assets/fonts/OFL.txt');
      expect(license, contains('SIL Open Font License'));

      for (final file in [
        'Inter-Regular.ttf',
        'Inter-Medium.ttf',
        'Inter-SemiBold.ttf',
      ]) {
        final bytes = await rootBundle.load('assets/fonts/$file');
        await (FontLoader('Inter')..addFont(Future.value(bytes))).load();
      }
      await tester.pumpWidget(
        MaterialApp(
          theme: mileafTheme(Brightness.dark),
          home: const Scaffold(
            body: Text(
              '320 km 1,198.6 行笺',
              style: TextStyle(fontFamily: 'Inter'),
            ),
          ),
        ),
      );
      expect(find.textContaining('1,198.6'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('品牌与图标', () {
    testWidgets('M 径在 18/24/32/58 深浅底都可绘制', (tester) async {
      for (final brightness in Brightness.values) {
        for (final size in [18.0, 24.0, 32.0, 58.0]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: mileafTheme(brightness),
              home: Scaffold(
                body: Center(
                  child: BrandMark(size: size, semanticLabel: '行笺 $size'),
                ),
              ),
            ),
          );
          expect(tester.getSize(find.byType(BrandMark)), Size.square(size));
          expect(tester.takeException(), isNull);
          expect(find.byType(CustomPaint), findsWidgets);
        }
      }
    });

    testWidgets('字标包含中文名与拉丁描述', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: mileafTheme(Brightness.dark),
          home: const Scaffold(body: MileafWordmark()),
        ),
      );
      expect(find.text('行笺'), findsOneWidget);
      expect(find.text('MILEAF'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('29 个关键图标在 16/20/24 都可绘制', (tester) async {
      // AP01（R32）：新增 calendar/more/expand/chevronDown/back/plus/
      // minus/moon/offline 九个自绘图标，总数 16→25。
      // MC03（CL11）：再扩 leaf/thermometer/speed/share，总数 25→29。
      expect(MileafIconName.values.length, 29);
      for (final brightness in Brightness.values) {
        for (final size in [
          MileafIconMetrics.inline,
          MileafIconMetrics.nav,
          MileafIconMetrics.header,
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: mileafTheme(brightness),
              home: Scaffold(
                body: Wrap(
                  children: [
                    for (final name in MileafIconName.values)
                      MileafIcon(name, size: size, semanticLabel: name.name),
                  ],
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          expect(
            tester.getSize(find.byType(MileafIcon).first),
            Size.square(size),
          );
        }
      }
    });
  });

  group('响应式与动效', () {
    testWidgets('页面左右留白统一 16（Prism S05.4）', (tester) async {
      Future<double> inset(double width) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        late double value;
        await tester.pumpWidget(
          MaterialApp(
            theme: mileafTheme(Brightness.dark),
            home: Builder(
              builder: (context) {
                value = MileafLayout.pageInset(context);
                return const SizedBox();
              },
            ),
          ),
        );
        return value;
      }

      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      expect(await inset(360), 16);
      expect(await inset(390), 16);
      expect(await inset(430), 16);
    });

    testWidgets('150% 起进入大字号断点', (tester) async {
      Future<bool> large(double scale) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        late bool value;
        await tester.pumpWidget(
          MaterialApp(
            theme: mileafTheme(Brightness.dark),
            home: Builder(
              builder: (context) {
                value = MileafLayout.largeText(context);
                return const SizedBox();
              },
            ),
          ),
        );
        return value;
      }

      addTearDown(
        () => tester.platformDispatcher.clearTextScaleFactorTestValue(),
      );
      expect(await large(1.0), isFalse);
      expect(await large(1.49), isFalse);
      expect(await large(1.5), isTrue);
      expect(await large(2.0), isTrue);
    });
  });
}
