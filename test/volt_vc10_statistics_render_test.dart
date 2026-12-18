// VC-10 电光瓷统计专题与分支渲染入口。未设置 MILEAF_RENDER_OUTPUT 时跳过。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/main.dart';
import 'package:mileaf/src/appearance.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/workspace.dart';

import 'charging_expansion_test.dart' show chargingStatsV2, expansionResponse;
import 'charging_test.dart' show MemoryCurrency;
import 'prism_render_test.dart' show prismClient;
import 'statistics_conditions_test.dart' show conditionsFixture;
import 'statistics_parking_test.dart' show parkingResponse;
import 'statistics_range_test.dart' show rangeResponse;
import 'statistics_usage_test.dart' show usageFixture;
import 'ui_ux_u09c_test.dart' show chargingScenario;
import 'support/c_fixture.dart' show cEmptyChargingV2;
import 'support/render_fonts.dart';
import 'support/render_png.dart';
import 'support/session_store.dart';
import 'support/statistics_insights_fixture.dart';
import 'support/test_trust_store.dart';
import 'support/vehicle_preferences.dart';

const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
const fontPath = String.fromEnvironment('MILEAF_RENDER_FONT');
const site = 'https://example.com/prefix';

class _FixedAppearance implements AppearancePreferenceStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? next) async => value = next;
}

http.Response _json(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Client _vc10Client({
  bool emptyUsage = false,
  bool missingConditions = false,
  bool emptyCharging = false,
  bool missingCharging = false,
  bool missingRange = false,
  bool emptyParking = false,
}) {
  final base = prismClient(<Uri>[]);
  return MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/meta')) {
      final charging =
          jsonDecode(expansionResponse(request).body) as Map<String, dynamic>;
      final body = statisticsInsightsMeta(
        features: {
          'driving_coverage': true,
          'driving_analysis': true,
          'range_observations': true,
          'parking_observations': true,
        },
      );
      body['version'] = '0.4.0';
      body['charging_experience'] = charging['charging_experience'];
      return _json(body);
    }
    if (path.endsWith('/driving-analysis')) {
      final view = request.url.queryParameters['view'];
      if (view == 'usage') {
        final body = usageFixture();
        if (emptyUsage) {
          body
            ..['status'] = 'no_records'
            ..['active_days'] = 0;
        }
        return _json(body);
      }
      if (view == 'conditions') {
        final body = conditionsFixture();
        if (missingConditions) {
          (body['temperature_bins'] as List).first['consumption_wh_km'] = null;
        }
        return _json(body);
      }
    }
    if (path.endsWith('/stats') &&
        request.url.queryParameters['kind'] == 'charging') {
      if (emptyCharging) return _json(cEmptyChargingV2());
      final body = missingCharging
          ? chargingScenario('missing')
          : chargingStatsV2();
      body['query']['tz'] = request.url.queryParameters['tz'];
      if (missingCharging) body['totals']['cost'] = null;
      return _json(body);
    }
    if (path.endsWith('/range-observations')) {
      final months = int.parse(request.url.queryParameters['months']!);
      final body = rangeResponse(months: months, missing: missingRange);
      final end = request.url.queryParameters['to']!;
      body['query']['to'] = end;
      body['as_of'] = end;
      for (final (index, bucket) in (body['buckets'] as List).indexed) {
        bucket['bucket_start'] = DateTime.utc(
          2026,
          4 - months + index,
          1,
          -8,
        ).toIso8601String();
      }
      body['query']['from'] = body['buckets'].first['bucket_start'];
      body['first_observed_at'] = body['query']['from'];
      return _json(body);
    }
    if (path.endsWith('/parking-observations')) {
      return _json(parkingResponse(request.url, empty: emptyParking));
    }
    if (path.contains('/charging-locations') ||
        path.contains('/charging-sessions')) {
      return expansionResponse(request);
    }
    return base.get(request.url);
  });
}

