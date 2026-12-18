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

import 'charging_cost_test.dart'
    show CostSite, pumpCostApp, openCostSheet, tapCostAction;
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

/// 默认机位沿用单笔缺费查询，VC-06 的情景机位同时展示三种方式。
/// 汇总与列表按九笔配对。每日趋势与地点继续用独立的 C 夹具。
MockClient missingCostRenderClient({String? scenario}) {
  final base = cGalleryClient();
  return MockClient((request) async {
    if (request.url.path.endsWith('/meta')) {
      // 0.4.0 支持单笔表单，实际写入权限仍由服务端判定。
      final response = await base.get(request.url);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      body['version'] = scenario == 'readonly' ? '0.3.0' : '0.4.0';
      return http.Response(jsonEncode(body), 200, headers: response.headers);
    }
    if (request.url.path.endsWith('/stats') &&
        request.url.queryParameters['kind'] == 'charging') {
      final response = await base.get(request.url);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (scenario != null) {
        final totals = body['totals'];
        totals['classification_known_sessions'] = 8;
        totals['duration_min_total'] = 545;
        totals['ac_duration_min'] = 355;
        totals['unknown_duration_min'] = 60;
        totals['cost_known_energy_kwh'] = 211.3;
        totals['unit_cost_added']['denominator_kwh'] = 211.3;
        totals['unit_cost_added']['value'] = totals['cost'] / 211.3;
      }
      if (scenario == 'zero' || scenario == 'missing') {
        for (final item in [body['totals'], ...body['buckets'] as List]) {
          final known = scenario == 'zero' && item['sessions'] > 0;
          item['cost'] = known ? 0 : null;
          item['cost_known_sessions'] = known ? item['sessions'] : 0;
          item['cost_known_energy_kwh'] = known ? item['energy_added_kwh'] : 0;
          item['cost_per_kwh'] = known ? 0 : null;
          item['unit_cost_added'] = {
            'value': known ? 0 : null,
            'numerator_cost': 0,
            'denominator_kwh': item['cost_known_energy_kwh'],
            'eligible_sessions': item['cost_known_sessions'],
            'excluded_cost_sessions': 0,
          };
        }
      }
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
      if (scenario != null && items.isNotEmpty) {
        final sample = items.single;
        items.clear();
        for (var i = 0; i < 9; i++) {
          final missing =
              scenario == 'missing' || (scenario != 'zero' && i == 1);
          final end = DateTime.utc(2026, 10, 25 - i * 3, 9, 9);
          final minutes = [34, 211, 60, 48, 32, 48, 32, 48, 32][i];
          final added = [
            46.8,
            23.4,
            20.7,
            30.0,
            16.4,
            32.0,
            16.4,
            32.6,
            16.4,
          ][i];
          items.add({
            ...sample,
            'id': 9 - i,
            'started_at': end
                .subtract(Duration(minutes: minutes))
                .toIso8601String(),
            'ended_at': end.toIso8601String(),
            'duration_min': minutes,
            'is_dc': i == 2 ? null : i.isEven,
            'start_soc': i == 0 ? 18 : 36,
            'end_soc': i == 0 ? 82 : 70,
            'energy_added_kwh': added,
            'energy_used_kwh': i == 0 ? 50.2 : added + 2.2,
            'cost': missing
                ? null
                : scenario == 'zero'
                ? 0
                : i == 0
                ? 71.28
                : i == 8
                ? 16.42
                : 16.45,
            'location': {
              ...sample['location'] as Map,
              'display_name': switch (i) {
                0 => '湖畔超级充电站',
                1 => '松岚小区',
                2 => '滨江停车场地下二层新能源车辆专用补能区域',
                _ => '园区停车场',
              },
            },
          });
        }
        if (request.url.queryParameters['cost_status'] == 'unknown') {
          items.removeWhere((item) => item['cost'] != null);
        }
      }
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
      String? scenario,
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
            client: missingCostRenderClient(scenario: scenario),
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

      if (scenario != null) {
        Future<void> shot(String label) => saveRenderPng(
          tester,
          find.byKey(boundary),
          '$dir/$label-${brightness.name}.png',
        );
        await shot(scenario);
        if (scenario == 'partial' || scenario == 'readonly') {
          await scrollTo(find.text('最近充电'), .12);
          await shot('$scenario-records');
          expect(
            find.text('补录费用'),
            scenario == 'readonly' ? findsNothing : findsOneWidget,
          );
          if (scenario == 'readonly') {
            await tester.tap(find.text('查看全部').hitTestable());
            await tester.pumpAndSettle();
            expect(find.text('全部充电记录'), findsOneWidget);
            expect(find.text('补录费用'), findsNothing);
            await shot('all-records');
          } else {
            await scrollTo(find.text('类型未知').first, .35);
            await shot('unknown');
            await scrollTo(find.byType(MileafShareRing), .55);
            await shot('composition');
          }
        }
        return;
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
      for (final size in [
        const Size(560, 900),
        const Size(700, 960),
        const Size(844, 390),
      ])
        (
          brightness: Brightness.light,
          size: size,
          scale: 1.0,
          camera: '${size.width.toInt()}x${size.height.toInt()}-100',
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
    for (final brightness in Brightness.values) {
      for (final scenario in ['partial', 'zero', 'missing', 'readonly']) {
        await scene(
          tester,
          GlobalKey(),
          output,
          brightness: brightness,
          size: const Size(390, 844),
          scale: 1,
          camera: '390',
          scenario: scenario,
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
      final site = CostSite()..patch = (_) async => http.Response('', 403);
      final boundary = GlobalKey();
      await pumpCostApp(tester, site, boundary: boundary);
      await tester.tap(
        find.descendant(
          of: find.byType(MileafNavBar),
          matching: find.text('充电'),
        ),
      );
      await tester.pumpAndSettle();
      await openCostSheet(tester);
      await tester.enterText(find.byType(TextField), '1.25');
      await tapCostAction(tester, '确认补录');
      expect(find.text('站点尚未开启费用补录，请联系管理员'), findsOneWidget);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/denied-${brightness.name}.png',
      );
    }
  }, skip: output.isEmpty || fontPath.isEmpty);
}
