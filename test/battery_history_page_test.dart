import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/src/api.dart';
import 'package:mileaf/src/battery_history.dart';
import 'package:mileaf/src/battery_history_chart.dart';
import 'package:mileaf/src/battery_history_page.dart';
import 'package:mileaf/src/charging_detail.dart';
import 'package:mileaf/src/currency.dart';
import 'package:mileaf/src/activity_timeline.dart';
import 'package:mileaf/src/activity_timeline_section.dart';
import 'package:mileaf/src/drive_detail_page.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/design/layout.dart';
import 'package:mileaf/src/design/semantic.dart';
import 'package:mileaf/src/design/theme.dart';
import 'package:mileaf/src/auth_contract.g.dart' show Freshness;
import 'package:mileaf/src/session.dart';
import 'package:mileaf/src/workspace.dart';

import 'support/owner_fixtures.dart';
import 'support/session_store.dart';
import 'support/test_trust_store.dart' show MemoryTrustStore;
import 'support/vehicle_preferences.dart';

final moment = DateTime.utc(2026, 12, 1, 13);
final newest = DateTime.utc(2026, 12, 1, 12);
final earliest = DateTime.utc(2026, 12, 1, 2);

Map<String, dynamic> point(
  String at, {
  num? soc,
  num? usable,
  num? rated,
  num? ideal,
  int id = 1,
}) => {
  'at': at,
  'soc_pct': soc,
  'usable_soc_pct': usable,
  'rated_range_km': rated,
  'ideal_range_km': ideal,
  'source': 'position',
  'source_id': id,
};

List<Map<String, dynamic>> defaultPoints() => [
  point('2026-12-01T02:00:00Z', soc: 55, usable: 52, rated: 410, ideal: 395),
  point('2026-12-01T06:00:00Z', soc: 62, usable: 59, rated: 405, ideal: 390),
  point(
    '2026-12-01T12:00:00Z',
    soc: 48,
    usable: 45,
    rated: 401,
    ideal: 380,
    id: 3,
  ),
];

Map<String, dynamic> activityEvent({
  required String kind,
  required String eventId,
  int recordId = 1,
  required String startedAt,
  String? endedAt,
  required String intersectionStart,
  required String intersectionEnd,
  String status = 'completed',
  String? state,
}) => {
  'kind': kind,
  'event_id': eventId,
  'record_id': recordId,
  'started_at': startedAt,
  'ended_at': endedAt,
  'intersection_start': intersectionStart,
  'intersection_end': intersectionEnd,
  'status': status,
  'state': state,
};

http.Response okJson(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {
    'cache-control': 'max-age=30',
    'content-type': 'application/json; charset=utf-8',
    'etag': '"one"',
  },
);

SiteSession siteSession() => SiteSession(
  SiteAddress.parse('https://mileaf.example'),
  'fixture',
  DateTime.utc(2026, 12, 2),
  0,
);

class MemoryCurrencyStore implements CurrencyPreferenceStore {
  String? value;
  @override
  Future<String?> read(String site) async => value;
  @override
  Future<void> write(String site, String? code) async => value = code;
}

class BatteryServer {
  BatteryServer(this.now);
  DateTime now;
  Map<String, dynamic> meta = ownerMeta();
  Map<int, List<Map<String, dynamic>>> points = {1: defaultPoints()};
  Map<String, dynamic> gaps = const {'items': <Object>[], 'truncated': false};
  Map<String, dynamic>? coverage;
  bool failHistory = false;
  String? status;
  DateTime? asOf;
  Completer<void>? gate;
  int historyCalls = 0;
  Map<String, String>? lastQuery;
  List<String> paths = [];
  List<Map<String, dynamic>> timelineItems = [];
  String? timelineNextCursor;
  String? timelineStatus;
  DateTime? timelineAsOf;
  Map<String, List<Map<String, dynamic>>>? timelinePages;
  Map<String, String?>? timelinePageCursors;
  bool failTimeline = false;
  bool failTimelineMore = false;
  Completer<void>? timelineGate;
  int timelineCalls = 0;
  final timelineQueries = <Map<String, String>>[];

  Map<String, dynamic> payload(
    http.Request request,
    List<Map<String, dynamic>> items,
  ) {
    final query = request.url.queryParameters;
    return {
      'as_of': asOf?.toIso8601String() ?? query['to'],
      'query': {
        'from': query['from'],
        'to': asOf?.toIso8601String() ?? query['to'],
        'tz': query['tz'],
        'max_points': int.parse(query['max_points']!),
      },
      'method': 'position-history-v1',
      'status': status ?? (items.isEmpty ? 'no_records' : 'available'),
      'items': items,
      'coverage': coverage ?? <String, dynamic>{},
      'gaps': gaps,
      'raw_points': items.length,
      'deduplicated_points': items.length,
      'output_points': items.length,
      'source_last_at': items.isEmpty ? null : items.last['at'],
      'totals': <String, dynamic>{},
      'thresholds': {'max_gap_seconds': 300, 'provisional': true},
      'validation': 'synthetic_only',
      'version': 1,
    };
  }

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    paths.add(path);
    if (path == '/v1/meta') return okJson(meta);
    final timeline = RegExp(r'^/v1/vehicles/(\d+)/activity-timeline$')
        .firstMatch(path);
    if (timeline != null) {
      timelineCalls++;
      final query = request.url.queryParameters;
      timelineQueries.add(query);
      final body = timelinePayload(query);
      final gate = timelineGate;
      if (gate != null) await gate.future;
      if (failTimeline || (failTimelineMore && query['cursor'] != null)) {
        return http.Response('{}', 503);
      }
      return okJson(body);
    }
    final match = RegExp(r'^/v1/vehicles/(\d+)/battery-history$')
        .firstMatch(path);
    if (match == null) return http.Response('{}', 404);
    final vehicle = int.parse(match.group(1)!);
    historyCalls++;
    lastQuery = request.url.queryParameters;
    final gate = this.gate;
    if (gate != null) await gate.future;
    if (failHistory) return http.Response('{}', 503);
    return okJson(payload(request, points[vehicle] ?? const []));
  }

  Map<String, dynamic> timelinePayload(Map<String, String> query) {
    final cursor = query['cursor'] ?? '';
    final page =
        timelinePages?[cursor] ??
        (cursor.isEmpty ? timelineItems : const <Map<String, dynamic>>[]);
    final requestedTo = DateTime.parse(query['to']!);
    final to = timelineAsOf != null && requestedTo.isAfter(timelineAsOf!)
        ? timelineAsOf!.toUtc().toIso8601String()
        : query['to']!;
    final next =
        timelinePageCursors != null && timelinePageCursors!.containsKey(cursor)
        ? timelinePageCursors![cursor]
        : (cursor.isEmpty ? timelineNextCursor : null);
    return {
      'query': {'from': query['from'], 'to': to, 'tz': query['tz']},
      'as_of': to,
      'method': 'activity-timeline-v1',
      'status': timelineStatus ?? (page.isEmpty ? 'no_records' : 'available'),
      'items': page,
      'next_cursor': next,
      'version': 1,
    };
  }

  MockClient get client => MockClient(handle);
}

