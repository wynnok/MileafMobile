// VC-08 地图状态渲染入口。未设置 MILEAF_RENDER_OUTPUT 时整组跳过。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/design/theme.dart';
import 'package:mileaf/src/design/tokens.dart';
import 'package:mileaf/src/map/drive_map_page.dart';
import 'package:mileaf/src/map/map_consent.dart';
import 'package:mileaf/src/map/map_panel.dart';
import 'package:mileaf/src/map/map_scene.dart';
import 'package:mileaf/src/map/sketch_platform.dart';

import 'support/fake_map_platform.dart';
import 'support/render_fonts.dart';
import 'support/render_png.dart';

const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
const fontPath = String.fromEnvironment('MILEAF_RENDER_FONT');

MapScene _scene({bool empty = false}) => driveScene(
  coordinates: empty
      ? const []
      : const [
          MapCoordinate(31.230, 121.470),
          MapCoordinate(31.231, 121.471),
          MapCoordinate(null, null),
          MapCoordinate(31.233, 121.473),
        ],
  start: empty ? null : const MapCoordinate(31.230, 121.470),
  end: empty ? null : const MapCoordinate(31.233, 121.473),
  selected: empty ? null : const MapCoordinate(31.231, 121.471),
  selectedLabel: '选中',
  brightness: Brightness.light,
  interactive: false,
);

void _setView(
  WidgetTester tester,
  Brightness brightness, {
  double height = 844,
}) {
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 16);
  tester.view.padding = tester.view.viewPadding;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewPadding();
    tester.view.resetPadding();
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
  });
}

Future<void> _pumpCard(
  WidgetTester tester, {
  required GlobalKey boundary,
  required Brightness brightness,
  required bool ready,
}) async {
  _setView(tester, brightness, height: 400);
  final consent = MapConsentController();
  final fake = FakeMapPlatform();
  if (ready) await consent.grant('高德地图');
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: mileafTheme(brightness),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(MileafSpace.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 360,
                  child: MapPanel(
                    scene: _scene(),
                    consent: consent,
                    platform: fake,
                    height: MapPanel.detailHeight,
                    borderRadius: BorderRadius.circular(MileafRadius.card),
                    onExpand: () {},
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (ready) {
    fake.completeLoad('GS(test)');
    await tester.pumpAndSettle();
  }
}

Future<void> _pumpFullMap(
  WidgetTester tester, {
  required GlobalKey boundary,
  required Brightness brightness,
  required String state,
}) async {
  _setView(tester, brightness);
  final consent = MapConsentController();
  final fake = FakeMapPlatform();
  if (state == 'failure') {
    await consent.grant('高德地图');
  } else if (state == 'sketch') {
    await consent.grant('路线示意');
  }
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: mileafTheme(brightness),
        home: DriveMapPage(
          scene: _scene(empty: state == 'empty'),
          consent: consent,
          platform: state == 'sketch' ? const SketchPlatform() : fake,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (state == 'failure') {
    fake.fail();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('地图暂不可用'));
    await tester.pumpAndSettle();
  } else if (state == 'consent') {
    await tester.ensureVisible(find.text('底图未启用，显示路线示意'));
    await tester.pumpAndSettle();
  }
}

void main() {
  setUpAll(() async {
    if (output.isNotEmpty) await loadRenderFonts(cjkFontPath: fontPath);
  });

  for (final brightness in Brightness.values) {
    testWidgets('VC-08 地图卡已加载 ${brightness.name}', (tester) async {
      final boundary = GlobalKey();
      await _pumpCard(
        tester,
        boundary: boundary,
        brightness: brightness,
        ready: true,
      );
      expect(find.textContaining('GS(test)'), findsOneWidget);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/card-ready-${brightness.name}.png',
      );
    }, skip: output.isEmpty);
    testWidgets('VC-08 地图卡无底图速写 ${brightness.name}', (tester) async {
      final boundary = GlobalKey();
      await _pumpCard(
        tester,
        boundary: boundary,
        brightness: brightness,
        ready: false,
      );
      expect(find.text('底图未启用，显示路线示意'), findsOneWidget);
      expect(find.text('启用地图'), findsOneWidget);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/card-sketch-${brightness.name}.png',
      );
    }, skip: output.isEmpty);

    for (final state in ['consent', 'sketch', 'failure', 'empty']) {
      testWidgets('VC-08 全屏地图 $state ${brightness.name}', (tester) async {
        final boundary = GlobalKey();
        await _pumpFullMap(
          tester,
          boundary: boundary,
          brightness: brightness,
          state: state,
        );
        expect(tester.takeException(), isNull);
        await saveRenderPng(
          tester,
          find.byKey(boundary),
          '$output/full-$state-${brightness.name}.png',
        );
      }, skip: output.isEmpty);
    }
  }
}
