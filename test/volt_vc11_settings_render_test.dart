import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/main.dart';
import 'package:mileaf/src/appearance.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/design/display_preferences.dart';
import 'package:mileaf/src/design/icons.dart';
import 'package:mileaf/src/design/semantic.dart';
import 'package:mileaf/src/design/theme.dart';
import 'package:mileaf/src/design/tokens.dart';
import 'package:mileaf/src/map/map_key.dart';
import 'package:mileaf/src/session.dart';
import 'package:mileaf/src/workspace.dart';

import 'support/map_key_fixture.dart';
import 'support/fake_map_platform.dart';
import 'support/render_fonts.dart';
import 'support/render_png.dart';
import 'support/session_store.dart';
import 'support/shell_harness.dart' show shellClient;
import 'support/test_trust_store.dart' show MemoryTrustStore;
import 'support/vehicle_preferences.dart';

const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
const fontPath = String.fromEnvironment('MILEAF_RENDER_FONT');

class _AppearanceStore implements AppearancePreferenceStore {
  _AppearanceStore(this.value);
  String? value;
  bool failWrites = false;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String? next) async {
    if (failWrites) throw StateError('synthetic write failure');
    value = next;
  }
}

MemorySessionStore _savedSession() => MemorySessionStore()
  ..value = jsonEncode({
    'site': 'https://example.com/prefix',
    'token': 'synthetic-token',
    'expires_at': '2099-01-01T00:00:00Z',
  });

MemorySessionStore _siteOnly() =>
    MemorySessionStore()
      ..value = jsonEncode({'site': 'https://example.com/prefix'});

Future<AppearanceController> _appearance(
  Brightness brightness, {
  bool failWrites = false,
}) async {
  final store = _AppearanceStore(brightness.name)..failWrites = failWrites;
  final controller = AppearanceController(store);
  await controller.restore();
  return controller;
}

Future<MapKeyController> _keys({
  String? value,
  bool failRead = false,
  bool pendingRestart = false,
}) async {
  final store = TestKeyStore()
    ..value = value
    ..failRead = failRead;
  final controller = MapKeyController(store);
  await controller.restore();
  if (pendingRestart) {
    controller.keyForMap();
    await controller.save('b' * 32);
  }
  return controller;
}

void _configureView(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
  double keyboard = 0,
  bool reduceMotion = false,
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: reduceMotion);
}

void _resetView(WidgetTester tester) {
  tester.view.resetPhysicalSize();
  tester.view.resetDevicePixelRatio();
  tester.view.resetViewInsets();
  tester.platformDispatcher.clearTextScaleFactorTestValue();
  tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue();
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundary,
  String name, {
  bool settle = true,
}) => saveRenderPng(
  tester,
  find.byKey(boundary),
  '$output/$name',
  settle: settle,
);

