// S06 电量与活动页样张入口（评审包）。opt-in：未设置 MILEAF_RENDER_OUTPUT 时跳过。
// 机位为 390×844 与 360×800，浅深色 100%/200%，覆盖加载完成、断点截断、单点、
// 续航系列、空数据与请求失败。夹具是合成响应，不是实际站点证据。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/src/api.dart';
import 'package:mileaf/src/auth_contract.g.dart' show Freshness;
import 'package:mileaf/src/battery_history.dart';
import 'package:mileaf/src/battery_history_page.dart';
import 'package:mileaf/src/design/theme.dart';
import 'package:mileaf/src/session.dart';
import 'package:mileaf/src/workspace.dart';

import 'support/owner_fixtures.dart';
import 'support/render_fonts.dart';
import 'support/render_png.dart';
import 'support/session_store.dart';
import 'support/test_trust_store.dart' show MemoryTrustStore;
import 'support/vehicle_preferences.dart';

const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
const fontPath = String.fromEnvironment('MILEAF_RENDER_FONT');

final moment = DateTime.utc(2026, 12, 1, 13);

http.Response _ok(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {
    'cache-control': 'max-age=30',
    'content-type': 'application/json; charset=utf-8',
    'etag': '"render"',
  },
);

DateTime _at(DateTime from, DateTime to, int index) => from.add(
  Duration(
    microseconds: (to.difference(from).inMicroseconds * index / 12).round(),
  ),
);

List<Map<String, dynamic>> _items(DateTime from, DateTime to, bool gaps) {
  final out = <Map<String, dynamic>>[];
  for (var i = 0; i < 12; i++) {
    if (gaps && (i == 6 || i == 7)) continue;
    final soc = 74 - 26 * i / 12 + (i.isEven ? 3 : -1);
    out.add({
      'at': _at(from, to, i).toIso8601String(),
      'soc_pct': double.parse(soc.toStringAsFixed(1)),
      'usable_soc_pct': double.parse((soc * 0.97).toStringAsFixed(1)),
      'rated_range_km': (401 - 3.4 * i).roundToDouble(),
      'ideal_range_km': (382 - 3.1 * i).roundToDouble(),
      'source': 'position',
      'source_id': 100 + i,
    });
  }
  return out;
}

class _RenderServer {
  _RenderServer({
    this.failHistory = false,
    this.empty = false,
    this.single = false,
  });
  final bool failHistory;
  final bool empty;
  final bool single;

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path == '/v1/meta') return _ok(ownerMeta());
    final match = RegExp(r'^/v1/vehicles/(\d+)/battery-history$')
        .firstMatch(path);
    if (match == null) return http.Response('{}', 404);
    if (failHistory) return http.Response('{}', 503);
    final query = request.url.queryParameters;
    final from = DateTime.parse(query['from']!).toUtc();
    final to = DateTime.parse(query['to']!).toUtc();
    final gaps = to.difference(from).inDays >= 2;
    var items = empty ? <Map<String, dynamic>>[] : _items(from, to, gaps);
    if (single) items = items.take(1).toList();
    return _ok({
      'as_of': query['to'],
      'query': {
        'from': query['from'],
        'to': query['to'],
        'tz': query['tz'],
        'max_points': int.parse(query['max_points']!),
      },
      'method': 'position-history-v1',
      'status': items.isEmpty ? 'no_records' : 'available',
      'items': items,
      'coverage': <String, dynamic>{},
      'gaps': {
        'items': gaps
            ? [
                {
                  'started_at': _at(from, to, 5).toIso8601String(),
                  'ended_at': _at(from, to, 8).toIso8601String(),
                },
              ]
            : <Object>[],
        'truncated': gaps,
      },
      'raw_points': items.length,
      'deduplicated_points': items.length,
      'output_points': items.length,
      'source_last_at': items.isEmpty ? null : items.last['at'],
      'totals': <String, dynamic>{},
      'thresholds': {'max_gap_seconds': 300, 'provisional': true},
      'validation': 'synthetic_only',
      'version': 1,
    });
  }

  MockClient get client => MockClient(handle);
}

SiteSession _siteSession() => SiteSession(
  SiteAddress.parse('https://mileaf.example'),
  'fixture',
  DateTime.utc(2026, 12, 2),
  0,
);

