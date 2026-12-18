// S06 OX-A06：概览电量仪表的历史入口（OX-F01 入口部分）。
//
// 约束：入口只在站点声明 owner_experience.battery_history 时出现；首屏不得
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/design/icons.dart';

import 'overview_visualization_test.dart'
    show battery, openOverviewVisual, overviewFixture, overviewResponse;

Map<String, dynamic> capableMeta() {
  final meta = overviewFixture('meta');
  meta['owner_experience'] = {
    'contract_version': 'owner-experience-v1',
    'features': {'battery_history': true},
  };
  return meta;
}

Map<String, dynamic> batteryPoint(String at, num soc, num rated) => {
  'at': at,
  'soc_pct': soc,
  'usable_soc_pct': soc,
  'rated_range_km': rated,
  'ideal_range_km': rated,
  'source': 'position',
  'source_id': 1,
};

/// 历史响应严格照 S03 冻结契约回显查询；观测点都落在请求窗口内。
Map<String, dynamic> batteryPayload(http.Request request) {
  final query = request.url.queryParameters;
  final to = DateTime.parse(query['to']!);
  final items = [
    batteryPoint(
      to.subtract(const Duration(hours: 8)).toIso8601String(),
      45,
      380,
    ),
    batteryPoint(
      to.subtract(const Duration(hours: 4)).toIso8601String(),
      55,
      395,
    ),
    batteryPoint(
      to.subtract(const Duration(minutes: 1)).toIso8601String(),
      68,
      410,
    ),
  ];
  return {
    'as_of': query['to'],
    'query': {
      'from': query['from'],
      'to': query['to'],
      'tz': query['tz'],
      'max_points': int.parse(query['max_points']!),
    },
    'method': 'position-history-v1',
    'status': 'available',
    'items': items,
    'coverage': <String, dynamic>{},
    'gaps': {'items': <Object>[], 'truncated': false},
    'raw_points': items.length,
    'deduplicated_points': items.length,
    'output_points': items.length,
    'source_last_at': items.last['at'],
    'totals': <String, dynamic>{},
    'thresholds': {'max_gap_seconds': 300, 'provisional': true},
    'validation': 'synthetic_only',
    'version': 1,
  };
}

Future<http.Response> Function(http.Request) overviewHandler({
  List<Uri>? calls,
  Map<String, dynamic>? meta,
  Map<String, dynamic>? summary,
}) {
  return (request) async {
    calls?.add(request.url);
    final path = request.url.path;
    if (path.endsWith('/meta')) return overviewResponse(meta ?? capableMeta());
    if (path.endsWith('/vehicles')) {
      return overviewResponse(
        jsonDecode(File('test/fixtures/vehicles.json').readAsStringSync()),
      );
    }
    if (path.endsWith('/summary')) {
      return overviewResponse(summary ?? overviewFixture('summary'));
    }
    if (path.endsWith('/stats')) {
      return overviewResponse(
        overviewFixture(
          request.url.queryParameters['kind'] == 'charging'
              ? 'charging-stats'
              : 'driving-stats',
        ),
      );
    }
    if (path.endsWith('/drives')) {
      return overviewResponse(overviewFixture('drives'));
    }
    if (path.endsWith('/charging-sessions')) {
      return overviewResponse({'items': <Object>[], 'next_cursor': null});
    }
    if (path.endsWith('/battery-history')) {
      return overviewResponse(batteryPayload(request));
    }
    return http.Response('{}', 404);
  };
}

/// 绘图区（TimeSeriesChart 内面积最大的 CustomPaint），AP07 的等价测量。
Rect plotRect(WidgetTester tester) {
  final rects = find
      .descendant(
        of: find.byType(TimeSeriesChart),
        matching: find.byType(CustomPaint),
      )
      .evaluate()
      .map((element) => tester.getRect(find.byWidget(element.widget)))
      .where((rect) => rect.height > 20)
      .toList();
  return rects.reduce((a, b) => a.height >= b.height ? a : b);
}