Future<GlobalKey> _pumpApp(
  WidgetTester tester, {
  required http.Client client,
  required SessionStore sessionStore,
  required AppearanceController appearance,
  required MapKeyController keys,
  Size size = const Size(390, 844),
  double textScale = 1,
  double keyboard = 0,
  bool reduceMotion = false,
  bool reduceTransparency = false,
  DateTime Function()? now,
}) async {
  _configureView(
    tester,
    size: size,
    textScale: textScale,
    keyboard: keyboard,
    reduceMotion: reduceMotion,
  );
  final boundary = GlobalKey();
  final display = DisplayPreferencesController(
    platform: DisplayPreferencesPlatform.other,
  )..updateFromPlatform(reduceTransparency);
  addTearDown(display.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MileafApp(
        client: client,
        sessionStore: sessionStore,
        appearance: appearance,
        mapKeys: keys,
        mapPlatform: FakeMapPlatform(),
        displayPreferences: display,
        trustStore: MemoryTrustStore(),
        vehiclePreferences: MemoryVehiclePreferences(),
        now: now ?? () => DateTime.utc(2026, 12, 17, 12),
        calendar: () async => CalendarContext('Asia/Shanghai'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return boundary;
}

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.byTooltip('设置'));
  await tester.pumpAndSettle();
}

Future<void> _tapSetting(WidgetTester tester, String label) async {
  final target = find.text(label);
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 160);
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    if (output.isEmpty) return;
    await loadRenderFonts(cjkFontPath: fontPath);
  });

  testWidgets('VC-11 设置首页与外观弹层', (tester) async {
    for (final brightness in Brightness.values) {
      final client = shellClient();

      var appearance = await _appearance(brightness);
      var keys = await _keys();
      var boundary = await _pumpApp(
        tester,
        client: client,
        sessionStore: _savedSession(),
        appearance: appearance,
        keys: keys,
      );
      await _openSettings(tester);
      await _capture(tester, boundary, 'pages/settings-${brightness.name}.png');
      await tester.tap(find.text('外观'));
      await tester.pumpAndSettle();
      await _capture(
        tester,
        boundary,
        'sheets/appearance-${brightness.name}.png',
      );
      await tester.pumpWidget(const SizedBox());
      appearance.dispose();
      keys.dispose();
      _resetView(tester);

      appearance = await _appearance(brightness);
      keys = await _keys();
      boundary = await _pumpApp(
        tester,
        client: client,
        sessionStore: _savedSession(),
        appearance: appearance,
        keys: keys,
        size: const Size(320, 844),
        textScale: 2,
      );
      await _openSettings(tester);
      await _capture(
        tester,
        boundary,
        'large/settings-top-${brightness.name}.png',
      );
      await tester.scrollUntilVisible(find.text('服务信息'), 160);
      await tester.pumpAndSettle();
      await _capture(
        tester,
        boundary,
        'large/settings-bottom-${brightness.name}.png',
      );
      await tester.pumpWidget(const SizedBox());
      appearance.dispose();
      keys.dispose();
      _resetView(tester);

      appearance = await _appearance(brightness);
      keys = await _keys();
      boundary = await _pumpApp(
        tester,
        client: client,
        sessionStore: _savedSession(),
        appearance: appearance,
        keys: keys,
        size: const Size(700, 900),
      );
      await _openSettings(tester);
      await _capture(tester, boundary, 'wide/settings-${brightness.name}.png');
      await tester.pumpWidget(const SizedBox());
      appearance.dispose();
      keys.dispose();
      _resetView(tester);

      appearance = await _appearance(brightness, failWrites: true);
      keys = await _keys();
      boundary = await _pumpApp(
        tester,
        client: client,
        sessionStore: _savedSession(),
        appearance: appearance,
        keys: keys,
      );
      await _openSettings(tester);
      await tester.tap(find.text('外观'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(MileafSheetFrame),
          matching: find.text('浅色'),
        ),
      );
      await tester.pumpAndSettle();
      await _capture(
        tester,
        boundary,
        'sheets/appearance-error-${brightness.name}.png',
      );
      await tester.pumpWidget(const SizedBox());
      appearance.dispose();
      keys.dispose();
      _resetView(tester);
    }
  }, skip: output.isEmpty);

  testWidgets('VC-11 地图设置、警告与清除弹层', (tester) async {
    for (final brightness in Brightness.values) {
      final client = shellClient();

      var appearance = await _appearance(brightness);
      var keys = await _keys(value: 'a' * 32);
      var boundary = await _pumpApp(
        tester,
        client: client,
        sessionStore: _savedSession(),
        appearance: appearance,
        keys: keys,
      );
      await _openSettings(tester);
      await _tapSetting(tester, '地图');
      await _capture(
        tester,
        boundary,
        'pages/map-saved-${brightness.name}.png',
      );
      await tester.scrollUntilVisible(
        find.text('数据使用说明'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('数据使用说明'));
      await tester.pumpAndSettle();
      if (find.text('隐私政策链接').evaluate().isNotEmpty) {
        await tester.ensureVisible(find.text('隐私政策链接'));
        await tester.pumpAndSettle();
      }
      await _capture(
        tester,
        boundary,
        'pages/map-privacy-${brightness.name}.png',
      );
      await tester.ensureVisible(find.text('清除已保存的 Key'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('清除已保存的 Key'));
      await tester.pumpAndSettle();
      await _capture(
        tester,
        boundary,
        'sheets/clear-key-${brightness.name}.png',
      );
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      appearance.dispose();
      keys.dispose();
      _resetView(tester);

      appearance = await _appearance(brightness);
      keys = await _keys(value: 'a' * 32, pendingRestart: true);
      boundary = await _pumpApp(
        tester,
        client: client,
        sessionStore: _savedSession(),
        appearance: appearance,
        keys: keys,
      );
      await _openSettings(tester);
      await _tapSetting(tester, '地图');
      await _capture(
        tester,
        boundary,
        'pages/map-warning-${brightness.name}.png',
      );
      await tester.pumpWidget(const SizedBox());
      appearance.dispose();
      keys.dispose();
      _resetView(tester);

      appearance = await _appearance(brightness);
      keys = await _keys(failRead: true);
      boundary = await _pumpApp(
        tester,
        client: client,
        sessionStore: _savedSession(),
        appearance: appearance,
        keys: keys,
      );
      await _openSettings(tester);
      await _tapSetting(tester, '地图');
      await _capture(
        tester,
        boundary,
        'pages/map-failed-${brightness.name}.png',
      );
      await tester.pumpWidget(const SizedBox());
      appearance.dispose();
      keys.dispose();
      _resetView(tester);
    }
  }, skip: output.isEmpty);

  testWidgets('VC-11 站点连接与键盘编辑态', (tester) async {
    for (final brightness in Brightness.values) {
      final client = shellClient();

      var appearance = await _appearance(brightness);
      var keys = await _keys();
      var boundary = await _pumpApp(
        tester,
        client: client,
        sessionStore: _savedSession(),
        appearance: appearance,
        keys: keys,
      );
      await _openSettings(tester);
      await _tapSetting(tester, '站点连接');
      await _capture(
        tester,
        boundary,
        'pages/connection-manage-${brightness.name}.png',
      );
      await tester.ensureVisible(find.text('更换连接'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('更换连接'));
      await tester.pumpAndSettle();
      await _capture(
        tester,
        boundary,
        'pages/connection-manage-edit-${brightness.name}.png',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '服务根地址'),
        'http://private.example:8080/prefix',
      );
      await tester.pumpAndSettle();
      await _capture(
        tester,
        boundary,
        'pages/connection-manage-http-${brightness.name}.png',
      );
      await tester.pumpWidget(const SizedBox());
      appearance.dispose();
      keys.dispose();
      _resetView(tester);

      appearance = await _appearance(brightness);
      keys = await _keys();
      boundary = await _pumpApp(
        tester,
        client: client,
        sessionStore: _savedSession(),
        appearance: appearance,
        keys: keys,
        size: const Size(320, 568),
        textScale: 2,
      );
      await _openSettings(tester);
      await _tapSetting(tester, '站点连接');
      await tester.ensureVisible(find.text('更换连接'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('更换连接'));
      await tester.pumpAndSettle();
      final password = find.widgetWithText(TextFormField, '站点访问口令');
      await tester.ensureVisible(password);
      await tester.tap(password);
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('验证并替换连接'));
      await tester.pumpAndSettle();
      await _capture(
        tester,
        boundary,
        'keyboard/connection-manage-${brightness.name}.png',
      );
      await tester.pumpWidget(const SizedBox());
      appearance.dispose();
      keys.dispose();
      _resetView(tester);
    }
  }, skip: output.isEmpty);

  testWidgets('VC-11 连接、登录、初始化与会话失效', (tester) async {
    for (final brightness in Brightness.values) {
      Future<GlobalKey> entry(
        http.Client client,
        SessionStore store,
        AppearanceController appearance,
        MapKeyController keys, {
        Size size = const Size(390, 844),
        double textScale = 1,
      }) async {
        return _pumpApp(
          tester,
          client: client,
          sessionStore: store,
          appearance: appearance,
          keys: keys,
          size: size,
          textScale: textScale,
        );
      }

      Future<void> cleanup(
        AppearanceController appearance,
        MapKeyController keys,
      ) async {
        await tester.pumpWidget(const SizedBox());
        appearance.dispose();
        keys.dispose();
        _resetView(tester);
      }

      var appearance = await _appearance(brightness);
      var keys = await _keys();
      var boundary = await entry(
        MockClient((_) async => http.Response('{}', 404)),
        MemorySessionStore(),
        appearance,
        keys,
      );
      await _capture(
        tester,
        boundary,
        'pages/connection-${brightness.name}.png',
      );
      await cleanup(appearance, keys);

      appearance = await _appearance(brightness);
      keys = await _keys();
      boundary = await entry(
        MockClient((request) async {
          if (request.url.path.endsWith('/health')) {
            return http.Response(
              '{"error":{"code":"upstream_timeout","message":"synthetic"}}',
              503,
            );
          }
          return http.Response('{}', 404);
        }),
        MemorySessionStore(),
        appearance,
        keys,
      );
      await tester.enterText(
        find.byType(TextFormField),
        'https://example.com/prefix',
      );
      await tester.tap(find.text('检查连接'));
      await tester.pumpAndSettle();
      await _capture(
        tester,
        boundary,
        'pages/connection-error-${brightness.name}.png',
      );
      await cleanup(appearance, keys);

      appearance = await _appearance(brightness);
      keys = await _keys();
      boundary = await entry(
        MockClient((request) async {
          if (request.url.path.endsWith('/health')) {
            return http.Response('{"status":"ok","version":"0.1"}', 200);
          }
          return http.Response('{}', 404);
        }),
        MemorySessionStore(),
        appearance,
        keys,
      );
      await tester.enterText(
        find.byType(TextFormField),
        'https://example.com/prefix',
      );
      await tester.tap(find.text('检查连接'));
      await tester.pumpAndSettle();
      await _capture(
        tester,
        boundary,
        'pages/connection-success-${brightness.name}.png',
      );
      await cleanup(appearance, keys);

      appearance = await _appearance(brightness);
      keys = await _keys();
      boundary = await entry(
        MockClient((_) async => http.Response('{}', 404)),
        _siteOnly(),
        appearance,
        keys,
      );
      await _capture(tester, boundary, 'pages/login-${brightness.name}.png');
      await cleanup(appearance, keys);

      appearance = await _appearance(brightness);
      keys = await _keys();
      boundary = await entry(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/login')) {
            return http.Response(
              '{"error":{"code":"unauthorized","message":"synthetic"}}',
              401,
            );
          }
          return http.Response('{}', 404);
        }),
        _siteOnly(),
        appearance,
        keys,
      );
      await tester.enterText(find.byType(TextFormField), 'synthetic-password');
      await tester.tap(find.text('登录'));
      await tester.pumpAndSettle();
      await _capture(
        tester,
        boundary,
        'pages/login-error-${brightness.name}.png',
      );
      await cleanup(appearance, keys);

      appearance = await _appearance(brightness);
      keys = await _keys();
      boundary = await entry(
        MockClient((request) async {
          if (request.url.path.endsWith('/vehicles')) {
            return http.Response('unauthorized', 401);
          }
          return http.Response('[]', 200);
        }),
        _savedSession(),
        appearance,
        keys,
      );
      await _capture(
        tester,
        boundary,
        'pages/login-expired-${brightness.name}.png',
      );
      await cleanup(appearance, keys);

      appearance = await _appearance(brightness);
      keys = await _keys();
      boundary = await entry(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/setup')) {
            return http.Response('{"error":{"code":"internal_error"}}', 500);
          }
          return http.Response('{}', 404);
        }),
        _siteOnly(),
        appearance,
        keys,
      );
      await tester.tap(find.text('首次设置站点口令'));
      await tester.pumpAndSettle();
      await _capture(tester, boundary, 'pages/setup-${brightness.name}.png');
      await tester.enterText(
        find.widgetWithText(TextFormField, '新站点口令'),
        'synthetic-password',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '再次输入口令'),
        'synthetic-password',
      );
      await tester.tap(find.text('设置口令并登录'));
      await tester.pumpAndSettle();
      await _capture(
        tester,
        boundary,
        'pages/setup-error-${brightness.name}.png',
      );
      await cleanup(appearance, keys);

      appearance = await _appearance(brightness);
      keys = await _keys();
      boundary = await entry(
        MockClient((_) async => http.Response('{}', 404)),
        _siteOnly(),
        appearance,
        keys,
        size: const Size(320, 568),
        textScale: 2,
      );
      await tester.tap(find.text('首次设置站点口令'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.widgetWithText(TextFormField, '新站点口令'));
      await tester.tap(find.widgetWithText(TextFormField, '新站点口令'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await _capture(tester, boundary, 'keyboard/setup-${brightness.name}.png');
      await tester.ensureVisible(find.text('设置口令并登录'));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('设置口令并登录')).bottom,
        lessThanOrEqualTo(268),
      );
      await _capture(
        tester,
        boundary,
        'keyboard/setup-action-${brightness.name}.png',
      );
      await cleanup(appearance, keys);

      appearance = await _appearance(brightness);
      keys = await _keys();
      boundary = await entry(
        MockClient((_) async => http.Response('{}', 404)),
        _siteOnly(),
        appearance,
        keys,
        size: const Size(320, 568),
        textScale: 2,
      );
      await tester.tap(find.byType(TextFormField));
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('登录'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('登录')).bottom, lessThanOrEqualTo(268));
      await _capture(tester, boundary, 'keyboard/login-${brightness.name}.png');
      await cleanup(appearance, keys);
    }
  }, skip: output.isEmpty);

  testWidgets('VC-11 车辆会话加载、空与错态', (tester) async {
    for (final brightness in Brightness.values) {
      final pending = Completer<http.Response>();
      var appearance = await _appearance(brightness);
      var keys = await _keys();
      var boundary = await _pumpApp(
        tester,
        client: MockClient((request) {
          if (request.url.path.endsWith('/vehicles')) return pending.future;
          return Future.value(http.Response('{}', 404));
        }),
        sessionStore: _savedSession(),
        appearance: appearance,
        keys: keys,
      );
      await _capture(
        tester,
        boundary,
        'states/vehicle-loading-${brightness.name}.png',
      );
      pending.complete(http.Response('[]', 200));
      await tester.pumpAndSettle();
      await _capture(
        tester,
        boundary,
        'pages/vehicles-empty-${brightness.name}.png',
      );
      await tester.pumpWidget(const SizedBox());
      appearance.dispose();
      keys.dispose();
      _resetView(tester);

      appearance = await _appearance(brightness);
      keys = await _keys();
      boundary = await _pumpApp(
        tester,
        client: MockClient((request) async {
          if (request.url.path.endsWith('/vehicles')) {
            return http.Response(
              '{"error":{"code":"database_unavailable","message":"synthetic"}}',
              503,
            );
          }
          return http.Response('{}', 404);
        }),
        sessionStore: _savedSession(),
        appearance: appearance,
        keys: keys,
      );
      await _capture(
        tester,
        boundary,
        'pages/vehicles-error-${brightness.name}.png',
      );
      await tester.pumpWidget(const SizedBox());
      appearance.dispose();
      keys.dispose();
      _resetView(tester);
    }
  }, skip: output.isEmpty);

  testWidgets('VC-11 共用状态组件板', (tester) async {
    for (final brightness in Brightness.values) {
      _configureView(tester, size: const Size(390, 1100));
      final boundary = GlobalKey();
      final colors = brightness == Brightness.dark
          ? const MileafColors.dark()
          : const MileafColors.light();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: mileafTheme(brightness),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(MileafSpace.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '状态组件板',
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: MileafSpace.s12),
                    const MileafModuleCard(
                      child: StateView(
                        kind: StateViewKind.loading,
                        compact: true,
                        title: '正在读取站点车辆',
                      ),
                    ),
                    const SizedBox(height: MileafSpace.s12),
                    MileafModuleCard(
                      child: StateView(
                        kind: StateViewKind.empty,
                        compact: true,
                        title: '此站点暂无车辆',
                        message: '请检查 TeslaMate 的车辆记录后刷新',
                        actionLabel: '重试',
                        onAction: () {},
                      ),
                    ),
                    const SizedBox(height: MileafSpace.s12),
                    MileafModuleCard(
                      child: StateView(
                        kind: StateViewKind.error,
                        compact: true,
                        title: '数据读取失败',
                        message: '请检查网络与站点连接后重试',
                        actionLabel: '重试',
                        onAction: () {},
                      ),
                    ),
                    const SizedBox(height: MileafSpace.s16),
                    InlineBanner(
                      tone: BannerTone.warning,
                      message: '部分数据暂不可用，已保留上次快照',
                      statusLine: '数据截至 10:02',
                      actionLabel: '重试',
                      onAction: () {},
                    ),
                    InlineBanner(
                      tone: BannerTone.error,
                      message: '没能读取站点数据',
                      actionLabel: '重试',
                      onAction: () {},
                    ),
                    InlineBanner(
                      tone: BannerTone.warning,
                      icon: MileafIconName.offline,
                      message: '网络不可用，显示的是缓存数据',
                      actionLabel: '重试',
                      onAction: () {},
                    ),
                    Wrap(
                      spacing: MileafSpace.s12,
                      runSpacing: MileafSpace.s12,
                      children: [
                        const MileafButton(label: '不可用', onPressed: null),
                        MileafButton(
                          label: '重试',
                          icon: MileafActionIcon.retry,
                          onPressed: () {},
                        ),
                        const MileafButton(
                          label: '次要操作',
                          kind: MileafButtonKind.secondary,
                          onPressed: null,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _capture(tester, boundary, 'states/board-${brightness.name}.png');
      await tester.pumpWidget(const SizedBox());
      _resetView(tester);
    }
  }, skip: output.isEmpty);

  testWidgets('VC-11 减少动态与减少透明度检查态', (tester) async {
    for (final brightness in Brightness.values) {
      final pending = Completer<http.Response>();
      final appearance = await _appearance(brightness);
      final keys = await _keys();
      final boundary = await _pumpApp(
        tester,
        client: MockClient((request) {
          if (request.url.path.endsWith('/health')) return pending.future;
          return Future.value(http.Response('{}', 404));
        }),
        sessionStore: MemorySessionStore(),
        appearance: appearance,
        keys: keys,
        reduceMotion: true,
        reduceTransparency: true,
      );
      await tester.enterText(
        find.byType(TextFormField),
        'https://example.com/prefix',
      );
      await tester.tap(find.text('检查连接'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await _capture(
        tester,
        boundary,
        'states/reduced-motion-checking-${brightness.name}.png',
        settle: false,
      );
      pending.complete(http.Response('', 503));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      appearance.dispose();
      keys.dispose();
      _resetView(tester);
    }
  }, skip: output.isEmpty);
}