Future<GlobalKey> _pumpApp(
  WidgetTester tester, {
  required http.Client client,
  required Brightness brightness,
  Size size = const Size(390, 844),
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
  tester.view.padding = tester.view.viewPadding;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewPadding();
    tester.view.resetPadding();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });

  final appearance = AppearanceController(
    _FixedAppearance()
      ..value = brightness == Brightness.dark ? 'dark' : 'light',
  );
  await appearance.restore();
  addTearDown(appearance.dispose);
  final session = MemorySessionStore()
    ..value = jsonEncode({
      'site': site,
      'token': 'test',
      'expires_at': '2099-01-01T00:00:00Z',
    });
  final currency = MemoryCurrency()..values[site] = 'CNY';
  final boundary = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MileafApp(
        client: client,
        sessionStore: session,
        trustStore: MemoryTrustStore(),
        vehiclePreferences: MemoryVehiclePreferences(),
        currencyPreferences: currency,
        appearance: appearance,
        now: () => DateTime.utc(2026, 3, 30, 12),
        calendar: () async => CalendarContext('Asia/Shanghai'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return boundary;
}

Future<void> _nav(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(MileafNavBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

Finder _verticalScrollable() => find
    .byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    )
    .first;

Future<void> _openTopic(WidgetTester tester, String title) async {
  await _nav(tester, '统计');
  final card = find.text(title);
  await tester.scrollUntilVisible(
    card.hitTestable(),
    260,
    scrollable: _verticalScrollable(),
  );
  await tester.tap(card.first);
  await tester.pumpAndSettle();
}

Future<void> _openParkingSection(WidgetTester tester) async {
  await _openTopic(tester, '长期');
  await tester.ensureVisible(find.text('停车电量变化'));
  await tester.pumpAndSettle();
}

Future<void> _openAllMetrics(WidgetTester tester) async {
  await _nav(tester, '统计');
  final button = find.widgetWithText(TextButton, '全部指标').hitTestable();
  await tester.scrollUntilVisible(
    button,
    300,
    scrollable: _verticalScrollable(),
  );
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> _openEmbeddedCharging(WidgetTester tester) async {
  final drill = find.text('充电统计').hitTestable();
  for (var i = 0; i < 20 && drill.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -400));
    await tester.pumpAndSettle();
  }
  expect(drill, findsOneWidget);
  await tester.tap(drill);
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('root-top-bar-surface')), findsNothing);
}

Future<void> _openEmbeddedTopic(WidgetTester tester, String title) async {
  final topic = find.text(title).hitTestable();
  for (var i = 0; i < 20 && topic.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -400));
    await tester.pumpAndSettle();
  }
  expect(topic, findsOneWidget);
  await tester.tap(topic);
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('root-top-bar-surface')), findsNothing);
}