void main() {
  testWidgets('旧站点：没有电量历史入口，也不请求历史', (tester) async {
    final calls = <Uri>[];
    await openOverviewVisual(
      tester,
      overviewHandler(calls: calls, meta: overviewFixture('meta')),
      briefing: true,
      ownerCapabilities: true,
    );
    expect(find.text('电量历史'), findsNothing);
    expect(
      find.byKey(const ValueKey('overview-battery-history-entry')),
      findsNothing,
    );
    expect(
      calls.where((uri) => uri.path.contains('battery-history')),
      isEmpty,
      reason: '旧站点不应发出历史请求',
    );
  });

  testWidgets('能力站点：入口可见、首屏不请求历史，点击进入电量与活动', (tester) async {
    final calls = <Uri>[];
    await openOverviewVisual(
      tester,
      overviewHandler(calls: calls),
      briefing: true,
      ownerCapabilities: true,
    );
    expect(find.text('电量历史'), findsOneWidget);
    expect(
      calls.where((uri) => uri.path.contains('battery-history')),
      isEmpty,
      reason: '首屏不新增阻塞历史请求',
    );

    await tester.tap(find.text('电量历史'));
    await tester.pumpAndSettle();
    expect(find.text('电量与活动'), findsOneWidget);
    final history = calls
        .where((uri) => uri.path.contains('battery-history'))
        .toList();
    expect(history, hasLength(1));
    expect(history.single.path, '/prefix/v1/vehicles/1/battery-history');
    expect(history.single.queryParameters, {
      'from': '2026-03-14T12:00:00.000Z',
      'to': '2026-03-15T12:00:00.000Z',
      'tz': 'Asia/Shanghai',
      'max_points': '480',
    });
    expect(find.byKey(const ValueKey('battery-history-chart')), findsOneWidget);
  });

  testWidgets('仪表读数本身也可点开历史', (tester) async {
    final calls = <Uri>[];
    await openOverviewVisual(
      tester,
      overviewHandler(calls: calls),
      briefing: true,
      ownerCapabilities: true,
    );
    await tester.tap(battery(68));
    await tester.pumpAndSettle();
    expect(find.text('电量与活动'), findsOneWidget);
  });

  testWidgets('无当前电量：仍给出可用的文字入口', (tester) async {
    final summary = overviewFixture('summary')
      ..['state'] = null
      ..['battery'] = null;
    await openOverviewVisual(
      tester,
      overviewHandler(summary: summary),
      briefing: true,
      ownerCapabilities: true,
    );
    expect(find.text('电量未知'), findsOneWidget);
    expect(find.text('电量历史'), findsOneWidget);
    await tester.tap(find.text('电量历史'));
    await tester.pumpAndSettle();
    expect(find.text('电量与活动'), findsOneWidget);
  });

  testWidgets('360×800 能力站点首屏：车况卡完整、绘图区首 80 可见', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openOverviewVisual(
      tester,
      overviewHandler(),
      briefing: true,
      ownerCapabilities: true,
    );
    final viewport = tester.getRect(find.byType(RefreshIndicator));
    expect(
      tester.getRect(find.byKey(const ValueKey('overview-status'))).bottom,
      lessThanOrEqualTo(viewport.bottom),
    );
    expect(find.text('电量历史'), findsOneWidget);
    expect(
      viewport.bottom - plotRect(tester).top,
      greaterThanOrEqualTo(80),
      reason: 'S06 入口不得挤占首屏绘图预算',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('320×800 窄屏折行后：电量历史与卡内文字同一左缘', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openOverviewVisual(
      tester,
      overviewHandler(),
      briefing: true,
      ownerCapabilities: true,
    );
    final entryText = tester.getRect(find.text('电量历史'));
    final entryInk = find
        .ancestor(of: find.text('电量历史'), matching: find.byType(InkWell))
        .first;
    final entryTouch = tester.getRect(entryInk);
    final entryIcon = tester.getRect(
      find.descendant(of: entryInk, matching: find.byType(MileafIcon)).first,
    );
    final detail = tester.getRect(find.textContaining('非实时').first);
    expect(
      entryText.top,
      greaterThan(detail.bottom),
      reason: '360 以下入口折到卡片左下，不占续航行',
    );
    expect(
      entryTouch.left,
      moreOrLessEquals(detail.left, epsilon: .5),
      reason: '入口触区与卡内文字共用同一左缘，不额外缩进',
    );
    expect(
      entryIcon.left,
      moreOrLessEquals(detail.left + 10, epsilon: .5),
      reason: 'V04 胶囊内边距 10',
    );
    expect(
      entryText.left,
      moreOrLessEquals(entryIcon.right + 5, epsilon: .5),
      reason: '入口文字紧随图标，间距为 5',
    );
  });
}
