// S05 缺费查找的 opt-in 渲染入口：充电账目卡的缺费次数入口，以及它打开的
// 费用未记录列表。未设置 MILEAF_RENDER_OUTPUT / MILEAF_RENDER_FONT 时跳过；
// 机位覆盖 390×844 浅深 100%、390×844 深色 200%、360×800 浅色 100% 与深色 200%、
// 以及 320×800 浅色 200%（窄屏极限）。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/main.dart';
import 'package:mileaf/src/appearance.dart';
import 'package:mileaf/src/charging_page.dart';
import 'package:mileaf/src/currency.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/workspace.dart';

import 'support/c_fixture.dart' show cNow, cSite;
import 'support/c_gallery_client.dart';
import 'support/render_fonts.dart';
import 'support/render_png.dart';
import 'support/session_store.dart';
import 'support/test_trust_store.dart' show MemoryTrustStore;
import 'support/vehicle_preferences.dart';

const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
const fontPath = String.fromEnvironment('MILEAF_RENDER_FONT');

class _AppearanceStore implements AppearancePreferenceStore {
  _AppearanceStore(this.value);
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String? value) async => this.value = value;
}

class _CurrencyStore implements CurrencyPreferenceStore {
  @override
  Future<String?> read(String site) async => 'CNY';

  @override
  Future<void> write(String site, String? code) async {}
}

/// C 系列夹具的缺费变体：列表只有一条已结束记录，把它置空代表「已完成但
/// 费用未记录」；统计仍声称 9 次中 8 次有费用，于是缺费数是 1。夹具按
/// `cost_status` 过滤，保持「次数 = 列表条数」，样张不会自相矛盾。
MockClient _missingCostClient() {
  final base = cGalleryClient();
  return MockClient((request) async {
    if (request.url.path.endsWith('/meta')) {
      // 0.4.0 支持单笔表单，实际写入权限仍由服务端判定。
      final response = await base.get(request.url);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      body['version'] = '0.4.0';
      return http.Response(jsonEncode(body), 200, headers: response.headers);
    }
    if (request.url.path.endsWith('/stats') &&
        request.url.queryParameters['kind'] == 'charging') {
      final response = await base.get(request.url);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final query = request.url.queryParameters;
      body['query'] = {
        'from': query['from'],
        'to': query['to'],
        'tz': query['tz'],
        'time_basis': 'ended_at',
        'filters': {},
      };
      return http.Response(jsonEncode(body), 200, headers: response.headers);
    }
    if (request.url.path.endsWith('/charging-sessions')) {
      final response = await base.get(request.url);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final wantsKnown = request.url.queryParameters['cost_status'] == 'known';
      final items = wantsKnown
          ? <Map<String, dynamic>>[]
          : [
              for (final item in (body['items'] as List).cast<Map>())
                {
                  ...Map<String, dynamic>.from(item),
                  'started_at': '2026-10-25T22:10:00Z',
                  'ended_at': '2026-10-25T22:44:00Z',
                  'cost': null,
                  'cost_per_kwh': null,
                },
            ];
      body['items'] = items;
      body['matched_sessions'] = items.length;
      body['next_cursor'] = null;
      return http.Response(jsonEncode(body), 200, headers: response.headers);
    }
    return base.get(request.url);
  });
}

void main() {
  setUpAll(() async {
    if (fontPath.isNotEmpty) await loadRenderFonts(cjkFontPath: fontPath);
  });

  testWidgets('缺费查找图册：账目卡入口与费用未记录列表', (tester) async {
    var saved = 0;
    Future<void> scene(
      WidgetTester tester,
      GlobalKey boundary,
      String dir, {
      required Brightness brightness,
      required Size size,
      required double scale,
      required String camera,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
      tester.view.padding = tester.view.viewPadding;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      final session = MemorySessionStore()
        ..value = jsonEncode({
          'site': cSite,
          'token': 'test',
          'expires_at': '2099-01-01T00:00:00Z',
        });
      final appearance = AppearanceController(
        _AppearanceStore(brightness.name),
      );
      await appearance.restore();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MileafApp(
            client: _missingCostClient(),
            sessionStore: session,
            trustStore: MemoryTrustStore(),
            vehiclePreferences: MemoryVehiclePreferences(),
            currencyPreferences: _CurrencyStore(),
            appearance: appearance,
            now: () => cNow,
            calendar: () async => CalendarContext('Asia/Shanghai'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(MileafNavBar),
          matching: find.text('充电'),
        ),
      );
      await tester.pumpAndSettle();
      final pageScroll = find
          .descendant(
            of: find.byType(ChargingPage),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      Future<void> scrollTo(Finder target, double align) async {
        var steps = 0;
        while (target.evaluate().isEmpty && steps++ < 24) {
          await tester.drag(pageScroll, const Offset(0, -250));
          await tester.pumpAndSettle();
        }
        await Scrollable.ensureVisible(
          tester.element(target),
          alignment: align,
        );
        await tester.pumpAndSettle();
      }

      final entry = find.text('1 次费用未记录');
      await scrollTo(entry, 0.24);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$dir/充电-缺费入口-${brightness.name}-$camera.png',
      );
      saved++;
      await tester.tap(entry);
      await tester.pumpAndSettle();
      await tester.drag(pageScroll, const Offset(0, 600));
      await tester.pumpAndSettle();
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$dir/充电-缺费列表-${brightness.name}-$camera.png',
      );
      saved++;
      // 列表顶部是标题与筛选区，再向上推一点让费用行与补录动作露出底栏之上。
      final action = find.text('补录费用');
      var steps = 0;
      while (action.evaluate().isEmpty && steps++ < 12) {
        await tester.drag(pageScroll, const Offset(0, -200));
        await tester.pumpAndSettle();
      }
      expect(action, findsOneWidget);
      await Scrollable.ensureVisible(tester.element(action), alignment: 0.7);
      await tester.pumpAndSettle();
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$dir/充电-缺费记录-${brightness.name}-$camera.png',
      );
      saved++;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewPadding();
        tester.view.resetPadding();
        tester.platformDispatcher.clearPlatformBrightnessTestValue();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
    }

    final cameras = [
      (
        brightness: Brightness.light,
        size: const Size(390, 844),
        scale: 1.0,
        camera: '390x844-100',
      ),
      (
        brightness: Brightness.dark,
        size: const Size(390, 844),
        scale: 1.0,
        camera: '390x844-100',
      ),
      (
        brightness: Brightness.dark,
        size: const Size(390, 844),
        scale: 2.0,
        camera: '390x844-200',
      ),
      (
        brightness: Brightness.light,
        size: const Size(360, 800),
        scale: 1.0,
        camera: '360x800-100',
      ),
      (
        brightness: Brightness.dark,
        size: const Size(360, 800),
        scale: 2.0,
        camera: '360x800-200',
      ),
      (
        brightness: Brightness.light,
        size: const Size(320, 800),
        scale: 2.0,
        camera: '320x800-200',
      ),
    ];
    for (final config in cameras) {
      final boundary = GlobalKey();
      await scene(
        tester,
        boundary,
        output,
        brightness: config.brightness,
        size: config.size,
        scale: config.scale,
        camera: config.camera,
      );
    }
    expect(saved, cameras.length * 3);
  }, skip: output.isEmpty || fontPath.isEmpty);
}
