import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/design/semantic.dart';
import 'package:mileaf/src/design/theme.dart';
import 'package:mileaf/src/design/tokens.dart';

/// MC04b：五个图形组件的可选 `MileafHue? hue`。
///
/// 两组断言：缺省（hue 为 null）时取色与改造前逐值一致；给了色相时数据图形
/// 取该色相的档位（CL01/CL02），而轨道 / 刻度 / 文字这些次级元素不动。
const light = MileafColors.light();
const dark = MileafColors.dark();

Future<void> pumpComponent(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: mileafTheme(brightness),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: child,
        ),
      ),
    ),
  );
  await tester.pump();
}

dynamic _painterOf(WidgetTester tester, Type type) {
  final paint = tester.widget<CustomPaint>(
    find
        .descendant(of: find.byType(type), matching: find.byType(CustomPaint))
        .first,
  );
  return paint.painter;
}

/// BatteryArc 的弧前景与轨道（画笔的两个取色字段）。
(Color, Color) _arcColors(WidgetTester tester) {
  final painter = _painterOf(tester, BatteryArc);
  return (painter.arc as Color, painter.track as Color);
}

/// ShareRing 的分段色，按段序。
List<Color> _ringColors(WidgetTester tester) {
  final painter = _painterOf(tester, MileafShareRing);
  return List<Color>.from(painter.colors as List<Color>);
}

/// 所有装饰盒的底色，按树的先后顺序（轨道在前、填充在后）。
List<Color> _decorationColors(WidgetTester tester, Type type) => [
  for (final box in tester.widgetList<DecoratedBox>(
    find.descendant(of: find.byType(type), matching: find.byType(DecoratedBox)),
  ))
    (box.decoration as BoxDecoration).color!,
];

