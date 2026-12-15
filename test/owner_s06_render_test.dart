// S06 电量与活动页样张入口（评审包）。opt-in：未设置 MILEAF_RENDER_OUTPUT 时跳过。
// 机位为 390×844 与 360×800，浅深色 100%/200%，覆盖加载完成、断点截断、单点、
// 续航系列、空数据与请求失败。夹具是合成响应，不是实际站点证据。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/src/api.dart';
import 'package:mileaf/src/activity_timeline_section.dart';
import 'package:mileaf/src/auth_contract.g.dart' show Freshness;
import 'package:mileaf/src/battery_history.dart';
import 'package:mileaf/src/battery_history_page.dart';
import 'package:mileaf/src/currency.dart';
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

class _RenderCurrencyStore implements CurrencyPreferenceStore {
  @override
  Future<String?> read(String site) async => null;

  @override
  Future<void> write(String site, String? code) async {}
}

Map<String, dynamic> _timelineEvent({
  required String eventId,
  required String kind,
  required int recordId,
  required DateTime startedAt,
  required DateTime? endedAt,
  required DateTime from,
  required DateTime to,
  String? state,
  String status = 'completed',
}) {
  final intersectionStart = startedAt.isBefore(from) ? from : startedAt;
  final intersectionEnd = endedAt == null || endedAt.isAfter(to) ? to : endedAt;
  return {
    'event_id': eventId,
    'kind': kind,
    'record_id': recordId,
    'started_at': startedAt.toUtc().toIso8601String(),
    'ended_at': endedAt?.toUtc().toIso8601String(),
    'intersection_start': intersectionStart.toUtc().toIso8601String(),
    'intersection_end': intersectionEnd.toUtc().toIso8601String(),
    'status': status,
    'state': state,
  };
}

