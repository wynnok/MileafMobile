// P07 / Prism S12.4 行程地图页底部摘要浮层：结构守卫 + opt-in 渲染入口。
// 未设置 MILEAF_RENDER_OUTPUT / MILEAF_RENDER_FONT 时只跑断言不出图。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/main.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/map/drive_map_page.dart';
import 'package:mileaf/src/map/map_consent.dart';
import 'package:mileaf/src/map/map_panel.dart';
import 'package:mileaf/src/workspace.dart';

import 'support/fake_map_platform.dart';
import 'support/map_key_fixture.dart';
import 'support/render_fonts.dart';
import 'support/render_png.dart';
import 'support/session_store.dart';
import 'support/test_trust_store.dart' show MemoryTrustStore;
import 'support/vehicle_preferences.dart';

const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
const fontPath = String.fromEnvironment('MILEAF_RENDER_FONT');

/// 长地名：浮层必须省略而不是裁切或撑破卡片。
const longPlace = '张江人工智能岛地下停车场东出入口访客车辆专用通道';

http.Response _json(String body) => http.Response(
  body,
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _fixture(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync())
        as Map<String, dynamic>;

Map<String, dynamic> _driveDetail() {
  final body = Map<String, dynamic>.from(_fixture('drive-detail'));
  body['start'] = {
    ...(body['start'] as Map<String, dynamic>),
    'display_name': '家里车位',
  };
  body['end'] = {
    ...(body['end'] as Map<String, dynamic>),
    'display_name': longPlace,
  };
  return body;
}

/// 打开行程详情并进入全屏地图页（假底图平台走到 ready，浮层才渲染）。
Future<FakeMapPlatform> _openMap(
  WidgetTester tester, {
  required GlobalKey boundary,
  Brightness brightness = Brightness.light,
  double width = 390,
  double scale = 1,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
  tester.view.padding = tester.view.viewPadding;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewPadding();
    tester.view.resetPadding();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
  });

  final keys = await configuredMapKeys();
  addTearDown(keys.dispose);
  final consent = MapConsentController();
  await consent.grant();
  final platform = FakeMapPlatform();
  final store = MemorySessionStore()
    ..value = jsonEncode({
      'site': 'https://example.com/prefix',
      'token': 'test',
      'expires_at': '2099-01-01T00:00:00Z',
    });

  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MileafApp(
        client: MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/vehicles')) {
            return _json(
              File('test/fixtures/vehicles.json').readAsStringSync(),
            );
          }
          if (path.endsWith('/stats')) {
            return _json(
              File('test/fixtures/driving-stats.json').readAsStringSync(),
            );
          }
          if (path.endsWith('/summary')) {
            return _json(File('test/fixtures/summary.json').readAsStringSync());
          }
          if (path.endsWith('/1/drives')) {
            return _json(
              jsonEncode({
                'items': [_driveDetail()],
                'next_cursor': null,
              }),
            );
          }
          if (path.endsWith('/series')) {
            return _json(jsonEncode(_fixture('drive-series')));
          }
          return _json(jsonEncode(_driveDetail()));
        }),
        sessionStore: store,
        mapConsent: consent,
        mapKeys: keys,
        mapPlatform: platform,
        trustStore: MemoryTrustStore(),
        vehiclePreferences: MemoryVehiclePreferences(),
        now: () => DateTime.utc(2026, 3, 30, 12),
        calendar: () async => CalendarContext('Asia/Shanghai'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('行程').last);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('drive-1')),
    180,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('drive-1')));
  await tester.pumpAndSettle();
  platform.completeLoad('GS(test)');
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.byTooltip('查看完整地图').hitTestable(),
    180,
    scrollable: find
        .descendant(
          of: find.byType(RefreshIndicator),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.tap(find.byTooltip('查看完整地图'));
  await tester.pumpAndSettle();
  // 详情页（离屏）还留着一张地图卡，它与地图页共用同一个假平台；
  // 假平台的回调只保留最后一次 build 的注册，所以先让地图页的 MapPanel
  // 重新 build（抢回回调），再上报加载完成，地图才会离开 loading。
  final mapPanel = find.descendant(
    of: find.byType(DriveMapPage),
    matching: find.byType(MapPanel),
  );
  mapPanel.evaluate().single.markNeedsBuild();
  await tester.pump();
  platform.completeLoad('GS(test)');
  await tester.pump();
  return platform;
}

