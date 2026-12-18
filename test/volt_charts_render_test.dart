import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/design/semantic.dart';
import 'package:mileaf/src/design/theme.dart';

import 'support/color_math.dart';
import 'support/pixel_probe.dart';
import 'support/render_fonts.dart';
import 'support/render_png.dart';

const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
void main() {
  setUpAll(() async {
    if (output.isNotEmpty) {
      await loadRenderFonts(
        cjkFontPath: const String.fromEnvironment('MILEAF_RENDER_FONT'),
      );
    }
  });
  for (final brightness in Brightness.values) {
    testWidgets('VC-03 ${brightness.name} 实绘亮弧、轨道、区间与构成', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetDevicePixelRatio();
        tester.view.resetPhysicalSize();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      final c = brightness == Brightness.light
          ? const MileafColors.light()
          : const MileafColors.dark();
      const mint = MileafHue.mint;
      final ac = mint.solid(c), dc = mint.secondarySeries(c);
      for (final width in [390, if (output.isNotEmpty) 320]) {
        tester.view.physicalSize = Size(
          width.toDouble(),
          width == 320 ? 1800 : 980,
        );
        tester.platformDispatcher.textScaleFactorTestValue = width == 320
            ? 2
            : 1;
        final key = GlobalKey();
        final values = <num?>[12, 32, 0, null, 44, 21, 36];
        await tester.pumpWidget(
          MaterialApp(
            theme: mileafTheme(brightness),
            home: Scaffold(
              body: SingleChildScrollView(
                child: RepaintBoundary(
                  key: key,
                  child: ColoredBox(
                    color: c.canvas,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          MileafModuleCard.focused(
                            hue: mint,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                for (final stroke in [7.0, null])
                                  BatteryArc(
                                    level: 68,
                                    onHero: true,
                                    labelInside: true,
                                    showLabel: false,
                                    hue: mint,
                                    stroke: stroke,
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          MileafModuleCard(
                            child: Column(
                              children: [
                                const SocIntervalBar(
                                  start: 82,
                                  end: 18,
                                  hue: mint,
                                ),
                                Builder(
                                  builder: (context) {
                                    final ring = MileafShareRing(
                                      size: 104,
                                      hue: mint,
                                      segments: [
                                        ShareRingSegment(
                                          label: 'AC',
                                          value: 70,
                                          color: ac,
                                        ),
                                        ShareRingSegment(
                                          label: 'DC',
                                          value: 30,
                                          color: dc,
                                        ),
                                      ],
                                      centerValue: '70',
                                      centerLabel: 'AC',
                                    );
                                    final legend = Column(
                                      children: [
                                        ShareRingLegendRow(
                                          color: ac,
                                          label: 'AC',
                                          share: '70%',
                                        ),
                                        ShareRingLegendRow(
                                          color: dc,
                                          label: 'DC',
                                          share: '30%',
                                        ),
                                      ],
                                    );
                                    return width == 320
                                        ? Column(children: [ring, legend])
                                        : Row(
                                            children: [
                                              ring,
                                              const SizedBox(width: 12),
                                              Expanded(child: legend),
                                            ],
                                          );
                                  },
                                ),
                              ],
                            ),
                          ),
                          for (final style in [
                            ChartSeriesStyle.bars,
                            ChartSeriesStyle.line,
                          ]) ...[
                            const SizedBox(height: 12),
                            MileafModuleCard(
                              child: TimeSeriesChart(
                                title: '每日里程',
                                unit: 'km',
                                height: 92,
                                hue: MileafHue.sky,
                                showYAxis: true,
                                times: [
                                  for (var i = 1; i <= 7; i++)
                                    DateTime(2026, 3, i),
                                ],
                                series: [
                                  ChartSeries(
                                    label: '里程',
                                    values: values,
                                    style: style,
                                  ),
                                  const ChartSeries(
                                    label: '同期',
                                    values: [32, 22, null, null, 14, 8, 10],
                                    style: ChartSeriesStyle.reference,
                                  ),
                                ],
                                semanticsLabel: '每日里程图表',
                                readout: (i) => '${values[i] ?? '—'} km',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final boundary = find.byKey(key);
        if (output.isNotEmpty) {
          await saveRenderPng(
            tester,
            boundary,
            '$output/${brightness.name}-$width.png',
          );
        }
        final p = await capturePixels(tester, boundary, pixelRatio: 2);
        Color sample(Finder f, double x, double y) {
          final center = tester.getCenter(f) - tester.getTopLeft(boundary);
          return p.at(
            ((center.dx + x) * 2).round(),
            ((center.dy + y) * 2).round(),
          );
        }

        final ring = find.byType(BatteryArc).last;
        final arc = sample(ring, 40, 0), track = sample(ring, -40, 0);
        final focus = c.focusCard(mint);
        expect(arc, focus.heroAccent);
        expect(contrastRatio(arc, track), greaterThanOrEqualTo(3));
        final expected = compositeOver(
          focus.text,
          c.isDark ? .20 : .16,
          focus.fill,
        );
        expect(track, expected);
        final share = find.byType(MileafShareRing);
        expect(sample(share, 46, 0), ac);
        expect(sample(share, -46, 0), dc);
        final bar = find.descendant(
          of: find.byType(SocIntervalBar),
          matching: find.byType(Stack),
        );
        expect(sample(bar, 0, 0), ac);
        expect(
          sample(bar, -tester.getSize(bar).width * .43, 0),
          c.segmentTrack,
        );
        expect(p.count(MileafHue.sky.solid(c)), greaterThan(100));
        expect(p.count(c.reference), greaterThan(10));
        if (output.isNotEmpty) {
          debugPrint(
            '$brightness track $track arc ${contrastRatio(arc, track)} soc ${contrastRatio(ac, c.segmentTrack)} pair ${contrastRatio(ac, dc)}',
          );
        }
      }
    });
  }
}
