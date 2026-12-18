import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/design/semantic.dart';

/// ADR 0024 V03，每档按浅、深排列。
void main() {
  const light = MileafColors.light();
  const dark = MileafColors.dark();

  const expected = <(MileafHue, List<int>)>[
    (
      MileafHue.sky,
      [
        0xFF0A61DC,
        0xFF123B8A,
        0xFF0C7CE8,
        0xFF38C0FF,
        0xFF0558B8,
        0xFF70D4FF,
        0xFFE6F2FF,
        0xFF112542,
        0xFFA6DCFF,
        0xFF7AD6FF,
      ],
    ),
    (
      MileafHue.mint,
      [
        0xFF067557,
        0xFF0A4D3C,
        0xFF009665,
        0xFF2BE3A0,
        0xFF046E4D,
        0xFF5FF0BA,
        0xFFE3F9F0,
        0xFF0E2C25,
        0xFF80FAD0,
        0xFF52F2B8,
      ],
    ),
    (
      MileafHue.teal,
      [
        0xFF056F7D,
        0xFF0B4954,
        0xFF008C9C,
        0xFF34DCEB,
        0xFF046B78,
        0xFF6EEBF5,
        0xFFE0F6F9,
        0xFF0E2B33,
        0xFF8DF0FA,
        0xFF6EF0FA,
      ],
    ),
    (
      MileafHue.coral,
      [
        0xFFC2391A,
        0xFF7A241E,
        0xFFDF4824,
        0xFFFF7657,
        0xFFB83616,
        0xFFFF9A82,
        0xFFFFECE6,
        0xFF311819,
        0xFFFFD0C2,
        0xFFFFA894,
      ],
    ),
    (
      MileafHue.plum,
      [
        0xFF5B37D6,
        0xFF3B2485,
        0xFF6E44F5,
        0xFFA685FF,
        0xFF532EC9,
        0xFFC4ADFF,
        0xFFEFEAFF,
        0xFF211A3D,
        0xFFD2C2FF,
        0xFFCCB8FF,
      ],
    ),
    (
      MileafHue.sand,
      [
        0xFF9C5100,
        0xFF613B0C,
        0xFFC76B00,
        0xFFFFC445,
        0xFF944D00,
        0xFFFFD87A,
        0xFFFEF4DC,
        0xFF2D2211,
        0xFFFFE199,
        0xFFFFE08F,
      ],
    ),
    (
      MileafHue.mutedPlum,
      [
        0xFF3E485C,
        0xFF262D3D,
        0xFF546078,
        0xFF94A1BA,
        0xFF414B61,
        0xFFB9C3D8,
        0xFFECEFF5,
        0xFF1C202C,
        0xFFCBD3E6,
        0xFFCBD5E8,
      ],
    ),
  ];
  const markers = {
    MileafHue.sky: 0xFF7DD3FC,
    MileafHue.mint: 0xFF6EE7B7,
    MileafHue.teal: 0xFF76E1DD,
    MileafHue.coral: 0xFFFDBA74,
    MileafHue.plum: 0xFFC3A6FF,
    MileafHue.mutedPlum: 0xFF94A3B8,
    MileafHue.sand: 0xFFFCD34D,
  };
  test('七域五档双主题逐值匹配，焦点反白并保留标记', () {
    expect(expected.map((e) => e.$1).toSet(), MileafHue.values.toSet());
    for (final (h, v) in expected) {
      expect(h.marker, Color(markers[h]!));
      for (final c in [light, dark]) {
        final f = c.focusCard(h);
        expect(
          [f.fill, h.solid(c), h.strong(c), h.surface(c), f.heroAccent],
          [for (int i = c.isDark ? 1 : 0; i < 10; i += 2) Color(v[i])],
          reason: h.name,
        );
        expect(c.cardSurface(h), h.surface(c));
        expect(c.focused(h).surface, f.fill);
        expect(c.focused(h).text, f.text);
        expect(f.text, Colors.white);
        expect(f.muted, Colors.white.withValues(alpha: c.isDark ? .84 : .90));
        expect(f.divider, Colors.white.withValues(alpha: c.isDark ? .18 : .22));
        expect(f.rim, Colors.white.withValues(alpha: c.isDark ? .14 : .16));
        expect(
          f.capsule,
          c.isDark
              ? Colors.white.withValues(alpha: .14)
              : Colors.black.withValues(alpha: .16),
        );
      }
    }
  });

  test('V09 构成副色、主操作与原底栏各取对应色板', () {
    expect(MileafHue.mint.secondarySeries(light), const Color(0xFF045E42));
    expect(MileafHue.mint.secondarySeries(dark), const Color(0xFF00A870));
    expect(light.primaryAction, const Color(0xFF2B54F5));
    expect(dark.primaryAction, const Color(0xFF789BFF));
    expect(light.onPrimaryAction, Colors.white);
    expect(dark.onPrimaryAction, const Color(0xFF0B0C10));
    expect(light.navigationActive, const Color(0xFF0B62C4));
    expect(dark.navigationActive, const Color(0xFF64A8FF));
    expect(dark.navigationSolid, const Color(0xFF191E25));
    expect(light.navigationSelection, const Color(0xFFE6E9ED));
    expect(
      light.lerp(dark, .49).navigationSolid,
      Color.lerp(Colors.white, const Color(0xFF12161C), .49),
    );
    expect(
      light.lerp(dark, .51).navigationSolid,
      Color.lerp(Colors.white, const Color(0xFF191E25), .51),
    );
  });

  group('VH24 大面积中性面保留低彩度', () {
    // OKLab/OKLCH 转换（与规格 §4 的推导同一口径）。
    (double, double, double) oklch(Color c) {
      double lin(double v) => v <= 0.04045
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
      final r = lin(c.r), g = lin(c.g), b = lin(c.b);
      final l = math
          .pow(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b, 1 / 3)
          .toDouble();
      final m = math
          .pow(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b, 1 / 3)
          .toDouble();
      final s = math
          .pow(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b, 1 / 3)
          .toDouble();
      final okL = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s;
      final okA = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
      final okB = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;
      final chroma = math.sqrt(okA * okA + okB * okB);
      final hue = (math.atan2(okB, okA) * 180 / math.pi + 360) % 360;
      return (okL, chroma, hue);
    }

    test('浅色与深色的大面积中性面维持低彩度', () {
      // S01.6：页面底色与内容卡这些大面积只用中性色；发丝线与文字允许
      // Prism 冷调偏蓝，不在本条纪律内。
      for (final colors in <MileafColors>[light, dark]) {
        final neutrals = <String, Color>{
          'canvas': colors.canvas,
          'cardSurface': colors.cardSurface(),
          'surface': colors.surface,
          'surfaceRaised': colors.surfaceRaised,
        };
        neutrals.forEach((name, color) {
          final (_, chroma, _) = oklch(color);
          expect(
            chroma,
            lessThanOrEqualTo(.03),
            reason: '$name 彩度 ${chroma.toStringAsFixed(4)} 超过 .03',
          );
        });
      }
    });
  });

  group('VH25 数据域 → 色相', () {
    test('六个域采用现行色阶，气候用暖砂、停放用中性梅紫', () {
      const expected = <MileafDataDomain, MileafHue>{
        MileafDataDomain.journey: MileafHue.sky,
        MileafDataDomain.energy: MileafHue.mint,
        MileafDataDomain.efficiency: MileafHue.teal,
        MileafDataDomain.cost: MileafHue.coral,
        MileafDataDomain.climate: MileafHue.sand,
        MileafDataDomain.dwell: MileafHue.mutedPlum,
      };
      expected.forEach((domain, hue) {
        expect(domain.hue, hue, reason: '${domain.name} → ${hue.name}');
        expect(domain.solid(light), hue.solid(light));
        expect(domain.strong(light), hue.strong(light));
      });
      final used = expected.values.toSet();
      expect(used, hasLength(6));
      expect(MileafHue.values, containsAll(used));
      // Prism 新增 sand（climate），共 7 个色相。
      expect(MileafHue.values.toSet(), hasLength(7));
    });

    test('交互与数据各自取色，数据域不占用动作蓝', () {
      expect(light.accentStrong, const Color(0xFF2B54F5));
      expect(dark.accentStrong, const Color(0xFF789BFF));
      for (final domain in MileafDataDomain.values) {
        expect(
          domain.solid(light),
          isNot(light.accent),
          reason: '${domain.name} 数据色不得等同动作蓝',
        );
      }
      expect(MileafDataDomain.climate.hue, MileafHue.sand);
      expect(MileafDataDomain.dwell.hue, MileafHue.mutedPlum);
      expect(
        MileafDataDomain.climate.hue.marker,
        isNot(MileafDataDomain.dwell.hue.marker),
      );
      expect(
        light.cardSurface(MileafDataDomain.climate.hue),
        isNot(light.cardSurface(MileafDataDomain.dwell.hue)),
      );
    });
  });
}
