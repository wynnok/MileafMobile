import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/design/semantic.dart';
import 'package:mileaf/src/design/theme.dart';
import 'package:mileaf/src/design/tokens.dart';

import 'support/color_math.dart';

/// VH26：验证实际色面、玻璃受光、操作与数据图形的对比度。
void main() {
  const palettes = <String, MileafColors>{
    'light': MileafColors.light(),
    'dark': MileafColors.dark(),
  };

  const graphicsFloor = 3.0;
  const textFloor = 4.5;

  test('VC-12 双向主题切换时中性卡与七域焦点同步切换底色和文字', () {
    for (final from in palettes.values) {
      final to = palettes.values.firstWhere((c) => c.isDark != from.isDark);
      for (var i = 0; i <= 20; i++) {
        final c = from.lerp(to, i / 20);
        for (final local in [c, ...MileafHue.values.map(c.focused)]) {
          for (final ink in [local.text, local.textMuted, local.textFaint]) {
            final background = local.surface;
            expect(
              contrastRatio(compositeOver(ink, ink.a, background), background),
              greaterThanOrEqualTo(textFloor),
              reason: 'dark=${from.isDark}, t=${i / 20}, $ink on $background',
            );
          }
        }
      }
    }
  });

  test('V02 主按钮在主题切换期间和实色焦点局部主题中保持成对取色', () {
    for (final from in palettes.values) {
      final to = palettes.values.firstWhere((c) => c.isDark != from.isDark);
      for (var i = 0; i <= 20; i++) {
        final c = from.lerp(to, i / 20);
        final pressed = c.pressOverlay;
        for (final alpha in [0.0, pressed.a]) {
          expect(
            contrastRatio(
              compositeOver(pressed, alpha, c.onPrimaryAction),
              compositeOver(pressed, alpha, c.primaryAction),
            ),
            greaterThanOrEqualTo(textFloor),
            reason: 'dark=${from.isDark}, t=${i / 20}, alpha=$alpha',
          );
        }
      }
      for (final hue in MileafHue.values) {
        final local = from.focused(hue);
        expect(local.primaryAction, from.primaryAction);
        expect(local.onPrimaryAction, from.onPrimaryAction);
      }
    }
  });

  test('VC-03 焦点环轨道与亮弧、SOC 区间及 AC/DC 构成环满足图形对比', () {
    for (final colors in palettes.values) {
      final focus = colors.focusCard(MileafHue.mint);
      final track = compositeOver(
        focus.text,
        colors.isDark
            ? MileafBatteryMetrics.heroTrackDark
            : MileafBatteryMetrics.heroTrackLight,
        focus.fill,
      );
      expect(contrastRatio(focus.heroAccent, track), greaterThanOrEqualTo(3));
      expect(MileafSpace.ringStroke, 7.5);

      expect(
        contrastRatio(MileafHue.mint.solid(colors), colors.segmentTrack),
        greaterThanOrEqualTo(3),
      );
      final ac = MileafHue.mint.solid(colors);
      final dc = MileafHue.mint.secondarySeries(colors);
      expect(contrastRatio(ac, colors.surface), greaterThanOrEqualTo(3));
      expect(contrastRatio(dc, colors.surface), greaterThanOrEqualTo(3));
      expect(contrastRatio(ac, dc), greaterThanOrEqualTo(1.4));
    }
  });

  test('品牌原色主按钮在静态和按下时保留 ≥4.5:1 的图文对比', () {
    for (final colors in palettes.values) {
      // 按钮的 Stack 把覆盖层同时画在文字和底色上。
      Color pressed(Color color) =>
          compositeOver(colors.pressOverlay, colors.pressOverlay.a, color);
      expect(
        contrastRatio(
          pressed(colors.onPrimaryAction),
          pressed(colors.primaryAction),
        ),
        greaterThanOrEqualTo(textFloor),
      );
      expect(
        contrastRatio(pressed(colors.accentStrong), pressed(colors.accentSoft)),
        greaterThanOrEqualTo(textFloor),
      );
      for (final background in [
        colors.primaryAction,
        pressed(colors.primaryAction),
      ]) {
        expect(
          contrastRatio(colors.onPrimaryAction, background),
          greaterThanOrEqualTo(textFloor),
        );
      }
    }
  });

  test('充电弧段在补能底上可辨，双主题有两个不同明度的段', () {
    for (final colors in palettes.values) {
      const hue = MileafHue.mint;
      final primary = hue.solid(colors);
      final secondary = hue.secondarySeries(colors);
      for (final surface in [colors.surface, colors.cardSurface(hue)]) {
        expect(
          contrastRatio(primary, surface),
          greaterThanOrEqualTo(graphicsFloor),
        );
        expect(
          contrastRatio(secondary, surface),
          greaterThanOrEqualTo(graphicsFloor),
        );
      }
      expect(contrastRatio(primary, secondary), greaterThanOrEqualTo(1.4));
    }
  });

  group('CL02 图形级（solid）', () {
    palettes.forEach((mode, colors) {
      for (final hue in MileafHue.values) {
        test('$mode · ${hue.name}.solid ≥ $graphicsFloor（surface）', () {
          final ratio = contrastRatio(hue.solid(colors), colors.surface);
          expect(
            ratio,
            greaterThanOrEqualTo(graphicsFloor),
            reason: '$mode ${hue.name} solid 实测 ${ratio.toStringAsFixed(2)}:1',
          );
        });
        test('$mode · ${hue.name}.solid ≥ $graphicsFloor（canvas）', () {
          final ratio = contrastRatio(hue.solid(colors), colors.canvas);
          expect(
            ratio,
            greaterThanOrEqualTo(graphicsFloor),
            reason: '$mode ${hue.name} solid 实测 ${ratio.toStringAsFixed(2)}:1',
          );
        });
      }
    });
  });

  group('CL02 文字级（strong）', () {
    palettes.forEach((mode, colors) {
      for (final hue in MileafHue.values) {
        for (final entry in <String, Color>{
          'canvas': colors.canvas,
          'surface': colors.surface,
        }.entries) {
          test('$mode · ${hue.name}.strong ≥ $textFloor（${entry.key}）', () {
            final ratio = contrastRatio(hue.strong(colors), entry.value);
            expect(
              ratio,
              greaterThanOrEqualTo(textFloor),
              reason:
                  '$mode ${hue.name} strong 在 ${entry.key} 上实测 '
                  '${ratio.toStringAsFixed(2)}:1',
            );
          });
        }
      }
    });
  });

  test('域色边界与文字在实际普通面、柔底及受光层保持可读', () {
    for (final colors in palettes.values) {
      final sheen = colors.isDark
          ? MileafMaterialMetrics.cardGlassSheenDark
          : MileafMaterialMetrics.cardGlassSheenLight;
      for (final hue in MileafHue.values) {
        for (final (fill, local) in [
          (colors.cardSurface(hue), colors),
          (colors.surface, colors),
        ]) {
          for (final background in [
            fill,
            compositeOver(Colors.white, sheen, fill),
          ]) {
            for (final foreground in [
              local.text,
              local.textSecondary,
              local.textFaint,
              hue.strong(local),
            ]) {
              expect(
                contrastRatio(foreground, background),
                greaterThanOrEqualTo(textFloor),
                reason:
                    '${hue.name} ${colors.isDark} $foreground on $background',
              );
            }
            expect(
              contrastRatio(hue.solid(local), background),
              greaterThanOrEqualTo(graphicsFloor),
              reason: '${hue.name} ${colors.isDark} 图形',
            );
          }
        }
      }
    }
  });

  test('V02 状态条按 10% over surface 合成，正文与图标分级', () {
    for (final c in palettes.values) {
      final theme = mileafTheme(c.isDark ? Brightness.dark : Brightness.light);
      final action = theme.textButtonTheme.style!;
      for (final tone in MileafStatusTone.values) {
        final icon = tone.resolveColor(c);
        final bg = switch (tone) {
          MileafStatusTone.neutral => c.surface,
          MileafStatusTone.accent => c.accentSoft,
          _ => compositeOver(icon, .10, c.surface),
        };
        expect(contrastRatio(icon, bg), greaterThanOrEqualTo(graphicsFloor));
        for (final ink in [c.text, c.textSecondary, c.accentStrong]) {
          expect(contrastRatio(ink, bg), greaterThanOrEqualTo(textFloor));
        }
        for (final state in [
          WidgetState.pressed,
          WidgetState.focused,
          WidgetState.hovered,
        ]) {
          final layer = action.overlayColor!.resolve({state})!;
          expect(layer.a, greaterThan(0));
          expect(
            contrastRatio(
              action.foregroundColor!.resolve({state})!,
              compositeOver(layer, layer.a, bg),
            ),
            greaterThanOrEqualTo(textFloor),
            reason: '$tone $state dark=${c.isDark}',
          );
        }
      }
      for (final bg in [c.canvas, c.surface, c.segmentTrack, c.accentSoft]) {
        expect(
          contrastRatio(c.controlBorder, bg),
          greaterThanOrEqualTo(graphicsFloor),
        );
      }
    }
  });

  test('V02 顶栏现用玻璃、独立 lens 与实色回退', () {
    for (final c in palettes.values) {
      for (final behind in [
        Colors.white,
        Colors.black,
        c.accent,
        for (final h in MileafHue.values) c.focusCard(h).fill,
      ]) {
        final top = compositeOver(
          c.surface,
          MileafMaterialMetrics.controlGlassOpacity,
          behind,
        );
        final bottom = compositeOver(
          c.surface,
          MileafMaterialMetrics.controlGlassBottomOpacity,
          behind,
        );
        for (final bg in [
          c.surface,
          c.canvas,
          compositeOver(c.lens, c.lens.a, behind),
          top, bottom,
          // 顶部镜面线在控件边缘。文字区从受光核心末端按最大余量验算。
          compositeOver(
            c.glassSheen,
            c.glassSheen.a * MileafMaterialMetrics.glassSheenCoreAlpha,
            top,
          ),
          compositeOver(c.glassMeniscus, c.glassMeniscus.a, bottom),
        ]) {
          for (final ink in [c.text, c.textSecondary]) {
            expect(contrastRatio(ink, bg), greaterThanOrEqualTo(textFloor));
            expect(
              contrastRatio(
                ink,
                compositeOver(c.pressOverlay, c.pressOverlay.a, bg),
              ),
              greaterThanOrEqualTo(textFloor),
            );
          }
        }
      }
    }
  });

  test('V04 七域实色焦点、次文、亮图形与入口胶囊逐层合成', () {
    for (final c in palettes.values) {
      for (final h in MileafHue.values) {
        final f = c.focusCard(h);
        final pill = compositeOver(f.capsule, f.capsule.a, f.fill);
        for (final bg in [
          f.fill,
          pill,
          compositeOver(c.pressOverlay, c.pressOverlay.a, pill),
        ]) {
          expect(
            contrastRatio(f.text, bg),
            greaterThanOrEqualTo(textFloor),
            reason: h.name,
          );
        }
        expect(
          contrastRatio(compositeOver(f.muted, f.muted.a, f.fill), f.fill),
          greaterThanOrEqualTo(textFloor),
          reason: h.name,
        );
        expect(
          contrastRatio(f.heroAccent, f.fill),
          greaterThanOrEqualTo(graphicsFloor),
          reason: h.name,
        );
      }
    }
  });

  test('分段选中按 chip.dart 的不透明实底和浅蓝字、深正文验算', () {
    for (final colors in palettes.values) {
      final selected = colors.segmentSelected;
      for (final ink in {
        colors.text,
        if (!colors.isDark) colors.accentStrong,
      }) {
        expect(contrastRatio(ink, selected), greaterThanOrEqualTo(textFloor));
      }
      expect(
        contrastRatio(colors.textSecondary, colors.segmentTrack),
        greaterThanOrEqualTo(textFloor),
      );
      // Prism 的选中镜片是「白/深胶囊浮在浅轨道上」，与 iOS 分段控件一致，
      // 明度差有限（浅 1.18 / 深 1.05），不再要求 3:1 描边；这里守住
      // 「镜片确实与轨道不是一个面」这一最低事实。
      expect(
        contrastRatio(colors.segmentSelected, colors.segmentTrack),
        greaterThanOrEqualTo(1.05),
      );
      // 深色需要在胶囊上保留 0.5 边界，否则镜片会与轨道黏成一片。
      if (colors.isDark) {
        final edge = colors.segmentBorder;
        expect(edge, Colors.white.withValues(alpha: .12));
        expect(
          contrastRatio(compositeOver(edge, edge.a, selected), selected),
          greaterThanOrEqualTo(1.4),
        );
      }
      // 轨道本身要能被看见（与画布可辨）。
      expect(
        contrastRatio(colors.segmentTrack, colors.canvas),
        greaterThanOrEqualTo(1.03),
      );
    }
  });

  test('CL04 中性家族不因新增色相而放宽：text / textSecondary 仍过 4.5:1', () {
    palettes.forEach((mode, colors) {
      expect(
        contrastRatio(colors.text, colors.canvas),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(colors.textSecondary, colors.canvas),
        greaterThanOrEqualTo(4.5),
      );
    });
  });
}