Future<void> _pump(
  WidgetTester tester, {
  required _RenderServer server,
  required Brightness brightness,
  required double width,
  required double height,
  required double textScale,
  required GlobalKey boundary,
  BatteryWindow window = BatteryWindow.recentDay,
  BatteryMetric metric = BatteryMetric.level,
  Widget Function(BuildContext, BatteryHistoryLink)? timelineSlot,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
  tester.view.padding = tester.view.viewPadding;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetViewPadding);
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final session =
      SessionController(
          MileafApi(server.client, trustStore: MemoryTrustStore()),
          MemorySessionStore(),
          now: () => moment,
        )
        ..current = _siteSession()
        ..vehicles = [
          Vehicle(
            id: 1,
            name: null,
            model: null,
            vinSuffix: '0000',
            state: null,
            battery: null,
            freshness: Freshness(lastPositionAt: null, lastStateAt: null),
          ),
        ];
  final workspace = VehicleWorkspace(session, MemoryVehiclePreferences())
    ..select(1);
  workspace.calendar = CalendarContext('Asia/Shanghai');
  addTearDown(session.dispose);
  addTearDown(workspace.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: mileafTheme(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: BatteryHistoryPage(
          workspace: workspace,
          initialWindow: window,
          initialMetric: metric,
          timelineSlot: timelineSlot,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    if (fontPath.isNotEmpty) await loadRenderFonts(cjkFontPath: fontPath);
  });

  final scenes =
      <
        String,
        ({
          double width,
          double height,
          Brightness brightness,
          double textScale,
          BatteryWindow window,
          BatteryMetric metric,
          bool fail,
          bool empty,
          bool single,
        })
      >{
        '24h-light-390': (
          width: 390,
          height: 844,
          brightness: Brightness.light,
          textScale: 1,
          window: BatteryWindow.recentDay,
          metric: BatteryMetric.level,
          fail: false,
          empty: false,
          single: false,
        ),
        '24h-dark-390': (
          width: 390,
          height: 844,
          brightness: Brightness.dark,
          textScale: 1,
          window: BatteryWindow.recentDay,
          metric: BatteryMetric.level,
          fail: false,
          empty: false,
          single: false,
        ),
        '24h-light-200-390': (
          width: 390,
          height: 1680,
          brightness: Brightness.light,
          textScale: 2,
          window: BatteryWindow.recentDay,
          metric: BatteryMetric.level,
          fail: false,
          empty: false,
          single: false,
        ),
        '7d-gap-light-360': (
          width: 360,
          height: 800,
          brightness: Brightness.light,
          textScale: 1,
          window: BatteryWindow.recentWeek,
          metric: BatteryMetric.level,
          fail: false,
          empty: false,
          single: false,
        ),
        '7d-gap-dark-360': (
          width: 360,
          height: 800,
          brightness: Brightness.dark,
          textScale: 1,
          window: BatteryWindow.recentWeek,
          metric: BatteryMetric.level,
          fail: false,
          empty: false,
          single: false,
        ),
        '7d-range-light-390': (
          width: 390,
          height: 844,
          brightness: Brightness.light,
          textScale: 1,
          window: BatteryWindow.recentWeek,
          metric: BatteryMetric.ratedRange,
          fail: false,
          empty: false,
          single: false,
        ),
        'single-dark-200-360': (
          width: 360,
          height: 1600,
          brightness: Brightness.dark,
          textScale: 2,
          window: BatteryWindow.recentDay,
          metric: BatteryMetric.usable,
          fail: false,
          empty: false,
          single: true,
        ),
        'empty-light-390': (
          width: 390,
          height: 844,
          brightness: Brightness.light,
          textScale: 1,
          window: BatteryWindow.recentMonth,
          metric: BatteryMetric.level,
          fail: false,
          empty: true,
          single: false,
        ),
        'error-light-390': (
          width: 390,
          height: 844,
          brightness: Brightness.light,
          textScale: 1,
          window: BatteryWindow.recentDay,
          metric: BatteryMetric.level,
          fail: true,
          empty: false,
          single: false,
        ),
      };

  for (final entry in scenes.entries) {
    testWidgets('电量与活动样张 ${entry.key}', (tester) async {
      final boundary = GlobalKey();
      await _pump(
        tester,
        server: _RenderServer(
          failHistory: entry.value.fail,
          empty: entry.value.empty,
          single: entry.value.single,
        ),
        brightness: entry.value.brightness,
        width: entry.value.width,
        height: entry.value.height,
        textScale: entry.value.textScale,
        boundary: boundary,
        window: entry.value.window,
        metric: entry.value.metric,
      );
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/${entry.key}.png',
      );
    }, skip: output.isEmpty);
  }

  // 整页样张：视口加高，以便一次看到读数、图表、数据说明与 S07 接入位。
  for (final entry in {
    'full-light-390': Brightness.light,
    'full-dark-390': Brightness.dark,
  }.entries) {
    testWidgets('电量与活动整页样张 ${entry.key}', (tester) async {
      final boundary = GlobalKey();
      await _pump(
        tester,
        server: _RenderServer(),
        brightness: entry.value,
        width: 390,
        height: 1320,
        textScale: 1,
        boundary: boundary,
        timelineSlot: (context, link) => const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('活动时间接入位（S07）'),
        ),
      );
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/${entry.key}.png',
      );
    }, skip: output.isEmpty);
  }
}