Future<VehicleWorkspace> pumpBatteryHistory(
  WidgetTester tester,
  BatteryServer server, {
  String? zone = 'UTC',
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  List<BatteryHistoryView>? views,
  Widget Function(BuildContext, BatteryHistoryLink)? timelineSlot,
  BatteryWindow window = BatteryWindow.recentDay,
  BatteryMetric metric = BatteryMetric.level,
  CurrencySettings? currency,
  bool settle = true,
  GlobalKey? boundary,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final session =
      SessionController(
          MileafApi(server.client, trustStore: MemoryTrustStore()),
          MemorySessionStore(),
          now: () => server.now,
        )
        ..current = siteSession()
        ..vehicles = [
          for (final id in [1, 2])
            Vehicle(
              id: id,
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
  workspace.calendar = CalendarContext(zone ?? 'UTC', fallback: zone == null);
  final settings =
      currency ??
      CurrencySettings('https://mileaf.example', MemoryCurrencyStore());
  if (currency == null) addTearDown(settings.dispose);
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
          onViewChanged: views?.add,
          timelineSlot: timelineSlot,
          currency: settings,
        ),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return workspace;
}

Future<void> tapChip(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

List<String> activityEventIds(WidgetTester tester) => tester
    .widget<ActivityTimelineSection>(find.byType(ActivityTimelineSection))
    .events
    .map((event) => event.eventId)
    .toList();

Future<void> revealAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('换车后请求失败时旧车曲线、选点与时间线状态立即清除', (tester) async {
    final server = BatteryServer(moment);
    final views = <BatteryHistoryView>[];
    final ws = await pumpBatteryHistory(tester, server, views: views);
    server.failHistory = true;
    ws.select(2);
    await tester.pumpAndSettle();
    expect(find.byType(BatteryHistoryChart), findsNothing);
    expect(views.last.selectedAt, isNull);
    expect(views.last.timelineAvailable, isTrue);
    expect(views.last.to, moment);
  });
  testWidgets('回显截止裁剪曲线，切换窗口失败保留原范围并能重试目标窗口', (tester) async {
    final server = BatteryServer(moment)..asOf = newest;
    final views = <BatteryHistoryView>[];
    await pumpBatteryHistory(tester, server, views: views);
    expect(views.last.to, newest);
    expect(views.last.selectedAt, DateTime.utc(2026, 12, 1, 6));
    server.failHistory = true;
    await tapChip(tester, '近 7 天');
    expect(
      DateTime.parse(server.timelineQueries.last['from']!),
      moment.subtract(const Duration(days: 7)),
    );
    expect(views.last.window, BatteryWindow.recentDay);
    expect(views.last.from, moment.subtract(const Duration(days: 1)));
    expect(
      tester
          .widget<StatusChip>(find.widgetWithText(StatusChip, '近 24 小时'))
          .selected,
      isTrue,
    );
    server.failHistory = false;
    await tapChip(tester, '重试');
    expect(views.last.window, BatteryWindow.recentWeek);
  });
  testWidgets('切换到该时刻缺值的系列不挪到另一个时刻，切回仍保留原样本', (tester) async {
    final server = BatteryServer(moment);
    server.points[1]!.last['usable_soc_pct'] = null;
    final views = <BatteryHistoryView>[];
    await pumpBatteryHistory(tester, server, views: views);
    final selected = tester.widget<MileafModuleCard>(
      find.byKey(const ValueKey('battery-reading')),
    );
    expect(selected.solid, isTrue);
    expect(selected.hue, MileafDataDomain.energy.hue);
    await tapChip(tester, '可用电量');
    final missingAtMoment = tester.widget<MileafModuleCard>(
      find.byKey(const ValueKey('battery-reading')),
    );
    expect(missingAtMoment.solid, isFalse);
    expect(missingAtMoment.hue, isNull);
    expect(views.last.selectedAt, newest);
    expect(views.last.selectedValue, isNull);
    expect(find.textContaining('该时刻没有记录'), findsWidgets);
    await tapChip(tester, '仪表电量');
    expect(views.last.selectedAt, newest);
    expect(views.last.selectedValue, 48);
  });
  for (final status in ['unsupported', 'insufficient_data']) {
    testWidgets('电量响应 $status 不混同于无记录', (tester) async {
      final server = BatteryServer(moment)
        ..status = status
        ..points = {};
      await pumpBatteryHistory(tester, server);
      expect(
        find.textContaining(status == 'unsupported' ? '暂不支持电量历史' : '样本不足'),
        findsOneWidget,
      );
      expect(find.text('这段时间没有电量记录'), findsNothing);
    });
  }
  testWidgets('断点清单截断后不跨未知覆盖连线', (tester) async {
    final server = BatteryServer(moment)
      ..gaps = {'items': [], 'truncated': true};
    await pumpBatteryHistory(tester, server);
    final chart = tester.widget<BatteryHistoryChart>(
      find.byType(BatteryHistoryChart),
    );
    expect(chart.series.runs.map((run) => run.length), [1, 1, 1]);
  });
  testWidgets('默认近 24 小时：请求区间、主读数与选中时刻正确', (tester) async {
    final server = BatteryServer(moment);
    await pumpBatteryHistory(tester, server);
    expect(server.lastQuery!['from'], '2026-11-30T13:00:00.000Z');
    expect(server.lastQuery!['to'], '2026-12-01T13:00:00.000Z');
    expect(server.lastQuery!['tz'], 'UTC');
    expect(server.lastQuery!['max_points'], '480');
    expect(find.text('电量与活动'), findsOneWidget);
    expect(find.text('近 24 小时'), findsOneWidget);
    expect(find.text('仪表电量'), findsOneWidget);
    expect(find.textContaining('48'), findsWidgets);
    expect(find.textContaining('12月1日 12:00'), findsWidgets);
    expect(find.text('历史观测，非实时'), findsOneWidget);
    expect(find.byKey(const ValueKey('battery-history-chart')), findsOneWidget);
  });

  testWidgets('切换近 7 天与近 30 天重新查询并保留同一观测时刻', (tester) async {
    final server = BatteryServer(moment);
    final views = <BatteryHistoryView>[];
    await pumpBatteryHistory(tester, server, views: views);
    expect(views.last.selectedAt, newest);
    await tapChip(tester, '近 7 天');
    expect(server.historyCalls, 2);
    expect(server.lastQuery!['from'], '2026-11-24T13:00:00.000Z');
    expect(views.last.window, BatteryWindow.recentWeek);
    expect(views.last.selectedAt, newest);
    await tapChip(tester, '近 30 天');
    expect(server.historyCalls, 3);
    expect(server.lastQuery!['from'], '2026-11-01T13:00:00.000Z');
    expect(views.last.selectedAt, newest);
    expect(find.textContaining('12月1日 12:00'), findsWidgets);
  });

  testWidgets('四个系列各取自己字段，切换不重新请求也不串值', (tester) async {
    final server = BatteryServer(moment);
    final views = <BatteryHistoryView>[];
    await pumpBatteryHistory(tester, server, views: views);
    await tapChip(tester, '可用电量');
    expect(views.last.metric, BatteryMetric.usable);
    expect(find.textContaining('45'), findsWidgets);
    expect(find.textContaining('48'), findsNothing);
    await tapChip(tester, '额定续航');
    expect(find.textContaining('401'), findsWidgets);
    expect(find.textContaining('45'), findsNothing);
    await tapChip(tester, '理想续航');
    expect(find.textContaining('380'), findsWidgets);
    expect(server.historyCalls, 1);
  });

  testWidgets('断点只由服务端 gaps 决定，曲线分段不连线', (tester) async {
    final server = BatteryServer(moment)
      ..gaps = const {
        'items': [
          {
            'started_at': '2026-12-01T06:00:00Z',
            'ended_at': '2026-12-01T08:00:00Z',
          },
        ],
        'truncated': false,
      };
    await pumpBatteryHistory(tester, server);
    final chart = tester.widget<BatteryHistoryChart>(
      find.byKey(const ValueKey('battery-history-chart')),
    );
    expect(chart.series.runs.map((run) => run.length).toList(), [2, 1]);
  });

  testWidgets('truncated 明确提示覆盖不完整', (tester) async {
    final server = BatteryServer(moment)
      ..gaps = const {'items': <Object>[], 'truncated': true};
    await pumpBatteryHistory(tester, server);
    expect(find.textContaining('覆盖不完整'), findsOneWidget);
  });

  testWidgets('单点只读值，步进不可用', (tester) async {
    final server = BatteryServer(moment)
      ..points = {
        1: [
          point(
            '2026-12-01T12:00:00Z',
            soc: 48,
            usable: 45,
            rated: 401,
            ideal: 380,
          ),
        ],
      };
    await pumpBatteryHistory(tester, server);
    expect(find.text('只有一个观测点，只显示该时刻的读数'), findsOneWidget);
    expect(
      find.bySemanticsLabel(MileafChartGrammar.previousStep),
      findsNothing,
    );
    expect(find.bySemanticsLabel(MileafChartGrammar.nextStep), findsNothing);
    expect(find.byKey(const ValueKey('battery-history-chart')), findsOneWidget);
  });

  testWidgets('无记录给出空态，不画空图', (tester) async {
    final server = BatteryServer(moment)..points = {1: const []};
    await pumpBatteryHistory(tester, server);
    expect(find.textContaining('没有电量记录'), findsOneWidget);
    expect(find.byKey(const ValueKey('battery-history-chart')), findsNothing);
  });

  testWidgets('真实零值照常显示，缺字段系列保持中性说明', (tester) async {
    final server = BatteryServer(moment)
      ..points = {
        1: [point('2026-12-01T12:00:00Z', soc: 0)],
      }
      ..coverage = const {
        'usable_soc_pct': {
          'candidate': 1,
          'valid': 0,
          'status': 'insufficient_data',
        },
      };
    await pumpBatteryHistory(tester, server);
    final reading = tester.widget<MileafModuleCard>(
      find.byKey(const ValueKey('battery-reading')),
    );
    expect(reading.solid, isTrue, reason: '真实 0% 是有效读数');
    expect(reading.hue, MileafDataDomain.energy.hue);
    expect(find.textContaining('0%'), findsWidgets);
    await tapChip(tester, '可用电量');
    expect(find.textContaining('没有可用记录'), findsOneWidget);
    expect(find.byKey(const ValueKey('battery-history-chart')), findsNothing);
    expect(find.byKey(const ValueKey('battery-reading')), findsNothing);
  });

  testWidgets('首次请求失败可重试，重试成功后出图', (tester) async {
    final server = BatteryServer(moment)..failHistory = true;
    await pumpBatteryHistory(tester, server);
    expect(find.textContaining('没能读取'), findsOneWidget);
    server.failHistory = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('battery-history-chart')), findsOneWidget);
  });

  testWidgets('已有数据后刷新失败保留曲线，只提示局部失败', (tester) async {
    final server = BatteryServer(moment);
    await pumpBatteryHistory(tester, server);
    server.failHistory = true;
    await tester.tap(find.byTooltip('刷新电量历史'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('battery-history-chart')), findsOneWidget);
    expect(find.textContaining('没能读取'), findsOneWidget);
  });

  testWidgets('旧站点不支持时不出历史请求，给出明确说明', (tester) async {
    final server = BatteryServer(moment)..meta = const {};
    await pumpBatteryHistory(tester, server);
    expect(find.textContaining('当前站点暂不支持电量历史'), findsOneWidget);
    expect(server.historyCalls, 0);
  });

  testWidgets('只有时间线能力时：仍可换窗口并加载内建活动，电量历史明确不可用', (tester) async {
    final server = BatteryServer(moment)
      ..meta = ownerMeta(features: const {'activity_timeline': true})
      ..timelineItems = [
        activityEvent(
          kind: 'drive',
          eventId: 'timeline-only-drive',
          recordId: 5,
          startedAt: '2026-12-01T06:00:00Z',
          endedAt: '2026-12-01T07:00:00Z',
          intersectionStart: '2026-12-01T06:00:00Z',
          intersectionEnd: '2026-12-01T07:00:00Z',
        ),
      ];
    final views = <BatteryHistoryView>[];
    await pumpBatteryHistory(tester, server, views: views);
    expect(find.textContaining('当前站点暂不支持电量历史'), findsOneWidget);
    expect(find.byType(ActivityTimelineSection), findsOneWidget);
    expect(
      find.byKey(const ValueKey('activity-event-timeline-only-drive')),
      findsOneWidget,
    );
    expect(find.textContaining('选择事件，可在电量曲线'), findsNothing);
    await tester.ensureVisible(find.text('行程 5').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('行程 5').first);
    await tester.pumpAndSettle();
    expect(find.text('已在曲线高亮'), findsNothing);
    expect(server.historyCalls, 0);
    expect(server.timelineCalls, 1);
    expect(find.text('近 24 小时'), findsOneWidget);
    expect(find.text('仪表电量'), findsNothing);
    expect(views.last.timelineAvailable, isTrue);
    expect(views.last.from, moment.subtract(const Duration(hours: 24)));
    expect(views.last.to, moment);
    await tapChip(tester, '近 7 天');
    expect(server.historyCalls, 0);
    expect(server.timelineCalls, 2);
    expect(server.timelineQueries.last['from'], '2026-11-24T13:00:00.000Z');
    expect(server.timelineQueries.last['to'], '2026-12-01T13:00:00.000Z');
    expect(views.last.window, BatteryWindow.recentWeek);
    expect(views.last.from, moment.subtract(const Duration(days: 7)));
    expect(find.byType(ActivityTimelineSection), findsOneWidget);
  });

  testWidgets('时区不可读时回退 UTC 并提示，请求仍带 UTC', (tester) async {
    final server = BatteryServer(moment);
    await pumpBatteryHistory(tester, server, zone: null);
    expect(server.lastQuery!['tz'], 'UTC');
    expect(find.textContaining('无法读取手机时区'), findsOneWidget);
  });

  testWidgets('事件原始与裁剪时间按手机时区显示，不误标本地同日事件', (tester) async {
    final server = BatteryServer(moment)
      ..timelineItems = [
        activityEvent(
          kind: 'drive',
          eventId: 'drive-local-cross',
          recordId: 501,
          startedAt: '2026-11-30T23:00:00Z',
          endedAt: '2026-12-01T01:00:00Z',
          intersectionStart: '2026-11-30T23:00:00Z',
          intersectionEnd: '2026-12-01T01:00:00Z',
        ),
        activityEvent(
          kind: 'charging_session',
          eventId: 'charge-clip-local',
          recordId: 502,
          startedAt: '2026-11-30T12:00:00Z',
          endedAt: '2026-11-30T13:30:00Z',
          intersectionStart: '2026-11-30T13:00:00Z',
          intersectionEnd: '2026-11-30T13:30:00Z',
        ),
      ];
    await pumpBatteryHistory(tester, server, zone: 'Asia/Shanghai');
    expect(find.textContaining('12月1日 07:00 – 12月1日 09:00'), findsOneWidget);
    expect(find.byKey(const ValueKey('activity-day-12-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('activity-day-11-30')), findsOneWidget);
    expect(find.textContaining('11月30日 23:00'), findsNothing);
    expect(find.text('跨日'), findsNothing);
    expect(find.textContaining('11月30日 20:00 – 11月30日 21:30'), findsOneWidget);
    expect(find.textContaining('11月30日 21:00 – 11月30日 21:30'), findsOneWidget);
    expect(find.textContaining('11月30日 12:00'), findsNothing);
  });

  testWidgets('切车隔离旧结果，请求落到新车', (tester) async {
    final server = BatteryServer(moment)
      ..points = {
        1: defaultPoints(),
        2: [
          point(
            '2026-12-01T11:00:00Z',
            soc: 21,
            usable: 19,
            rated: 300,
            ideal: 280,
          ),
        ],
      };
    final workspace = await pumpBatteryHistory(tester, server);
    expect(server.paths, contains('/v1/vehicles/1/battery-history'));
    workspace.select(2);
    await tester.pumpAndSettle();
    expect(server.paths, contains('/v1/vehicles/2/battery-history'));
    expect(find.textContaining('21'), findsWidgets);
    expect(find.textContaining('48'), findsNothing);
  });

  testWidgets('读图：轻点选最近观测点，时间线接入位可联动选中时刻', (tester) async {
    final server = BatteryServer(moment);
    late BatteryHistoryLink link;
    await pumpBatteryHistory(
      tester,
      server,
      timelineSlot: (context, wired) {
        link = wired;
        return TextButton(
          onPressed: () => wired.selectTime(earliest),
          child: const Text('跳到最早观测'),
        );
      },
    );
    final chart = find.byKey(const ValueKey('battery-history-chart'));
    final origin = tester.getTopLeft(chart);
    final width = tester.getSize(chart).width;
    // 先点在 06:00 的观测点（24 小时窗内约 0.71 处），确认选中的不是最早那一点。
    await tester.tapAt(origin + Offset(width * 0.7, 40));
    await tester.pumpAndSettle();
    expect(find.textContaining('12月1日 06:00'), findsWidgets);
    expect(link.view!.selectedAt, isNot(earliest));
    await tester.ensureVisible(find.text('跳到最早观测'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('跳到最早观测'));
    await tester.pumpAndSettle();
    expect(link.view!.selectedAt, earliest);
  });

  testWidgets('轻点与拖动曲线只更新本地选点，不重新请求活动或电量', (tester) async {
    final server = BatteryServer(moment)
      ..timelineItems = [
        activityEvent(
          kind: 'drive',
          eventId: 'local-select-drive',
          recordId: 12,
          startedAt: '2026-12-01T01:00:00.000Z',
          endedAt: '2026-12-01T10:00:00.000Z',
          intersectionStart: '2026-12-01T01:00:00.000Z',
          intersectionEnd: '2026-12-01T10:00:00.000Z',
        ),
      ];
    final views = <BatteryHistoryView>[];
    await pumpBatteryHistory(tester, server, views: views);
    expect(server.historyCalls, 1);
    expect(server.timelineCalls, 1);
    final initial = views.last.selectedAt!;
    final chart = find.byKey(const ValueKey('battery-history-chart'));
    final origin = tester.getTopLeft(chart);
    final width = tester.getSize(chart).width;

    await tester.tapAt(origin + Offset(width * 0.6, 40));
    await tester.pumpAndSettle();
    final tapped = views.last.selectedAt!;
    expect(tapped, isNot(initial));
    expect(server.historyCalls, 1);
    expect(server.timelineCalls, 1);
    expect(find.textContaining('选点处有 1 条已加载活动与之相交'), findsOneWidget);

    final gesture = await tester.startGesture(origin + Offset(width * 0.7, 40));
    await gesture.moveBy(Offset(width * 0.1, 0));
    await tester.pump();
    await gesture.moveBy(Offset(width * 0.05, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(views.last.selectedAt, isNot(tapped));
    expect(server.historyCalls, 1);
    expect(server.timelineCalls, 1);
    expect(find.text('已加载的活动里，没有与这个时刻相交的事件。'), findsOneWidget);
  });

  testWidgets('加载中显示进度线', (tester) async {
    final server = BatteryServer(moment)..gate = Completer<void>();
    await pumpBatteryHistory(tester, server, settle: false);
    await tester.pump();
    expect(find.byType(MileafProgressLine), findsOneWidget);
    server.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(MileafProgressLine), findsNothing);
    expect(find.byKey(const ValueKey('battery-history-chart')), findsOneWidget);
  });

  testWidgets('360 宽、200% 大字、深色可渲染', (tester) async {
    final server = BatteryServer(moment)
      ..timelineItems = [
        activityEvent(
          kind: 'drive',
          eventId: 'large-text-drive',
          recordId: 14,
          startedAt: '2026-11-30T23:00:00.000Z',
          endedAt: '2026-12-01T01:00:00.000Z',
          intersectionStart: '2026-11-30T23:00:00.000Z',
          intersectionEnd: '2026-12-01T01:00:00.000Z',
        ),
      ];
    await pumpBatteryHistory(
      tester,
      server,
      size: const Size(360, 800),
      textScale: 2,
      brightness: Brightness.dark,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('电量与活动'), findsOneWidget);
    expect(find.textContaining('行程 14'), findsNWidgets(2));
    expect(find.textContaining('11月30日 23:00 – 12月1日 01:00'), findsNWidgets(2));
  });

  testWidgets('五类活动按自然日分组，跨日事件在每个相交日出现并保留原始起止', (tester) async {
    final server = BatteryServer(moment)
      ..timelineItems = [
        activityEvent(
          kind: 'drive',
          eventId: 'drive-cross',
          recordId: 11,
          startedAt: '2026-11-30T23:00:00Z',
          endedAt: '2026-12-01T01:00:00Z',
          intersectionStart: '2026-11-30T23:00:00Z',
          intersectionEnd: '2026-12-01T01:00:00Z',
        ),
        activityEvent(
          kind: 'charging_session',
          eventId: 'charge-1',
          recordId: 12,
          startedAt: '2026-12-01T01:00:00Z',
          endedAt: '2026-12-01T02:30:00Z',
          intersectionStart: '2026-12-01T01:00:00Z',
          intersectionEnd: '2026-12-01T02:30:00Z',
        ),
        activityEvent(
          kind: 'state_segment',
          state: 'online',
          eventId: 'online-1',
          startedAt: '2026-12-01T02:30:00Z',
          endedAt: '2026-12-01T03:00:00Z',
          intersectionStart: '2026-12-01T02:30:00Z',
          intersectionEnd: '2026-12-01T03:00:00Z',
        ),
        activityEvent(
          kind: 'state_segment',
          state: 'asleep',
          eventId: 'asleep-1',
          startedAt: '2026-12-01T03:00:00Z',
          endedAt: '2026-12-01T04:00:00Z',
          intersectionStart: '2026-12-01T03:00:00Z',
          intersectionEnd: '2026-12-01T04:00:00Z',
        ),
        activityEvent(
          kind: 'state_segment',
          state: 'offline',
          eventId: 'offline-1',
          startedAt: '2026-12-01T04:00:00Z',
          endedAt: '2026-12-01T05:00:00Z',
          intersectionStart: '2026-12-01T04:00:00Z',
          intersectionEnd: '2026-12-01T05:00:00Z',
        ),
        activityEvent(
          kind: 'drive',
          eventId: 'drive-clipped',
          recordId: 20,
          startedAt: '2026-11-30T12:00:00Z',
          endedAt: '2026-11-30T20:00:00Z',
          intersectionStart: '2026-11-30T13:00:00Z',
          intersectionEnd: '2026-11-30T20:00:00Z',
        ),
        activityEvent(
          kind: 'charging_session',
          eventId: 'charge-clipped',
          recordId: 21,
          startedAt: '2026-12-01T12:00:00Z',
          endedAt: '2026-12-01T14:00:00Z',
          intersectionStart: '2026-12-01T12:00:00Z',
          intersectionEnd: '2026-12-01T13:00:00Z',
        ),
      ];
    await pumpBatteryHistory(tester, server);
    expect(activityEventIds(tester), [
      'drive-cross',
      'charge-1',
      'online-1',
      'asleep-1',
      'offline-1',
      'drive-clipped',
      'charge-clipped',
    ]);
    expect(
      tester
          .widget<ActivityTimelineSection>(find.byType(ActivityTimelineSection))
          .events
          .map(activityKindOf),
      [
        ActivityKind.drive,
        ActivityKind.charging,
        ActivityKind.online,
        ActivityKind.asleep,
        ActivityKind.offline,
        ActivityKind.drive,
        ActivityKind.charging,
      ],
    );
    expect(activityKindHue(ActivityKind.offline), MileafHue.mutedPlum);
    final dec1 = find.byKey(const ValueKey('activity-day-12-1'));
    final nov30 = find.byKey(const ValueKey('activity-day-11-30'));
    expect(dec1, findsOneWidget);
    expect(nov30, findsOneWidget);
    expect(tester.getTopLeft(dec1).dy, lessThan(tester.getTopLeft(nov30).dy));
    Finder inDay(Finder day, String eventId) => find.descendant(
      of: day,
      matching: find.byKey(ValueKey('activity-event-$eventId')),
    );
    expect(inDay(dec1, 'drive-cross'), findsOneWidget);
    expect(inDay(nov30, 'drive-cross'), findsOneWidget);
    expect(inDay(dec1, 'charge-1'), findsOneWidget);
    expect(inDay(nov30, 'charge-1'), findsNothing);
    expect(
      tester.getTopLeft(inDay(dec1, 'drive-cross')).dy,
      lessThan(tester.getTopLeft(inDay(dec1, 'charge-1')).dy),
    );
    expect(
      find.descendant(of: dec1, matching: find.text('6 条活动')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: nov30, matching: find.text('2 条活动')),
      findsOneWidget,
    );
    expect(find.text('跨日'), findsNWidgets(2));
    expect(find.text('始于窗口之前'), findsOneWidget);
    expect(find.text('止于窗口之后'), findsOneWidget);
    expect(find.textContaining('11月30日 23:00 – 12月1日 01:00'), findsNWidgets(2));
    expect(find.textContaining('11月30日 12:00'), findsWidgets);
    expect(find.textContaining('11月30日 13:00'), findsWidgets);
    expect(find.textContaining('12月1日 14:00'), findsWidgets);
    final chart = tester.widget<BatteryHistoryChart>(
      find.byKey(const ValueKey('battery-history-chart')),
    );
    final bands = {for (final band in chart.activityBands) band.eventId: band};
    expect(bands['drive-clipped']!.start, DateTime.utc(2026, 11, 30, 13));
    expect(bands['charge-clipped']!.end, DateTime.utc(2026, 12, 1, 13));
  });

  testWidgets('同一时刻的重叠活动全部保留，选点提示交集并用分泳道事件带表达', (tester) async {
    final server = BatteryServer(moment)
      ..timelineItems = [
        activityEvent(
          kind: 'drive',
          eventId: 'overlap-drive',
          recordId: 31,
          startedAt: '2026-12-01T11:00:00Z',
          endedAt: '2026-12-01T12:30:00Z',
          intersectionStart: '2026-12-01T11:00:00Z',
          intersectionEnd: '2026-12-01T12:30:00Z',
        ),
        activityEvent(
          kind: 'charging_session',
          eventId: 'overlap-charge',
          recordId: 32,
          startedAt: '2026-12-01T11:30:00Z',
          endedAt: '2026-12-01T12:30:00Z',
          intersectionStart: '2026-12-01T11:30:00Z',
          intersectionEnd: '2026-12-01T12:30:00Z',
        ),
        activityEvent(
          kind: 'state_segment',
          state: 'online',
          eventId: 'overlap-online',
          startedAt: '2026-12-01T11:45:00Z',
          endedAt: '2026-12-01T12:15:00Z',
          intersectionStart: '2026-12-01T11:45:00Z',
          intersectionEnd: '2026-12-01T12:15:00Z',
        ),
      ];
    await pumpBatteryHistory(tester, server);
    expect(activityEventIds(tester), [
      'overlap-drive',
      'overlap-charge',
      'overlap-online',
    ]);
    expect(find.text('选点处有 3 条已加载活动与之相交。'), findsOneWidget);
    expect(find.text('同一时刻可以相交多个事件。'), findsOneWidget);
    expect(find.text('图下事件带'), findsOneWidget);
    var chart = tester.widget<BatteryHistoryChart>(
      find.byKey(const ValueKey('battery-history-chart')),
    );
    expect(chart.activityBands.map((band) => band.eventId).toList(), [
      'overlap-drive',
      'overlap-charge',
      'overlap-online',
    ]);
    expect(chart.activityBands.map((band) => band.lane).toList(), [0, 1, 2]);
    chart.onSelect(DateTime.utc(2026, 12, 1, 4));
    await tester.pumpAndSettle();
    expect(find.text('已加载的活动里，没有与这个时刻相交的事件。'), findsOneWidget);
    expect(find.text('同一时刻可以相交多个事件。'), findsNothing);
    chart = tester.widget<BatteryHistoryChart>(
      find.byKey(const ValueKey('battery-history-chart')),
    );
    chart.onSelect(DateTime.utc(2026, 12, 1, 12));
    await tester.pumpAndSettle();
    expect(find.textContaining('选点 12月1日 12:00 的已加载活动'), findsOneWidget);
    expect(find.text('选点处有 3 条已加载活动与之相交。'), findsOneWidget);
  });

  testWidgets('点击活动高亮曲线；行程与充电详情往返后保留选点、事件与滚动位置', (tester) async {
    final server = BatteryServer(moment)
      ..timelineItems = [
        activityEvent(
          kind: 'drive',
          eventId: 'drive-1',
          recordId: 5,
          startedAt: '2026-12-01T02:00:00Z',
          endedAt: '2026-12-01T03:00:00Z',
          intersectionStart: '2026-12-01T02:00:00Z',
          intersectionEnd: '2026-12-01T03:00:00Z',
        ),
        activityEvent(
          kind: 'charging_session',
          eventId: 'charge-1',
          recordId: 3,
          startedAt: '2026-12-01T04:00:00Z',
          endedAt: '2026-12-01T05:00:00Z',
          intersectionStart: '2026-12-01T04:00:00Z',
          intersectionEnd: '2026-12-01T05:00:00Z',
        ),
      ];
    final views = <BatteryHistoryView>[];
    await pumpBatteryHistory(tester, server, views: views);
    final before = views.last;
    final chartFinder = find.byKey(const ValueKey('battery-history-chart'));
    expect(
      tester.widget<BatteryHistoryChart>(chartFinder).highlightedEventId,
      isNull,
    );
    await tester.ensureVisible(find.text('行程 5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('行程 5'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<BatteryHistoryChart>(chartFinder).highlightedEventId,
      'drive-1',
    );
    expect(find.text('已在曲线高亮'), findsOneWidget);
    expect(find.text('已在曲线高亮 行程 5 的时间范围：02:00–03:00'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('activity-detail-drive-1')),
    );
    await tester.pumpAndSettle();
    final scroll = tester
        .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .controller!;
    final driveOffset = scroll.offset;
    expect(driveOffset, greaterThan(0));
    await tester.tap(find.byKey(const ValueKey('activity-detail-drive-1')));
    await tester.pumpAndSettle();
    expect(find.byType(DriveDetailPage), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(DriveDetailPage), findsNothing);
    expect(scroll.offset, driveOffset);
    expect(views.last.window, before.window);
    expect(views.last.from, before.from);
    expect(views.last.to, before.to);
    expect(views.last.selectedAt, before.selectedAt);
    expect(
      tester.widget<BatteryHistoryChart>(chartFinder).selectedAt,
      before.selectedAt,
    );
    expect(
      tester.widget<BatteryHistoryChart>(chartFinder).highlightedEventId,
      'drive-1',
    );
    await tester.ensureVisible(find.text('充电 3'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('充电 3'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<BatteryHistoryChart>(chartFinder).highlightedEventId,
      'charge-1',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('activity-detail-charge-1')),
    );
    await tester.pumpAndSettle();
    final chargeOffset = scroll.offset;
    await tester.tap(find.byKey(const ValueKey('activity-detail-charge-1')));
    await tester.pumpAndSettle();
    expect(find.byType(ChargingDetailPage), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ChargingDetailPage), findsNothing);
    expect(scroll.offset, chargeOffset);
    expect(views.last.from, before.from);
    expect(views.last.to, before.to);
    expect(views.last.selectedAt, before.selectedAt);
    expect(
      tester.widget<BatteryHistoryChart>(chartFinder).highlightedEventId,
      'charge-1',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('activity-clear-highlight')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('activity-clear-highlight')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<BatteryHistoryChart>(chartFinder).highlightedEventId,
      isNull,
    );
    expect(find.text('已在曲线高亮'), findsNothing);
  });

  testWidgets('分页跨页去重并保留服务端顺序；加载更多失败原位重试，未加载完整不宣称无活动', (tester) async {
    final duplicateOnline = activityEvent(
      kind: 'state_segment',
      state: 'online',
      eventId: 'page1-online',
      startedAt: '2026-12-01T03:00:00Z',
      endedAt: '2026-12-01T04:00:00Z',
      intersectionStart: '2026-12-01T03:00:00Z',
      intersectionEnd: '2026-12-01T04:00:00Z',
    );
    final server = BatteryServer(moment)
      ..timelinePages = {
        '': [
          activityEvent(
            kind: 'drive',
            eventId: 'page1-drive',
            recordId: 1,
            startedAt: '2026-12-01T02:00:00Z',
            endedAt: '2026-12-01T03:00:00Z',
            intersectionStart: '2026-12-01T02:00:00Z',
            intersectionEnd: '2026-12-01T03:00:00Z',
          ),
          duplicateOnline,
        ],
        'cursor-2': [
          duplicateOnline,
          activityEvent(
            kind: 'charging_session',
            eventId: 'page2-charge',
            recordId: 2,
            startedAt: '2026-12-01T04:00:00Z',
            endedAt: '2026-12-01T05:00:00Z',
            intersectionStart: '2026-12-01T04:00:00Z',
            intersectionEnd: '2026-12-01T05:00:00Z',
          ),
          activityEvent(
            kind: 'state_segment',
            state: 'asleep',
            eventId: 'page2-asleep',
            startedAt: '2026-12-01T04:00:00Z',
            endedAt: '2026-12-01T05:00:00Z',
            intersectionStart: '2026-12-01T04:00:00Z',
            intersectionEnd: '2026-12-01T05:00:00Z',
          ),
        ],
        'cursor-3': [
          activityEvent(
            kind: 'drive',
            eventId: 'page3-drive',
            recordId: 3,
            startedAt: '2026-12-01T07:00:00Z',
            endedAt: '2026-12-01T08:00:00Z',
            intersectionStart: '2026-12-01T07:00:00Z',
            intersectionEnd: '2026-12-01T08:00:00Z',
          ),
        ],
      }
      ..timelinePageCursors = {
        '': 'cursor-2',
        'cursor-2': 'cursor-3',
        'cursor-3': null,
      };
    await pumpBatteryHistory(tester, server);
    expect(activityEventIds(tester), ['page1-drive', 'page1-online']);
    expect(server.timelineCalls, 1);
    expect(server.timelineQueries.single['limit'], '20');
    expect(server.timelineQueries.single['cursor'], isNull);
    expect(find.text('还可以继续加载更早的活动；加载完整前，不能据此判断这段时间没有活动。'), findsOneWidget);
    expect(find.text('加载更多活动'), findsOneWidget);
    expect(find.text('已加载的活动里没有与这个时刻相交的事件；活动尚未加载完整。'), findsOneWidget);
    server.failTimelineMore = true;
    await tester.ensureVisible(find.text('加载更多活动'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('加载更多活动'));
    await tester.pumpAndSettle();
    expect(server.timelineCalls, 2);
    expect(server.timelineQueries.last['cursor'], 'cursor-2');
    expect(activityEventIds(tester), ['page1-drive', 'page1-online']);
    expect(find.text('已加载的活动仍然保留，可以重试加载更多。'), findsOneWidget);
    expect(find.text('重试加载更多'), findsOneWidget);
    server.failTimelineMore = false;
    await tester.tap(find.text('重试加载更多'));
    await tester.pumpAndSettle();
    expect(server.timelineCalls, 3);
    expect(server.timelineQueries.last['cursor'], 'cursor-2');
    expect(activityEventIds(tester), [
      'page1-drive',
      'page1-online',
      'page2-charge',
      'page2-asleep',
    ]);
    expect(find.text('4 条活动'), findsOneWidget);
    expect(find.text('加载更多活动'), findsOneWidget);
    await tester.ensureVisible(find.text('加载更多活动'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('加载更多活动'));
    await tester.pumpAndSettle();
    expect(server.timelineCalls, 4);
    expect(server.timelineQueries.last['cursor'], 'cursor-3');
    expect(activityEventIds(tester), [
      'page1-drive',
      'page1-online',
      'page2-charge',
      'page2-asleep',
      'page3-drive',
    ]);
    expect(find.text('5 条活动'), findsOneWidget);
    expect(find.text('加载更多活动'), findsNothing);
    expect(find.text('已加载的活动里，没有与这个时刻相交的事件。'), findsOneWidget);
  });

  testWidgets('活动时间线独立失败可重试；刷新失败保留已加载活动', (tester) async {
    final server = BatteryServer(moment)
      ..failTimeline = true
      ..timelineItems = [
        activityEvent(
          kind: 'charging_session',
          eventId: 'retry-charge',
          recordId: 7,
          startedAt: '2026-12-01T11:00:00Z',
          endedAt: '2026-12-01T13:00:00Z',
          intersectionStart: '2026-12-01T11:00:00Z',
          intersectionEnd: '2026-12-01T13:00:00Z',
        ),
      ];
    await pumpBatteryHistory(tester, server);
    expect(find.byKey(const ValueKey('battery-history-chart')), findsOneWidget);
    expect(find.text('活动时间线没有加载出来'), findsOneWidget);
    expect(find.text('电量历史仍可查看；可以单独重新加载活动。'), findsOneWidget);
    expect(find.text('活动时间线没有加载出来，暂时不能判断这个时刻的相交活动。'), findsOneWidget);
    expect(server.historyCalls, 1);
    expect(server.timelineCalls, 1);
    server.failTimeline = false;
    await tester.ensureVisible(find.text('重新加载活动'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('重新加载活动'));
    await tester.pumpAndSettle();
    expect(find.text('活动时间线没有加载出来'), findsNothing);
    expect(activityEventIds(tester), ['retry-charge']);
    expect(find.text('充电 7'), findsOneWidget);
    expect(server.historyCalls, 1);
    expect(server.timelineCalls, 2);
    server.failTimeline = true;
    await tester.ensureVisible(find.byTooltip('刷新电量历史'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('刷新电量历史'));
    await tester.pumpAndSettle();
    expect(find.text('活动时间线刷新失败，已保留上次加载的活动。'), findsOneWidget);
    expect(activityEventIds(tester), ['retry-charge']);
    expect(find.byKey(const ValueKey('battery-history-chart')), findsOneWidget);
    expect(server.historyCalls, 2);
    expect(server.timelineCalls, 3);
  });

  testWidgets('电量无记录时仍展示真实活动', (tester) async {
    final server = BatteryServer(moment)
      ..points = {1: const []}
      ..timelineItems = [
        activityEvent(
          kind: 'drive',
          eventId: 'empty-battery-drive',
          recordId: 21,
          startedAt: '2026-12-01T05:00:00Z',
          endedAt: '2026-12-01T07:00:00Z',
          intersectionStart: '2026-12-01T05:00:00Z',
          intersectionEnd: '2026-12-01T07:00:00Z',
        ),
      ];
    await pumpBatteryHistory(tester, server);
    expect(find.textContaining('没有电量记录'), findsOneWidget);
    expect(find.byType(BatteryHistoryChart), findsNothing);
    expect(find.byType(ActivityTimelineSection), findsOneWidget);
    expect(
      find.byKey(const ValueKey('activity-event-empty-battery-drive')),
      findsOneWidget,
    );
    expect(server.timelineCalls, 1);
  });

  testWidgets('电量断点内的事件仍保留真实时间，并在曲线事件带中呈现', (tester) async {
    final server = BatteryServer(moment)
      ..gaps = const {
        'items': [
          {
            'started_at': '2026-12-01T06:00:00Z',
            'ended_at': '2026-12-01T08:00:00Z',
          },
        ],
        'truncated': false,
      }
      ..timelineItems = [
        activityEvent(
          kind: 'charging_session',
          eventId: 'gap-charge',
          recordId: 9,
          startedAt: '2026-12-01T06:30:00Z',
          endedAt: '2026-12-01T07:30:00Z',
          intersectionStart: '2026-12-01T06:30:00Z',
          intersectionEnd: '2026-12-01T07:30:00Z',
        ),
      ];
    await pumpBatteryHistory(tester, server);
    final chart = tester.widget<BatteryHistoryChart>(
      find.byKey(const ValueKey('battery-history-chart')),
    );
    expect(chart.series.runs.map((run) => run.length).toList(), [2, 1]);
    expect(chart.activityBands.single.eventId, 'gap-charge');
    expect(chart.activityBands.single.start, DateTime.utc(2026, 12, 1, 6, 30));
    expect(
      find.byKey(const ValueKey('activity-event-gap-charge')),
      findsOneWidget,
    );
  });

  testWidgets('未结束充电只标未结束，不称正在充电；跨日开放记录在每个相交日出现', (tester) async {
    final server = BatteryServer(moment)
      ..timelineItems = [
        activityEvent(
          kind: 'charging_session',
          eventId: 'ongoing-charge',
          recordId: 7,
          startedAt: '2026-11-30T23:00:00Z',
          endedAt: null,
          intersectionStart: '2026-11-30T23:00:00Z',
          intersectionEnd: '2026-12-01T13:00:00Z',
          status: 'ongoing',
        ),
      ];
    await pumpBatteryHistory(tester, server);
    expect(activityEventIds(tester), ['ongoing-charge']);
    expect(find.text('未结束'), findsNWidgets(2));
    expect(find.text('跨日'), findsNWidgets(2));
    expect(find.text('正在充电'), findsNothing);
    expect(find.text('状态段来自站点记录。未结束只表示记录仍开放，不等同于正在充电。'), findsOneWidget);
    expect(find.textContaining('11月30日 23:00 – 未结束'), findsNWidgets(2));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('activity-day-11-30')),
        matching: find.byKey(const ValueKey('activity-event-ongoing-charge')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('activity-day-12-1')),
        matching: find.byKey(const ValueKey('activity-event-ongoing-charge')),
      ),
      findsOneWidget,
    );
    expect(find.text('选点处有 1 条已加载活动与之相交。'), findsOneWidget);
  });

  testWidgets('仅电量历史能力时保持独立，不请求也不展示活动时间线', (tester) async {
    final server = BatteryServer(moment)
      ..meta = ownerMeta(features: const {'battery_history': true})
      ..timelineItems = [
        activityEvent(
          kind: 'drive',
          eventId: 'not-fetched-drive',
          recordId: 5,
          startedAt: '2026-12-01T06:00:00Z',
          endedAt: '2026-12-01T07:00:00Z',
          intersectionStart: '2026-12-01T06:00:00Z',
          intersectionEnd: '2026-12-01T07:00:00Z',
        ),
      ];
    final views = <BatteryHistoryView>[];
    await pumpBatteryHistory(tester, server, views: views);
    expect(find.byKey(const ValueKey('battery-history-chart')), findsOneWidget);
    expect(server.historyCalls, 1);
    expect(server.timelineCalls, 0);
    expect(find.byType(ActivityTimelineSection), findsNothing);
    expect(find.text('活动时间线'), findsNothing);
    expect(find.text('图下事件带'), findsNothing);
    expect(views.last.timelineAvailable, isFalse);
  });

  testWidgets('换窗口丢弃旧游标与仍在路上的活动页，不覆盖新窗口结果', (tester) async {
    final gate = Completer<void>();
    final server = BatteryServer(moment)
      ..timelinePages = {
        '': [
          activityEvent(
            kind: 'drive',
            eventId: 'old-first',
            recordId: 1,
            startedAt: '2026-12-01T02:00:00Z',
            endedAt: '2026-12-01T03:00:00Z',
            intersectionStart: '2026-12-01T02:00:00Z',
            intersectionEnd: '2026-12-01T03:00:00Z',
          ),
        ],
        'old-next': [
          activityEvent(
            kind: 'drive',
            eventId: 'old-page-two',
            recordId: 2,
            startedAt: '2026-12-01T08:00:00Z',
            endedAt: '2026-12-01T09:00:00Z',
            intersectionStart: '2026-12-01T08:00:00Z',
            intersectionEnd: '2026-12-01T09:00:00Z',
          ),
        ],
      }
      ..timelinePageCursors = {'': 'old-next', 'old-next': null};
    await pumpBatteryHistory(tester, server);
    expect(activityEventIds(tester), ['old-first']);
    server.timelineGate = gate;
    await tester.ensureVisible(find.text('加载更多活动'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('加载更多活动'));
    for (var i = 0; i < 20 && server.timelineCalls < 2; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(server.timelineCalls, 2);
    expect(server.timelineQueries.last['cursor'], 'old-next');
    server.timelineGate = null;
    server.timelinePages = null;
    server.timelinePageCursors = null;
    server.timelineItems = [
      activityEvent(
        kind: 'drive',
        eventId: 'week-current',
        recordId: 3,
        startedAt: '2026-11-26T02:00:00Z',
        endedAt: '2026-11-26T03:00:00Z',
        intersectionStart: '2026-11-26T02:00:00Z',
        intersectionEnd: '2026-11-26T03:00:00Z',
      ),
    ];
    await tester.ensureVisible(find.text('近 7 天'));
    await tester.tap(find.text('近 7 天'));
    for (var i = 0; i < 40 && server.timelineCalls < 3; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(server.timelineCalls, 3);
    await tester.pumpAndSettle();
    expect(server.timelineQueries.last['from'], '2026-11-24T13:00:00.000Z');
    expect(server.timelineQueries.last['cursor'], isNull);
    expect(activityEventIds(tester), ['week-current']);
    gate.complete();
    await tester.pumpAndSettle();
    expect(activityEventIds(tester), ['week-current']);
    expect(
      find.byKey(const ValueKey('activity-event-old-page-two')),
      findsNothing,
    );
    expect(find.text('加载更多活动'), findsNothing);
  });

  testWidgets('不支持之后刷新失败可重试恢复', (tester) async {
    final server = BatteryServer(moment)..status = 'unsupported';
    await pumpBatteryHistory(tester, server);
    server.failHistory = true;
    await tester.tap(find.byTooltip('刷新电量历史'));
    await tester.pumpAndSettle();
    expect(find.text('没能读取电量历史'), findsOneWidget);
    server.failHistory = false;
    server.status = null;
    await tapChip(tester, '重试');
    expect(find.byType(BatteryHistoryChart), findsOneWidget);
  });

  testWidgets('电量请求未返回时活动可独立阅读', (tester) async {
    final gate = Completer<void>();
    final server = BatteryServer(moment)..gate = gate;
    await pumpBatteryHistory(tester, server, settle: false);
    await tester.pump();
    final visible = find.text('这段时间没有活动记录').evaluate().isNotEmpty;
    gate.complete();
    await tester.pumpAndSettle();
    expect(visible, isTrue);
    expect(server.timelineCalls, 1);
  });

  testWidgets('活动实际截止外不声称无活动，翻页沿用游标绑定的原请求', (tester) async {
    final server = BatteryServer(moment)
      ..timelineAsOf = newest
      ..timelineNextCursor = 'more'
      ..timelineItems = [
        activityEvent(
          kind: 'drive',
          eventId: 'drive:1',
          startedAt: ownerStart,
          endedAt: '2026-12-01T02:00:00Z',
          intersectionStart: ownerStart,
          intersectionEnd: '2026-12-01T02:00:00Z',
        ),
      ];
    await pumpBatteryHistory(tester, server);
    await tapChip(tester, '加载更多活动');
    expect(DateTime.parse(server.timelineQueries.last['to']!), moment);
    expect(find.textContaining('活动范围'), findsOneWidget);
    expect(find.textContaining('尚未加载完整'), findsOneWidget);
    expect(find.text('已加载的活动里，没有与这个时刻相交的事件。'), findsNothing);
  });

  testWidgets('活动刷新失败保留原分页范围，不能把旧游标交给新窗口', (tester) async {
    final server = BatteryServer(moment)
      ..timelineNextCursor = 'more'
      ..timelineItems = [
        activityEvent(
          kind: 'drive',
          eventId: 'drive:1',
          startedAt: ownerStart,
          endedAt: '2026-12-01T02:00:00Z',
          intersectionStart: ownerStart,
          intersectionEnd: '2026-12-01T02:00:00Z',
        ),
      ];
    await pumpBatteryHistory(tester, server);
    final first = server.timelineQueries.single;
    server.now = moment.add(const Duration(minutes: 10));
    server.failTimeline = true;
    await tester.tap(find.byTooltip('刷新电量历史'));
    await tester.pumpAndSettle();
    server.failTimeline = false;
    await tapChip(tester, '加载更多活动');
    expect(server.timelineQueries.last, {...first, 'cursor': 'more'});
  });

  testWidgets('活动数据不足时选点提示仍限定未完整，不断言此刻没有活动', (tester) async {
    final server = BatteryServer(moment)..timelineStatus = 'insufficient_data';
    await pumpBatteryHistory(tester, server);
    expect(find.text('这段时间的活动数据不足'), findsOneWidget);
    expect(find.text('已加载的活动里没有与这个时刻相交的事件；活动尚未加载完整。'), findsOneWidget);
    expect(find.text('已加载的活动里，没有与这个时刻相交的事件。'), findsNothing);
    expect(server.timelineCalls, 1);
  });

  testWidgets('指标分段一行两个并铺满卡片宽度，第二行与第一行同宽同缘', (tester) async {
    final server = BatteryServer(moment);
    await pumpBatteryHistory(tester, server);
    final metricRow = find.ancestor(
      of: find.text('仪表电量'),
      matching: find.byType(ChipRow),
    );
    expect(metricRow, findsOneWidget);
    final row = tester.getRect(metricRow);
    final track = tester.getRect(
      find.descendant(
        of: metricRow,
        matching: find.byKey(MileafChipKeys.track),
      ),
    );
    expect(track.width, closeTo(row.width, .01), reason: '指标组占满可用宽度，不再缩到内容宽度');
    final labels = ['仪表电量', '可用电量', '额定续航', '理想续航'];
    final rects = [
      for (final label in labels)
        tester.getRect(find.widgetWithText(StatusChip, label)),
    ];
    expect(rects[1].top, closeTo(rects[0].top, .01), reason: '一行两个');
    expect(rects[2].top, greaterThan(rects[0].top));
    expect(rects[3].top, closeTo(rects[2].top, .01));
    for (final index in [0, 2]) {
      final left = rects[index];
      final right = rects[index + 1];
      expect(left.width, closeTo(right.width, .01));
      expect(left.left, closeTo(track.left + ChipRow.trackInset, .01));
      expect(left.right, closeTo(right.right - right.width, .01));
      expect(right.right, closeTo(track.right - ChipRow.trackInset, .01));
    }
    expect(rects[2].left, closeTo(rects[0].left, .01), reason: '第二行不贴左');
  });

  testWidgets('320 宽 200% 字号：指标分段仍两列铺满且不溢出', (tester) async {
    final server = BatteryServer(moment);
    await pumpBatteryHistory(
      tester,
      server,
      size: const Size(320, 800),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    final metricRow = find.ancestor(
      of: find.text('额定续航'),
      matching: find.byType(ChipRow),
    );
    final row = tester.getRect(metricRow);
    final track = tester.getRect(
      find.descendant(
        of: metricRow,
        matching: find.byKey(MileafChipKeys.track),
      ),
    );
    expect(track.width, closeTo(row.width, .01));
  });
}