void main() {
  setUpAll(() async {
    if (fontPath.isNotEmpty) await loadRenderFonts(cjkFontPath: fontPath);
  });

  testWidgets('S12.4 地图页浮层：里程/时长/起终点贴底且让出安全区', (tester) async {
    final boundary = GlobalKey();
    final platform = await _openMap(tester, boundary: boundary);
    final events = <String>[];
    platform.controller!.attach(
      fit: () => events.add('fit'),
      zoomIn: () => events.add('in'),
      zoomOut: () => events.add('out'),
    );
    for (final label in ['适配轨迹', '放大地图', '缩小地图']) {
      final control = find.byTooltip(label).hitTestable();
      expect(control, findsOneWidget, reason: label);
      await tester.tap(control);
      await tester.pumpAndSettle();
    }
    expect(events, ['fit', 'in', 'out']);

    expect(find.text('行程地图'), findsOneWidget);
    expect(find.byType(MapPanel), findsOneWidget);
    // 地图页自身的 MapPanel 必须离开 loading（详情页下面那张卡不在本断言范围）。
    expect(
      find.descendant(
        of: find.byType(DriveMapPage),
        matching: find.text('正在加载底图'),
      ),
      findsNothing,
    );
    final overlay = find.byType(MileafModuleCard);
    expect(overlay, findsOneWidget);
    final rect = tester.getRect(overlay);
    // 390 宽：左右各让出页边 16；底部让出 24 安全区 + 16 间距。
    expect(rect.left, 16);
    expect(rect.right, 390 - 16);
    expect(rect.bottom, lessThanOrEqualTo(844 - 24 - 16 + 0.01));
    expect(rect.bottom, greaterThan(844 - 24 - 16 - 1));

    // 三部分：里程（最大读数）+ 时长 + 起终点，均取摘要卡语义。
    expect(find.bySemanticsLabel('距离 20.0 km'), findsOneWidget);
    expect(find.bySemanticsLabel('时长 120 分钟'), findsOneWidget);
    expect(find.bySemanticsLabel('起点 家里车位'), findsOneWidget);
    expect(find.bySemanticsLabel('终点 $longPlace'), findsOneWidget);
    expect(find.text('里程'), findsOneWidget);
    expect(find.text('时长'), findsOneWidget);

    // 长地名只省略一行，不换行撑高、不裁切。
    final place = tester.widget<Text>(find.text(longPlace));
    expect(place.maxLines, 1);
    expect(place.overflow, TextOverflow.ellipsis);
    expect(rect.height, lessThan(240));
    expect(tester.takeException(), isNull);

    if (output.isNotEmpty) {
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/prism-p07-map-overlay-light-390.png',
      );
    }

    platform.fail();
    await tester.pumpAndSettle();
    expect(find.text('重试底图').hitTestable(), findsOneWidget);
    if (output.isNotEmpty) {
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/retry-light.png',
      );
    }
    await tester.tap(find.text('重试底图'));
    await tester.pumpAndSettle();
    expect(find.text('正在加载底图'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byTooltip('查看完整地图').hitTestable(), findsOneWidget);
  });

  testWidgets('S12.4 地图页浮层：深色 390 与 200% 字 320 不溢出', (tester) async {
    final boundary = GlobalKey();
    await _openMap(tester, boundary: boundary, brightness: Brightness.dark);
    expect(tester.takeException(), isNull);
    if (output.isNotEmpty) {
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/prism-p07-map-overlay-dark-390.png',
      );
    }

    final narrow = GlobalKey();
    await _openMap(
      tester,
      boundary: narrow,
      brightness: Brightness.dark,
      width: 320,
      scale: 2,
    );
    final overlay = tester.getRect(find.byType(MileafModuleCard));
    expect(find.byTooltip('缩小地图').hitTestable(), findsOneWidget);
    expect(
      tester.getRect(find.byTooltip('缩小地图')).bottom,
      lessThan(tester.getRect(find.textContaining('GS(test)')).top),
    );
    expect(
      tester.getRect(find.textContaining('GS(test)')).bottom,
      lessThan(overlay.top),
    );
    // 320 窄屏 + 200% 字：卡宽仍等于视口减两倍页边，整卡留在屏内。
    expect(overlay.left, 16);
    expect(overlay.right, 320 - 16);
    expect(overlay.top, greaterThan(0));
    expect(overlay.bottom, lessThanOrEqualTo(844 - 24 - 16 + 0.01));
    // 浮层不许吃掉整张地图：至少留出 200 的可读区域。
    expect(overlay.top, greaterThan(24 + 200));
    expect(tester.takeException(), isNull);
    if (output.isNotEmpty) {
      await saveRenderPng(
        tester,
        find.byKey(narrow),
        '$output/prism-p07-map-overlay-dark-320-200.png',
      );
    }
  });
}