void main() {
  test('小占比构成段不反向绘制', () {
    final arcs = shareRingArcs(fractions: const [.999, .001], radius: 46);
    expect(arcs.last.$3, inExclusiveRange(0, .007));
  });
  testWidgets('区间条保留方向、零、满值和未知读屏', (tester) async {
    for (final (start, end, label) in [
      (100, 0, '出发 100 %，到达 0 %'),
      (0, null, '出发 0 %，到达 未知'),
    ]) {
      await pumpComponent(
        tester,
        SocIntervalBar(start: start, end: end, hue: MileafHue.mint),
      );
      expect(find.bySemanticsLabel('电量区间，$label，尺度 0 至 100%'), findsOneWidget);
      expect(_decorationColors(tester, SocIntervalBar), [
        light.segmentTrack,
        if (end != null) MileafHue.mint.solid(light),
      ]);
    }
  });
  group('BatteryArc.hue', () {
    testWidgets('hue 缺省：弧取 accent、轨道用 wash', (tester) async {
      await pumpComponent(tester, const BatteryArc(level: 68));
      final (arc, track) = _arcColors(tester);
      expect(arc, light.accent);
      expect(track, light.segmentTrack);
    });

    testWidgets('hue 缺省且 onHero：弧取 accentHero', (tester) async {
      await pumpComponent(tester, const BatteryArc(level: 68, onHero: true));
      expect(_arcColors(tester).$1, light.accentHero);
    });

    testWidgets('hue = energy：弧取 hue.solid，轨道不变', (tester) async {
      await pumpComponent(
        tester,
        const BatteryArc(level: 68, hue: MileafHue.mint),
      );
      final (arc, track) = _arcColors(tester);
      expect(arc, MileafHue.mint.solid(light));
      expect(arc, const Color(0xFF009665));
      expect(track, light.segmentTrack, reason: '轨道是次级元素，不跟随色相');
    });

    testWidgets('hue 在深色取深色档', (tester) async {
      await pumpComponent(
        tester,
        const BatteryArc(level: 68, hue: MileafHue.mint),
        brightness: Brightness.dark,
      );
      expect(_arcColors(tester).$1, const Color(0xFF2BE3A0));
    });

    testWidgets('焦点环用亮弧、白色 16% 轨道与 7.5 描边', (tester) async {
      await pumpComponent(
        tester,
        const MileafModuleCard.focused(
          hue: MileafHue.mint,
          child: BatteryArc(level: 68, hue: MileafHue.mint, onHero: true),
        ),
      );
      final (arc, track) = _arcColors(tester);
      expect(arc, light.focusCard(MileafHue.mint).heroAccent);
      expect(track, const Color(0xFFFFFFFF).withValues(alpha: .16));
      expect(MileafSpace.ringStroke, 7.5);
    });
  });

  group('MileafShareRing.hue', () {
    const segments = [
      ShareRingSegment(label: 'AC', value: 70, color: Color(0xFF74DDA8)),
      ShareRingSegment(label: 'DC', value: 20, color: Color(0xFF3A7F63)),
      ShareRingSegment(label: '未知', value: 10, color: Color(0xFF9AA5B1)),
    ];

    testWidgets('hue 缺省：逐段沿用调用方的颜色', (tester) async {
      await pumpComponent(
        tester,
        const MileafShareRing(
          segments: segments,
          centerValue: '70',
          centerLabel: 'AC',
        ),
      );
      expect(_ringColors(tester), [
        for (final segment in segments) segment.color,
      ]);
    });

    testWidgets('hue = energy：主段 solid、次段使用系列副色、未知段中性', (tester) async {
      await pumpComponent(
        tester,
        const MileafShareRing(
          segments: segments,
          centerValue: '70',
          centerLabel: 'AC',
          hue: MileafHue.mint,
        ),
      );
      expect(_ringColors(tester), [
        MileafHue.mint.solid(light),
        MileafHue.mint.secondarySeries(light),
        segments[2].color,
      ]);
      expect(MileafHue.mint.secondarySeries(light), const Color(0xFF045E42));
    });

    testWidgets('hue 在深色取深色档与深色系列副色', (tester) async {
      await pumpComponent(
        tester,
        const MileafShareRing(
          segments: segments,
          centerValue: '70',
          hue: MileafHue.mint,
        ),
        brightness: Brightness.dark,
      );
      expect(_ringColors(tester), [
        const Color(0xFF2BE3A0),
        const Color(0xFF00A870),
        segments[2].color,
      ]);
    });
  });

  group('MileafCategoryBars.hue', () {
    const values = [('AC', 12.0), ('DC', 8.0), ('未知', 1.0)];

    testWidgets('hue 缺省：三档沿用 series token', (tester) async {
      await pumpComponent(tester, const MileafCategoryBars(values: values));
      expect(_decorationColors(tester, MileafCategoryBars), [
        light.line,
        light.seriesPrimary,
        light.line,
        light.seriesSecondary,
        light.line,
        light.seriesNeutral,
      ]);
    });

    testWidgets('hue = energy：柱取 hue.solid 与 hue.strong，未知仍中性', (tester) async {
      await pumpComponent(
        tester,
        const MileafCategoryBars(values: values, hue: MileafHue.mint),
      );
      expect(_decorationColors(tester, MileafCategoryBars), [
        light.line,
        MileafHue.mint.solid(light),
        light.line,
        MileafHue.mint.secondarySeries(light),
        light.line,
        light.seriesNeutral,
      ]);
    });

    testWidgets('hue = journey：图表使用行程天蓝', (tester) async {
      await pumpComponent(
        tester,
        const MileafCategoryBars(values: values, hue: MileafHue.sky),
      );
      expect(_decorationColors(tester, MileafCategoryBars), [
        light.line,
        MileafHue.sky.solid(light),
        light.line,
        MileafHue.sky.secondarySeries(light),
        light.line,
        light.seriesNeutral,
      ]);
    });
  });

  group('MileafCompositionBar.hue', () {
    const segments = [('AC', 70.0), ('DC', 20.0), ('未知', 10.0)];

    List<Color> colors(WidgetTester tester) => [
      for (final box in tester.widgetList<ColoredBox>(
        find.descendant(
          of: find.byType(MileafCompositionBar),
          matching: find.byType(ColoredBox),
        ),
      ))
        box.color,
    ];

    testWidgets('hue 缺省：主段 seriesPrimary、次段 seriesSecondary', (tester) async {
      await pumpComponent(
        tester,
        const MileafCompositionBar(segments: segments),
      );
      expect(colors(tester), [
        light.seriesPrimary,
        light.seriesSecondary,
        light.seriesNeutral,
      ]);
    });

    testWidgets('hue = energy：主段 solid、次段使用系列副色', (tester) async {
      await pumpComponent(
        tester,
        const MileafCompositionBar(segments: segments, hue: MileafHue.mint),
      );
      expect(colors(tester), [
        MileafHue.mint.solid(light),
        MileafHue.mint.secondarySeries(light),
        light.seriesNeutral,
      ]);
    });

    testWidgets('hue 在深色取深色档', (tester) async {
      await pumpComponent(
        tester,
        const MileafCompositionBar(segments: segments, hue: MileafHue.mint),
        brightness: Brightness.dark,
      );
      expect(colors(tester), [
        const Color(0xFF2BE3A0),
        const Color(0xFF00A870),
        dark.seriesNeutral,
      ]);
    });

    testWidgets('AC 缺失时 DC 和未知保留各自的图例档位', (tester) async {
      await pumpComponent(
        tester,
        const MileafCompositionBar(
          segments: [('AC', null), ('DC', 20), ('未知', 10)],
          hue: MileafHue.mint,
        ),
        brightness: Brightness.dark,
      );
      expect(colors(tester), [const Color(0xFF00A870), dark.seriesNeutral]);
    });
  });

  group('SocIntervalBar.hue', () {
    testWidgets('hue 缺省：区间带取 accent、轨道取 segmentTrack', (tester) async {
      await pumpComponent(tester, const SocIntervalBar(start: 18, end: 82));
      final colors = _decorationColors(tester, SocIntervalBar);
      expect(colors, [light.segmentTrack, light.accent]);
    });

    testWidgets('hue = energy：wash 背轨与 Mint 图形', (tester) async {
      await pumpComponent(
        tester,
        const SocIntervalBar(start: 18, end: 82, hue: MileafHue.mint),
      );
      final colors = _decorationColors(tester, SocIntervalBar);
      expect(colors, [light.segmentTrack, MileafHue.mint.solid(light)]);
      expect(colors.last.a, 1.0, reason: '区间带填充不透明度保持现状');
    });

    testWidgets('hue 在深色取深色档', (tester) async {
      await pumpComponent(
        tester,
        const SocIntervalBar(start: 18, end: 82, hue: MileafHue.mint),
        brightness: Brightness.dark,
      );
      expect(_decorationColors(tester, SocIntervalBar), [
        dark.segmentTrack,
        const Color(0xFF2BE3A0),
      ]);
    });
  });
}
