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
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/design/layout.dart';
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

class BatteryServer {
  BatteryServer(this.now);
  final DateTime now;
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
  bool settle = true,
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
  addTearDown(session.dispose);
  addTearDown(workspace.dispose);
  await tester.pumpWidget(
    MaterialApp(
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
    await tapChip(tester, '可用电量');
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
    expect(find.textContaining('0 %'), findsWidgets);
    await tapChip(tester, '可用电量');
    expect(find.textContaining('没有可用记录'), findsOneWidget);
    expect(find.byKey(const ValueKey('battery-history-chart')), findsNothing);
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

  testWidgets('只有时间线能力时保留接入位并说明电量不可用', (tester) async {
    final server = BatteryServer(moment)
      ..meta = ownerMeta(features: const {'activity_timeline': true});
    final views = <BatteryHistoryView>[];
    await pumpBatteryHistory(
      tester,
      server,
      views: views,
      timelineSlot: (context, link) => const SizedBox(
        key: ValueKey('timeline-slot'),
        height: 60,
        child: Text('活动时间线接入位'),
      ),
    );
    expect(find.textContaining('当前站点暂不支持电量历史'), findsOneWidget);
    expect(find.byKey(const ValueKey('timeline-slot')), findsOneWidget);
    expect(views.last.from, moment.subtract(const Duration(hours: 24)));
    expect(views.last.to, moment);
  });

  testWidgets('时区不可读时回退 UTC 并提示，请求仍带 UTC', (tester) async {
    final server = BatteryServer(moment);
    await pumpBatteryHistory(tester, server, zone: null);
    expect(server.lastQuery!['tz'], 'UTC');
    expect(find.textContaining('无法读取手机时区'), findsOneWidget);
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
    final server = BatteryServer(moment);
    await pumpBatteryHistory(
      tester,
      server,
      size: const Size(360, 800),
      textScale: 2,
      brightness: Brightness.dark,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('电量与活动'), findsOneWidget);
  });
}
