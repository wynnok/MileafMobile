import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/main.dart';
import 'package:mileaf/src/appearance.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/workspace.dart';

import 'charging_missing_cost_render_test.dart' show missingCostRenderClient;
import 'charging_test.dart' show MemoryCurrency;
import 'support/c_fixture.dart' show cNow, cSite;
import 'liquid_glass_nav_render_test.dart'
    show measureNavContrast, expectReadable;
import 'overview_statistics_reading_test.dart'
    show chargingDays, dayStats, readingClient, readingFixture;
import 'support/render_fonts.dart';
import 'support/render_png.dart';
import 'support/session_store.dart';
import 'support/test_trust_store.dart';
import 'support/vehicle_preferences.dart';

const statisticsStates = bool.fromEnvironment('MILEAF_STATISTICS_STATES');
const driveStates = bool.fromEnvironment('MILEAF_DRIVE_STATES');
const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
const fontPath = String.fromEnvironment('MILEAF_RENDER_FONT');

class _Appearance implements AppearancePreferenceStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? next) async => value = next;
}

/// 四个主页面的浅深首屏、滚动色面和悬浮选择器。
/// 概览焦点卡的「车况详情 / 电量历史」两条入口由 owner-experience 能力位
/// 决定；样张要验证原型布局，故在渲染夹具里补出扩展声明（不改业务默认）。
http.Client _rootClient(List<Uri> seen, {String? scenario}) {
  final inner = readingClient(
    seen,
    driving: (url) {
      if (statisticsStates || scenario == null) {
        final stats = dayStats(url, days: 28);
        final totals = stats['totals'];
        final reference =
            DateTime.parse(url.queryParameters['from']!).month == 2;
        var distance = 0.0;
        var drives = 0;
        for (final (i, bucket) in (stats['buckets'] as List).indexed) {
          final km = scenario == 'empty' || i % 5 == 1
              ? 0.0
              : (20 + (i * 37 + (reference ? 11 : 0)) % 54).toDouble();
          bucket['distance_km'] = km;
          bucket['drives'] = km == 0 ? 0 : 2;
          distance += km;
          drives += bucket['drives'] as int;
        }
        totals['distance_km'] = distance;
        totals['drives'] = drives;
        if (scenario == 'empty') {
          stats['buckets'] = [];
          totals['net_consumption_paired'] = <String, dynamic>{
            ...totals['net_consumption_paired'] as Map,
            'value_wh_km': null,
          };
          totals['driving_coverage']['duration_known_min'] = 0;
        }
        if (scenario == 'empty' || scenario == 'incomparable' && reference) {
          totals['comparison_quality']['sample_status'] = 'insufficient_data';
        }
        return stats;
      }
      final stats = dayStats(url, days: 30);
      if (driveStates || scenario == 'drives') {
        if (scenario == 'zero') {
          stats['buckets'][27].addAll({'drives': 0, 'distance_km': 0.0});
        }
        stats['totals'].addAll({
          'drives': 46,
          'distance_km': scenario == 'numbers' ? 123456.7 : 1198.6,
          'energy_kwh': scenario == 'numbers' ? 19456.78 : 189.4,
          'consumption_wh_km_net': 158,
        });
        return stats;
      }
      final days = stats['buckets'] as List;
      var total = 0.0;
      for (var i = 0; i < days.length; i++) {
        final km = i == 29
            ? 60.0
            : i % 7 == 1
            ? 0.0
            : (20 + (i * 37) % 54).toDouble();
        days[i]['distance_km'] = km;
        total += km;
      }
      stats['totals']['distance_km'] = total;
      return stats;
    },
    charging: chargingDays,
  );
  return MockClient((request) async {
    if ((driveStates || scenario == 'drives') &&
        request.url.path.endsWith('/drives')) {
      final data = readingFixture('drives') as Map;
      data['next_cursor'] = null;
      final items = data['items'] as List;
      final trip = items.first;
      trip['start']['display_name'] = scenario == 'address'
          ? '松岚小区西区地下停车场二层新能源车位北侧出口'
          : '松岚小区';
      trip['end']['display_name'] = ['address', 'large'].contains(scenario)
          ? '云栖中心滨江科技园南区二期地下车库共享充电站东侧入口'
          : '云栖中心';
      items.last['start']['display_name'] = '滨江公园';
      items.last['end']['display_name'] = '松岚小区';
      if (scenario == 'cross') {
        trip['started_at'] = '2026-03-29T23:45:00Z';
        trip['ended_at'] = '2026-03-30T00:15:00Z';
      }
      if (scenario == 'numbers') {
        trip['distance_km'] = 1234.5;
        trip['energy_kwh'] = 234.56;
        trip['duration_min'] = 1020;
        trip['started_at'] = '2026-03-29T09:30:00Z';
      }
      if (scenario == 'empty' &&
          request.url.queryParameters['from']!.startsWith('2026-03-30')) {
        items.clear();
      }
      return http.Response(
        jsonEncode(data),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    if (scenario == 'legacy') return inner.get(request.url);
    if (scenario != null && request.url.path.endsWith('/summary')) {
      final body = jsonDecode(
        (await inner.get(request.url)).body,
      ) as Map<String, dynamic>;
      if (scenario == 'missing') {
        body['battery']['level'] = null;
        body['charging_power_kw'] = null;
      }
      if (const ['online', 'asleep', 'offline', 'unknown'].contains(scenario)) {
        body['state']['value'] = scenario;
      }
      if (scenario == 'unknown') {
        body['state'] = null;
        body['battery'] = null;
      }
      return http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (request.url.path.endsWith('/meta')) {
      final response = await inner.get(request.url);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      body['owner_experience'] = {
        'contract_version': 'owner-experience-v1',
        'minimum_server_version': '0.2.0',
        'tested_schema_version': 20260808090000,
        'features': {
          'battery_history': true,
          'activity_timeline': true,
          'vehicle_observations': true,
        },
      };
      return http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    return inner.get(request.url);
  });
}

void main() {
  setUpAll(() async {
    if (output.isEmpty) return;
    await loadRenderFonts(cjkFontPath: fontPath);
  });

  const matrix = bool.fromEnvironment('MILEAF_ROOT_MATRIX');
  Future<void> capture(
    WidgetTester tester,
    int width,
    int scale,
    String? scenario,
  ) async {
    tester.view.physicalSize = Size(width.toDouble(), width == 844 ? 390 : 844);
    tester.platformDispatcher.textScaleFactorTestValue = scale.toDouble();
    final folder = matrix ? '$output/$width-$scale' : output;
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final boundary = GlobalKey();
    for (final brightness in Brightness.values) {
      for (final page in ['概览', '行程', '充电', '统计']) {
        if (scenario != null &&
            page !=
                (statisticsStates
                    ? '统计'
                    : driveStates
                    ? '行程'
                    : '概览')) {
          continue;
        }
        // 主矩阵复用有覆盖次数的账目与可比较的二月同期，旧站点另出图。
        final charging = page == '充电';
        final comparison = page == '统计' || (page == '概览' && scenario == null);
        final store = MemorySessionStore()
          ..value = jsonEncode({
            'site': cSite,
            'token': 'test',
            'expires_at': '2099-01-01T00:00:00Z',
          });
        final appearance = AppearanceController(
          _Appearance()
            ..value = brightness == Brightness.dark ? 'dark' : 'light',
        );
        await appearance.restore();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MileafApp(
              key: ValueKey('${brightness.name}-$page'),
              client: charging
                  ? missingCostRenderClient(scenario: 'normal')
                  : _rootClient(
                      [],
                      scenario: page == '行程' ? scenario ?? 'drives' : scenario,
                    ),
              currencyPreferences: MemoryCurrency()..values[cSite] = 'CNY',
              sessionStore: store,
              trustStore: MemoryTrustStore(),
              vehiclePreferences: MemoryVehiclePreferences(),
              appearance: appearance,
              now: () => charging
                  ? cNow
                  : DateTime.utc(2026, 3, comparison ? 28 : 30, 12),
              calendar: () async =>
                  CalendarContext(charging ? 'Asia/Shanghai' : 'UTC'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (scenario != null && !driveStates && !statisticsStates) {
          final hero = find.byKey(const ValueKey('overview-status'));
          expect(tester.widget<MileafModuleCard>(hero).solid, isTrue);
          expect(
            find.text('车况详情'),
            scenario == 'legacy' ? findsNothing : findsOneWidget,
          );
          expect(
            find.text('电量历史'),
            scenario == 'legacy' ? findsNothing : findsOneWidget,
          );
          expect(
            find.text(switch (scenario) {
              'online' => '在线',
              'asleep' => '休眠',
              'offline' => '离线',
              'unknown' => '状态未知',
              _ => '充电中',
            }),
            findsOneWidget,
          );
          if (['unknown', 'missing'].contains(scenario)) {
            expect(find.text('电量未知'), findsOneWidget);
          }
          if ([
            'unknown',
            'missing',
            'asleep',
            'offline',
            'online',
          ].contains(scenario)) {
            expect(
              find.descendant(of: hero, matching: find.textContaining('kW')),
              findsNothing,
            );
          }
          Future<void> shot(String name) => saveRenderPng(
            tester,
            find.byKey(boundary),
            '$output/$name-${brightness.name}.png',
          );
          await shot(scenario);
          if (scenario == 'charging' || scenario == 'large') {
            await tester.scrollUntilVisible(
              find.text('今天').hitTestable(),
              300,
              scrollable: find.byType(Scrollable).first,
            );
            await Scrollable.ensureVisible(
              tester.element(find.text('今天')),
              alignment: 0.3,
            );
            await shot('$scenario-today');
          }
          continue;
        }
        if (page != '概览') {
          await tester.tap(
            find.descendant(
              of: find.byType(MileafNavBar),
              matching: find.text(page),
            ),
          );
          await tester.pumpAndSettle();
        }
        if (statisticsStates) {
          Future<void> shot(String name) => saveRenderPng(
            tester,
            find.byKey(boundary),
            '$output/$name-${brightness.name}.png',
          );
          if (scenario == 'empty') {
            expect(find.text('这段时间没有行程'), findsOneWidget);
            expect(find.text('当天全部行程'), findsNothing);
          }
          if (scenario == 'incomparable') {
            expect(find.textContaining('样本不足'), findsWidgets);
          }
          if (scenario == 'selected') {
            await shot('normal');
            final previous = find.bySemanticsLabel(
              MileafChartGrammar.previousStep,
            );
            final center = tester.getCenter(previous);
            await tester.tap(previous);
            await tester.pumpAndSettle();
            expect(find.text('当天全部行程'), findsNothing);
            expect(tester.getCenter(previous), center);
            await shot('zero');
            await tester.tap(
              find.bySemanticsLabel(MileafChartGrammar.previousStep),
            );
            await tester.pumpAndSettle();
            expect(find.text('当天全部行程'), findsOneWidget);
          }
          await shot(scenario!);
          if (scenario == 'large' || scenario == 'selected') {
            for (final name in ['每日里程', '节奏', '补能']) {
              await Scrollable.ensureVisible(
                tester.element(find.text(name).first),
                alignment: .1,
              );
              await shot('$scenario-$name');
            }
          }
          continue;
        }
        if (driveStates) {
          final row = find.byKey(const ValueKey('drive-17'));
          expect(row, findsOneWidget);
          if (scenario == 'zero') {
            final chart = find.byType(TimeSeriesChart);
            await Scrollable.ensureVisible(
              tester.element(chart),
              alignment: .5,
            );
            await tester.pumpAndSettle();
            for (var i = 0; i < 2; i++) {
              await tester.tap(
                find.bySemanticsLabel(MileafChartGrammar.previousStep),
              );
              await tester.pumpAndSettle();
            }
            expect(find.text('查看当天'), findsNothing);
          }
          if (scenario == 'empty') {
            final action = find.text('查看当天');
            await Scrollable.ensureVisible(
              tester.element(action),
              alignment: .5,
            );
            await tester.pumpAndSettle();
            await tester.tap(action);
            await tester.pumpAndSettle();
            expect(find.text('所选日期没有行程'), findsOneWidget);
            await Scrollable.ensureVisible(
              tester.element(find.text('返回完整区间')),
              alignment: .5,
            );
          }
          if (scenario == 'large') {
            await Scrollable.ensureVisible(tester.element(row));
            final position = Scrollable.of(tester.element(row)).position;
            position.jumpTo(position.pixels - 56);
          }
          await saveRenderPng(
            tester,
            find.byKey(boundary),
            '$output/$scenario-${brightness.name}.png',
          );
          continue;
        }
        await saveRenderPng(
          tester,
          find.byKey(boundary),
          '$folder/$page-${brightness.name}.png',
        );
        final hero = find.byWidgetPredicate(
          (widget) => widget is MileafModuleCard && widget.solid,
        );
        expect(hero, findsOneWidget, reason: page);
        expect(find.byType(MileafNavBar), findsOneWidget);
        Future<void> checkNav(String state) async {
          final sample = await measureNavContrast(tester, boundary, brightness);
          final name = '$width-$scale-$page-${brightness.name}-$state';
          debugPrint('V12 $name ${jsonEncode(sample)}');
          expectReadable(sample, name);
        }

        await checkNav('top');
        if (matrix) continue;
        final position = Scrollable.of(tester.element(hero)).position;
        expect(position.maxScrollExtent, greaterThan(0), reason: page);
        final overview = page == '概览';
        position.jumpTo(
          position.maxScrollExtent.clamp(0.0, overview ? 132.0 : 330.0),
        );
        await tester.pumpAndSettle();
        expect(position.pixels, greaterThan(0));
        final label = overview ? '滚动玻璃' : '滚动';
        await saveRenderPng(
          tester,
          find.byKey(boundary),
          '$folder/$page-$label-${brightness.name}.png',
        );
        await checkNav('scroll');
        if (overview) {
          await tester.tap(find.byKey(const ValueKey('top-bar-vehicle')));
          await tester.pumpAndSettle();
          expect(find.text('选择车辆'), findsOneWidget);
          await saveRenderPng(
            tester,
            find.byKey(boundary),
            '$output/选择车辆-${brightness.name}.png',
          );
          await tester.tap(find.byTooltip('关闭'));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      }
    }
  }

  Future<void> render(
    WidgetTester tester,
    int width,
    int scale, {
    String? scenario,
  }) async {
    final previous = debugDisableShadows;
    debugDisableShadows = false;
    try {
      await capture(tester, width, scale, scenario);
    } finally {
      debugDisableShadows = previous;
    }
  }

  if (statisticsStates) {
    for (final (name, width) in [
      ('incomparable', 390),
      ('empty', 390),
      ('selected', 390),
      ('large', 320),
      ('wide', 560),
      ('tablet', 700),
      ('landscape', 844),
    ]) {
      testWidgets(
        'V10 $name',
        (tester) =>
            render(tester, width, name == 'large' ? 2 : 1, scenario: name),
        skip: output.isEmpty,
      );
    }
    return;
  }
  if (driveStates) {
    for (final (name, width) in [
      ('normal', 390),
      ('cross', 320),
      ('address', 320),
      ('numbers', 360),
      ('empty', 390),
      ('zero', 390),
      ('large', 320),
      ('wide', 560),
      ('tablet', 700),
      ('landscape', 844),
    ]) {
      testWidgets(
        'V08 $name',
        (tester) =>
            render(tester, width, name == 'large' ? 2 : 1, scenario: name),
        skip: output.isEmpty,
      );
    }
    return;
  }
  if (const bool.fromEnvironment('MILEAF_OVERVIEW_STATES')) {
    for (final scenario in [
      'charging',
      'online',
      'asleep',
      'offline',
      'unknown',
      'missing',
      'legacy',
      'large',
      'wide',
      'tablet',
      'landscape',
    ]) {
      final width = switch (scenario) {
        'large' => 320,
        'wide' => 560,
        'tablet' => 700,
        'landscape' => 844,
        _ => 390,
      };
      testWidgets(
        'V07 $scenario',
        (tester) => render(
          tester,
          width,
          scenario == 'large' ? 2 : 1,
          scenario: scenario,
        ),
        skip: output.isEmpty,
      );
    }
    return;
  }
  for (final width in matrix ? [360, 390] : [390]) {
    for (final scale in matrix ? [1, 2] : [1]) {
      testWidgets(
        '四页首屏对照样张 $width × $scale',
        (tester) => render(tester, width, scale),
        skip: output.isEmpty,
      );
    }
  }
}