/// 以 Asia/Shanghai 的本地零点为锚点，覆盖跨日、重叠、短事件、长空洞、
/// 跨窗口两端与未结束充电的合成时间线。
List<Map<String, dynamic>> _timelineItems(DateTime from, DateTime to) {
  final local = to.add(const Duration(hours: 8));
  final midnight = DateTime.utc(
    local.year,
    local.month,
    local.day,
  ).subtract(const Duration(hours: 8));
  DateTime at(int minutes) => midnight.add(Duration(minutes: minutes));
  final specs = <Map<String, Object?>>[
    {
      'id': 'drive-100',
      'kind': 'drive',
      'record': 100,
      'start': -300,
      'end': -135,
    },
    {
      'id': 'online-11',
      'kind': 'state_segment',
      'record': 11,
      'start': -175,
      'end': -130,
      'state': 'online',
    },
    {
      'id': 'offline-12',
      'kind': 'state_segment',
      'record': 12,
      'start': -130,
      'end': -115,
      'state': 'offline',
    },
    {
      'id': 'charge-201',
      'kind': 'charging_session',
      'record': 201,
      'start': -120,
      'end': -35,
    },
    {
      'id': 'asleep-13',
      'kind': 'state_segment',
      'record': 13,
      'start': -110,
      'end': -45,
      'state': 'asleep',
    },
    {
      'id': 'drive-101',
      'kind': 'drive',
      'record': 101,
      'start': -50,
      'end': 40,
    },
    {
      'id': 'online-14',
      'kind': 'state_segment',
      'record': 14,
      'start': 40,
      'end': 90,
      'state': 'online',
    },
    {
      'id': 'asleep-15',
      'kind': 'state_segment',
      'record': 15,
      'start': 90,
      'end': 130,
      'state': 'asleep',
    },
    {
      'id': 'offline-16',
      'kind': 'state_segment',
      'record': 16,
      'start': 130,
      'end': 170,
      'state': 'offline',
    },
    {
      'id': 'drive-103',
      'kind': 'drive',
      'record': 103,
      'start': 140,
      'end': 148,
    },
    {
      'id': 'charge-104',
      'kind': 'charging_session',
      'record': 104,
      'start': 180,
      'end': 270,
    },
    {
      'id': 'online-17',
      'kind': 'state_segment',
      'record': 17,
      'start': 185,
      'end': 270,
      'state': 'online',
    },
    {
      'id': 'asleep-18',
      'kind': 'state_segment',
      'record': 18,
      'start': 275,
      'end': 310,
      'state': 'asleep',
    },
    {
      'id': 'drive-102',
      'kind': 'drive',
      'record': 102,
      'start': 320,
      'end': 355,
    },
    {
      'id': 'charge-105',
      'kind': 'charging_session',
      'record': 105,
      'start': 400,
      'end': null,
      'status': 'ongoing',
    },
    {
      'id': 'asleep-20',
      'kind': 'state_segment',
      'record': 20,
      'start': 430,
      'end': 475,
      'state': 'asleep',
    },
    {
      'id': 'offline-21',
      'kind': 'state_segment',
      'record': 21,
      'start': 480,
      'end': 510,
      'state': 'offline',
    },
    {
      'id': 'drive-104',
      'kind': 'drive',
      'record': 104,
      'start': 540,
      'end': 600,
    },
    {
      'id': 'charge-106',
      'kind': 'charging_session',
      'record': 106,
      'start': 630,
      'end': 1320,
    },
    {
      'id': 'asleep-22',
      'kind': 'state_segment',
      'record': 22,
      'start': 660,
      'end': 1140,
      'state': 'asleep',
    },
  ];
  final items = <Map<String, dynamic>>[];
  for (final spec in specs) {
    final end = spec['end'] as int?;
    items.add(
      _timelineEvent(
        eventId: spec['id'] as String,
        kind: spec['kind'] as String,
        recordId: spec['record'] as int,
        startedAt: at(spec['start'] as int),
        endedAt: end == null ? null : at(end),
        from: from,
        to: to,
        state: spec['state'] as String?,
        status: spec['status'] as String? ?? 'completed',
      ),
    );
  }
  items.sort((a, b) {
    final byStart = DateTime.parse(b['started_at'] as String)
        .compareTo(DateTime.parse(a['started_at'] as String));
    if (byStart != 0) return byStart;
    final byKind = (a['kind'] as String).compareTo(b['kind'] as String);
    if (byKind != 0) return byKind;
    return (a['event_id'] as String).compareTo(b['event_id'] as String);
  });
  return items;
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
    final timelineMatch = RegExp(r'^/v1/vehicles/(\d+)/activity-timeline$')
        .firstMatch(path);
    if (timelineMatch != null) {
      final query = request.url.queryParameters;
      final from = DateTime.parse(query['from']!).toUtc();
      final to = DateTime.parse(query['to']!).toUtc();
      return _ok({
        'as_of': query['to'],
        'query': {'from': query['from'], 'to': query['to'], 'tz': query['tz']},
        'method': 'activity-timeline-v1',
        'status': 'available',
        'items': _timelineItems(from, to),
        'next_cursor': null,
        'version': 1,
      });
    }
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
  final currency = CurrencySettings(
    'https://mileaf.example',
    _RenderCurrencyStore(),
  );
  addTearDown(session.dispose);
  addTearDown(workspace.dispose);
  addTearDown(currency.dispose);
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
          currency: currency,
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

  // 整页样张：视口加高，一次看完真实活动时间线、密集事件带与数据说明。
  for (final entry in {
    'dense-light-390': (Brightness.light, 390.0, 4720.0, 1.0),
    'dense-dark-390': (Brightness.dark, 390.0, 4720.0, 1.0),
    'dense-light-200-360': (Brightness.light, 360.0, 9160.0, 2.0),
    'dense-dark-200-360': (Brightness.dark, 360.0, 9160.0, 2.0),
  }.entries) {
    testWidgets('电量与活动密集样张 ${entry.key}', (tester) async {
      final boundary = GlobalKey();
      await _pump(
        tester,
        server: _RenderServer(),
        brightness: entry.value.$1,
        width: entry.value.$2,
        height: entry.value.$3,
        textScale: entry.value.$4,
        boundary: boundary,
      );
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/${entry.key}.png',
      );
    }, skip: output.isEmpty);
  }

  // 选中一条真实活动后的联动样张：图上时间范围高亮、事件带加粗与选点交集说明。
  for (final entry in {
    'selected-light-390': (Brightness.light, 390.0, 1680.0),
    'selected-dark-390': (Brightness.dark, 390.0, 1680.0),
  }.entries) {
    testWidgets('电量与活动联动样张 ${entry.key}', (tester) async {
      final boundary = GlobalKey();
      await _pump(
        tester,
        server: _RenderServer(),
        brightness: entry.value.$1,
        width: entry.value.$2,
        height: entry.value.$3,
        textScale: 1,
        boundary: boundary,
      );
      final section = tester.widget<ActivityTimelineSection>(
        find.byType(ActivityTimelineSection),
      );
      section.onSelectEvent!(
        section.events.firstWhere((event) => event.eventId == 'charge-105'),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('已在曲线高亮'), findsWidgets);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/${entry.key}.png',
      );
    }, skip: output.isEmpty);
  }
}