void main() {
  setUpAll(() async {
    if (output.isNotEmpty) {
      await loadRenderFonts(cjkFontPath: fontPath);
    }
  });

  testWidgets('概览进入长期，同页读两图并可滚动到说明', (tester) async {
    await _pumpApp(
      tester,
      client: _vc10Client(),
      brightness: Brightness.dark,
      size: const Size(320, 640),
      scale: 2,
    );
    await _openEmbeddedTopic(tester, '长期');
    expect(find.byType(MileafNavigationRow), findsOneWidget);
    expect(find.byKey(const Key('range-observation-chart')), findsOneWidget);
    expect(find.byKey(const Key('parking-trend-chart')), findsOneWidget);
    final notes = find.text('技术详情');
    await tester.ensureVisible(notes);
    await tester.pumpAndSettle();
    expect(notes.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    final mode = brightness.name;
    for (final (name, action, client)
        in <(String, Future<void> Function(WidgetTester), http.Client)>[
          ('节奏', (tester) => _openTopic(tester, '节奏'), _vc10Client()),
          ('能耗', (tester) => _openTopic(tester, '能耗'), _vc10Client()),
          ('补能', (tester) => _openTopic(tester, '补能'), _vc10Client()),
          ('长期续航', (tester) => _openTopic(tester, '长期'), _vc10Client()),
          ('停放观察', _openParkingSection, _vc10Client()),
        ]) {
      testWidgets('VC-10 专题-$name-$mode', (tester) async {
        final boundary = await _pumpApp(
          tester,
          client: client,
          brightness: brightness,
        );
        await action(tester);
        await saveRenderPng(
          tester,
          find.byKey(boundary),
          '$output/topics/$name-$mode.png',
        );
        expect(find.byType(MileafFocusPill), findsOneWidget);
        final position = tester
            .state<ScrollableState>(_verticalScrollable())
            .position;
        position.jumpTo(position.maxScrollExtent);
        await tester.pumpAndSettle();
        await saveRenderPng(
          tester,
          find.byKey(boundary),
          '$output/details/$name-$mode.png',
        );
        expect(tester.takeException(), isNull);
      }, skip: output.isEmpty);
    }

    for (final (name, action)
        in <(String, Future<void> Function(WidgetTester))>[
          ('长期同页', (tester) => _openTopic(tester, '长期')),
          ('全部指标', _openAllMetrics),
          (
            '原始统计指标',
            (tester) async {
              await _openAllMetrics(tester);
              final legacy = find.text('原始统计指标');
              await tester.scrollUntilVisible(
                legacy.hitTestable(),
                160,
                scrollable: find
                    .byWidgetPredicate(
                      (widget) =>
                          widget is Scrollable &&
                          widget.axisDirection == AxisDirection.down,
                    )
                    .last,
              );
              await tester.tap(legacy);
              await tester.pumpAndSettle();
            },
          ),
        ]) {
      testWidgets('VC-10 分支-$name-$mode', (tester) async {
        final boundary = await _pumpApp(
          tester,
          client: _vc10Client(),
          brightness: brightness,
        );
        await action(tester);
        await saveRenderPng(
          tester,
          find.byKey(boundary),
          '$output/branches/$name-$mode.png',
        );
        if (name == '原始统计指标') {
          for (final (title, key) in [
            ('驾驶', 'driving-consumption-chart'),
            ('充电', 'charging-classification-chart'),
          ]) {
            if (title == '充电') {
              await tester.tap(find.widgetWithText(StatusChip, '充电统计'));
              await tester.pumpAndSettle();
              await saveRenderPng(
                tester,
                find.byKey(boundary),
                '$output/branches/原始充电-$mode.png',
              );
            }
            final chart = find.byKey(ValueKey(key));
            await tester.scrollUntilVisible(
              chart,
              220,
              scrollable: _verticalScrollable(),
            );
            await Scrollable.ensureVisible(
              tester.element(chart),
              alignment: .45,
            );
            await tester.pumpAndSettle();
            await saveRenderPng(
              tester,
              find.byKey(boundary),
              '$output/branches/$title-比较-$mode.png',
            );
          }
        }
        expect(tester.takeException(), isNull);
      }, skip: output.isEmpty);
    }

    for (final (name, action)
        in <(String, Future<void> Function(WidgetTester))>[
          ('补能-嵌入', _openEmbeddedCharging),
          for (final title in ['节奏', '能耗', '长期'])
            ('$title-嵌入', (tester) => _openEmbeddedTopic(tester, title)),
        ]) {
      testWidgets('VC-10 嵌入-$name-$mode', (tester) async {
        final boundary = await _pumpApp(
          tester,
          client: _vc10Client(),
          brightness: brightness,
        );
        await action(tester);
        await saveRenderPng(
          tester,
          find.byKey(boundary),
          '$output/embedded/$name-$mode.png',
        );
        expect(tester.takeException(), isNull);
      }, skip: output.isEmpty);
    }

    for (final (name, action, client)
        in <(String, Future<void> Function(WidgetTester), http.Client)>[
          (
            '节奏-空区间',
            (tester) => _openTopic(tester, '节奏'),
            _vc10Client(emptyUsage: true),
          ),
          (
            '能耗-缺样本',
            (tester) => _openTopic(tester, '能耗'),
            _vc10Client(missingConditions: true),
          ),
          (
            '补能-缺费用',
            (tester) => _openTopic(tester, '补能'),
            _vc10Client(missingCharging: true),
          ),
          (
            '补能-空区间',
            (tester) => _openTopic(tester, '补能'),
            _vc10Client(emptyCharging: true),
          ),
          (
            '长期续航-缺月',
            (tester) => _openTopic(tester, '长期'),
            _vc10Client(missingRange: true),
          ),
          ('停放-无有效窗口', _openParkingSection, _vc10Client(emptyParking: true)),
        ]) {
      testWidgets('VC-10 状态-$name-$mode', (tester) async {
        final boundary = await _pumpApp(
          tester,
          client: client,
          brightness: brightness,
        );
        await action(tester);
        if (name == '长期续航-缺月' || name == '停放-无有效窗口') {
          // 缺值段不着色，同页另一段仍有有效焦点。
          final focus = find.byWidgetPredicate(
            (w) => w is MileafModuleCard && w.solid,
          );
          expect(focus, findsOneWidget);
          expect(
            tester.getTopLeft(focus).dy >
                tester.getTopLeft(find.text('停车电量变化')).dy,
            name == '长期续航-缺月',
          );
        } else {
          expect(find.byType(MileafFocusPill), findsNothing);
        }
        if (name == '长期续航-缺月') {
          expect(
            find.byKey(const Key('range-observation-chart')),
            findsOneWidget,
          );
        }
        await saveRenderPng(
          tester,
          find.byKey(boundary),
          '$output/states/$name-$mode.png',
        );
        expect(tester.takeException(), isNull);
      }, skip: output.isEmpty);
    }

    for (final (name, action)
        in <(String, Future<void> Function(WidgetTester))>[
          ('节奏', (tester) => _openTopic(tester, '节奏')),
          ('能耗', (tester) => _openTopic(tester, '能耗')),
          ('补能', (tester) => _openTopic(tester, '补能')),
          ('长期续航', (tester) => _openTopic(tester, '长期')),
          ('停放观察', _openParkingSection),
        ]) {
      testWidgets('VC-10 窄屏大字-$name-$mode', (tester) async {
        final boundary = await _pumpApp(
          tester,
          client: _vc10Client(),
          brightness: brightness,
          size: const Size(320, 640),
          scale: 2,
        );
        await action(tester);
        await saveRenderPng(
          tester,
          find.byKey(boundary),
          '$output/large/$name-320-200-$mode.png',
        );
        expect(tester.takeException(), isNull);
      }, skip: output.isEmpty);
    }

    testWidgets('VC-10 宽屏-补能-560-$mode', (tester) async {
      final boundary = await _pumpApp(
        tester,
        client: _vc10Client(),
        brightness: brightness,
        size: const Size(560, 844),
      );
      await _openTopic(tester, '补能');
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/wide/补能-560-$mode.png',
      );
      expect(tester.takeException(), isNull);
    }, skip: output.isEmpty);
  }
}
