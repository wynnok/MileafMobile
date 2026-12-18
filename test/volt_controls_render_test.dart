import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/design/display_preferences.dart';
import 'package:mileaf/src/design/icons.dart';
import 'package:mileaf/src/design/layout.dart';
import 'package:mileaf/src/design/semantic.dart';
import 'package:mileaf/src/design/theme.dart';
import 'package:mileaf/src/design/tokens.dart';
import 'package:mileaf/src/design/typography.dart';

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
    testWidgets('VC-02 ${brightness.name} 组件、描边与回退', (tester) async {
      final previous = debugDisableShadows;
      debugDisableShadows = false;
      try {
        final preferences = DisplayPreferencesController(
          platform: DisplayPreferencesPlatform.other,
        );
        addTearDown(preferences.dispose);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetDevicePixelRatio();
          tester.view.resetPhysicalSize();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });
        for (final (width, scale) in [
          (390, 1),
          (320, 2),
          (560, 1),
          (700, 1),
          (844, 1),
        ]) {
          tester.view.physicalSize = Size(
            width.toDouble(),
            width == 844
                ? 390
                : scale == 2
                ? 1960
                : 810,
          );
          tester.platformDispatcher.textScaleFactorTestValue = scale.toDouble();
          final key = GlobalKey();
          await tester.pumpWidget(
            DisplayPreferencesScope(
              controller: preferences,
              child: MaterialApp(
                theme: mileafTheme(brightness),
                home: RepaintBoundary(
                  key: key,
                  child: Scaffold(
                    body: SingleChildScrollView(child: _board(scale == 2)),
                  ),
                ),
              ),
            ),
          );
          final path = '$output/${brightness.name}-$width';
          await saveRenderPng(tester, find.byKey(key), '$path.png');
          if (width == 390) {
            final gesture = await tester.startGesture(
              tester.getCenter(find.text('车况详情')),
            );
            await saveRenderPng(tester, find.byKey(key), '$path-pressed.png');
            await gesture.up();
            preferences.updateFromPlatform(true);
            await saveRenderPng(tester, find.byKey(key), '$path-solid.png');
            expect(find.byType(BackdropFilter), findsNothing);
            preferences.updateFromPlatform(false);
          }
        }
      } finally {
        debugDisableShadows = previous;
      }
    }, skip: output.isEmpty);
  }
}

Widget _board(bool large) => Column(
  children: [
    MileafTopBar(
      vehicleName: large ? '白露 · 这是一辆很长名称的车' : '白露 · Model 3',
      onVehicle: () {},
      onSettings: () {},
    ),
    MileafContent(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MileafModuleCard.focused(
            hue: MileafHue.mint,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const MileafFocusPill.badge(
                      icon: MileafIconName.bolt,
                      label: '充电中  11.0 kW',
                    ),
                    MileafFocusPill.action(
                      label: '车况详情',
                      icon: MileafIconName.car,
                      onPressed: () {},
                    ),
                  ],
                ),
                const MileafNumber(
                  value: '320',
                  unit: 'km',
                  scale: MetricValueScale.range,
                ),
                _note('额定续航，非实时'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MileafPeriodRow(
            trailing: MileafIconButton(
              icon: MileafIconName.refresh,
              tooltip: '刷新',
              fill: MileafIconButtonFill.surface,
              onPressed: () {},
            ),
            children: [
              for (final s in ['本月', '近7天', '自定义'])
                StatusChip(label: s, selected: s == '本月', onTap: () {}),
            ],
          ),
          const SizedBox(height: 12),
          MileafModuleCard.focused(
            hue: MileafHue.sky,
            footer: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const MileafPeriodHeader(
                    label: '每日里程',
                    leading: MileafIconBadge(MileafIconName.route),
                  ),
                  const SizedBox(height: 12),
                  const MetricStrip(
                    children: [
                      MetricColumn(label: '行程', value: '46', unit: '趟'),
                      MetricColumn(label: '估算耗电', value: '189.4', unit: 'kWh'),
                      MetricColumn(label: '电耗', value: '158', unit: 'Wh/km'),
                    ],
                  ),
                ],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MileafPeriodHeader(
                  label: large ? '本月累计行驶里程与上月同期对比' : '本月里程',
                  range: const (text: '3月1日–30日', reading: '3月1日至30日'),
                  trailing: const MileafFocusPill.badge(label: '46 趟'),
                ),
                const SizedBox(height: 8),
                const MileafNumber(
                  value: '1,198.6',
                  unit: 'km',
                  scale: MetricValueScale.display,
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _note('较上月同期多 91.3 km'),
                    MileafFocusPill.action(
                      label: '查看对比明细',
                      icon: MileafIconName.chart,
                      onPressed: () {},
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MileafModuleCard(
            child: Column(
              children: [
                for (final stroke in [1.5, 1.75])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: large ? 80 : 44,
                          child: Text(stroke.toString()),
                        ),
                        for (final name in [
                          MileafIconName.route,
                          MileafIconName.wallet,
                          MileafIconName.clock,
                          MileafIconName.leaf,
                          MileafIconName.bolt,
                          MileafIconName.battery,
                        ])
                          Builder(
                            builder: (context) => Container(
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: MileafHue.sky.surface(context.colors),
                                borderRadius: stroke == 1.5
                                    ? MileafRadius.iconBaseAll
                                    : MileafRadius.smAll,
                              ),
                              child: MileafIcon(
                                name,
                                size: stroke == 1.5 ? 20 : 19,
                                stroke: stroke,
                                color: MileafHue.sky.solid(context.colors),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MileafButton(
            label: '保存',
            icon: MileafActionIcon.save,
            onPressed: () {},
          ),
        ],
      ),
    ),
  ],
);

Widget _note(String text) => Builder(
  builder: (context) => Text(
    text,
    style: context.type.footnote.copyWith(color: context.colors.textMuted),
  ),
);
