// S08 OX-A08：概览车况卡上的独立车况详情入口。
//
// 车况入口与 S06 的电量历史入口各自可点、互不抢占；只在站点声明车况类
// 能力（vehicle_observations / environment_history / software_updates）时出现，
// 且首屏不为详情或历史发出请求。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mileaf/src/battery_history_page.dart';
import 'package:mileaf/src/overview_page.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/design/tokens.dart';

import 'overview_battery_entry_test.dart' show batteryPayload, overviewHandler;
import 'overview_visualization_test.dart'
    show battery, openOverviewVisual, overviewFixture, overviewResponse;

Map<String, dynamic> featuresMeta(Map<String, bool> features) {
  final meta = overviewFixture('meta');
  meta['owner_experience'] = {
    'contract_version': 'owner-experience-v1',
    'features': features,
  };
  return meta;
}

Future<http.Response> Function(http.Request) vehicleFreeHandler({
  required List<Uri> calls,
  required Map<String, dynamic> meta,
}) {
  final base = overviewHandler(calls: calls, meta: meta);
  return (request) async {
    calls.add(request.url);
    final path = request.url.path;
    if (path.contains('vehicle-observations/latest') ||
        path.contains('environment-history') ||
        path.contains('software-updates')) {
      return http.Response('{}', 404);
    }
    if (path.endsWith('/battery-history')) {
      return overviewResponse(batteryPayload(request));
    }
    return base(request);
  };
}

void main() {
  testWidgets('旧站点：既没有车况入口，也不请求车况类接口', (tester) async {
    final calls = <Uri>[];
    await openOverviewVisual(
      tester,
      vehicleFreeHandler(calls: calls, meta: overviewFixture('meta')),
      briefing: true,
      ownerCapabilities: true,
    );
    expect(
      find.byKey(const ValueKey('overview-vehicle-detail-entry')),
      findsNothing,
    );
    expect(find.text('电量历史'), findsNothing);
    expect(
      calls.where(
        (uri) =>
            uri.path.contains('vehicle-observations/latest') ||
            uri.path.contains('environment-history') ||
            uri.path.contains('software-updates'),
      ),
      isEmpty,
    );
  });

  testWidgets('两项能力：入口并列可见，首屏不请求详情，各自进入不互抢占', (tester) async {
    final calls = <Uri>[];
    await openOverviewVisual(
      tester,
      vehicleFreeHandler(
        calls: calls,
        meta: featuresMeta({
          'battery_history': true,
          'vehicle_observations': true,
          'environment_history': true,
          'software_updates': true,
        }),
      ),
      briefing: true,
      ownerCapabilities: true,
    );
    expect(find.text('电量历史'), findsOneWidget);
    expect(find.text('车况详情'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('overview-vehicle-detail-entry')),
      findsOneWidget,
    );
    expect(
      calls.where(
        (uri) =>
            uri.path.contains('vehicle-observations/latest') ||
            uri.path.contains('environment-history') ||
            uri.path.contains('software-updates'),
      ),
      isEmpty,
      reason: '首页不等待详情与历史数据加载',
    );
    final batteryEntry = tester.getRect(find.text('电量历史'));
    final vehicleEntry = tester.getRect(find.text('车况详情'));
    expect(
      batteryEntry.overlaps(vehicleEntry),
      isFalse,
      reason: '两项入口点击区域互不抢占',
    );

    await tester.tap(find.text('车况详情'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('vehicle-detail-page')), findsOneWidget);
    expect(
      calls.where((uri) => uri.path.endsWith('/battery-history')),
      isEmpty,
      reason: '点车况入口不应触发电量历史',
    );
  });

  testWidgets('仅环境能力：车况入口出现，点击进入车况详情', (tester) async {
    final calls = <Uri>[];
    await openOverviewVisual(
      tester,
      vehicleFreeHandler(
        calls: calls,
        meta: featuresMeta({'environment_history': true}),
      ),
      briefing: true,
      ownerCapabilities: true,
    );
    expect(find.text('电量历史'), findsNothing);
    expect(find.text('车况详情'), findsOneWidget);
    await tester.tap(find.text('车况详情'));
    await tester.pumpAndSettle();
    expect(find.text('车况详情'), findsWidgets);
    expect(find.byKey(const ValueKey('vehicle-detail-page')), findsOneWidget);
  });

  testWidgets('电量历史入口仍只打开电量页，不触发车况接口', (tester) async {
    final calls = <Uri>[];
    await openOverviewVisual(
      tester,
      vehicleFreeHandler(
        calls: calls,
        meta: featuresMeta({
          'battery_history': true,
          'vehicle_observations': true,
        }),
      ),
      briefing: true,
      ownerCapabilities: true,
    );
    await tester.tap(find.text('电量历史'));
    await tester.pumpAndSettle();
    expect(find.text('电量与活动'), findsOneWidget);
    expect(
      calls.where(
        (uri) =>
            uri.path.contains('vehicle-observations/latest') ||
            uri.path.contains('environment-history') ||
            uri.path.contains('software-updates'),
      ),
      isEmpty,
    );
  });

  testWidgets('仪表读数仍打开电量历史', (tester) async {
    final calls = <Uri>[];
    await openOverviewVisual(
      tester,
      vehicleFreeHandler(
        calls: calls,
        meta: featuresMeta({
          'battery_history': true,
          'vehicle_observations': true,
        }),
      ),
      briefing: true,
      ownerCapabilities: true,
    );
    await tester.tap(battery(68));
    await tester.pumpAndSettle();
    expect(find.text('电量与活动'), findsOneWidget);
  });

  testWidgets('360×800 双入口首屏：车况卡完整、绘图区首 80 可见', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    tester.view.padding = tester.view.viewPadding;
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final calls = <Uri>[];
    await openOverviewVisual(
      tester,
      vehicleFreeHandler(
        calls: calls,
        meta: featuresMeta({
          'battery_history': true,
          'vehicle_observations': true,
          'environment_history': true,
          'software_updates': true,
        }),
      ),
      briefing: true,
      ownerCapabilities: true,
    );
    final viewport = tester.getRect(find.byType(MileafNavBar));
    for (final label in ['电量历史', '车况详情']) {
      expect(
        tester
            .getSize(
              find
                  .ancestor(
                    of: find.text(label),
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .height,
        greaterThanOrEqualTo(48),
      );
    }
    expect(
      tester.getRect(find.byKey(const ValueKey('overview-status'))).bottom,
      lessThanOrEqualTo(viewport.top),
    );
    expect(find.text('电量历史'), findsOneWidget);
    expect(find.text('车况详情'), findsOneWidget);
    final rects = find
        .descendant(
          of: find.byType(TimeSeriesChart),
          matching: find.byType(CustomPaint),
        )
        .evaluate()
        .map((element) => tester.getRect(find.byWidget(element.widget)))
        .where((rect) => rect.height > 20)
        .toList();
    final plot = rects.reduce((a, b) => a.height >= b.height ? a : b);
    final chart = tester.getRect(find.byType(TimeSeriesChart).first);
    // Prism：入口加前置图标后焦点卡略高，首屏仍须露出绘图区顶部可读高度
    // （>= s48，约一屏网格）；今日白卡已移到趋势卡之后，首屏只露绘图区顶部。
    expect(
      viewport.top - plot.top,
      greaterThanOrEqualTo(MileafSpace.s48),
      reason: 'S06/S08 入口不得挤占首屏绘图预算（首屏绘图区可见高度）',
    );
    expect(plot.top, lessThan(viewport.top), reason: '绘图区顶缘须落在首屏内');
    final todayCard = tester.getRect(
      find
          .ancestor(
            of: find.text('今天'),
            matching: find.byType(MileafModuleCard),
          )
          .first,
    );
    expect(
      todayCard.top,
      greaterThanOrEqualTo(chart.bottom),
      reason: '今天白卡排在趋势卡之后，不挤占首屏绘图区',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('能力读取失败：不显示车况入口，不溢出', (tester) async {
    final calls = <Uri>[];
    final base = vehicleFreeHandler(
      calls: calls,
      meta: featuresMeta({
        'battery_history': true,
        'vehicle_observations': true,
      }),
    );
    Future<http.Response> failingMeta(http.Request request) async {
      if (request.url.path.endsWith('/meta')) {
        calls.add(request.url);
        return http.Response('{}', 500);
      }
      return base(request);
    }

    await openOverviewVisual(
      tester,
      failingMeta,
      briefing: true,
      ownerCapabilities: true,
    );
    expect(
      find.byKey(const ValueKey('overview-vehicle-detail-entry')),
      findsNothing,
    );
    expect(find.text('电量历史'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('仅时间线能力：保留电量历史入口，进入活动时间线且不请求电量历史', (tester) async {
    final calls = <Uri>[];
    final timelineCalls = <Uri>[];
    final base = vehicleFreeHandler(
      calls: calls,
      meta: featuresMeta({'activity_timeline': true}),
    );
    Future<http.Response> handler(http.Request request) async {
      if (request.url.path.endsWith('/activity-timeline')) {
        calls.add(request.url);
        timelineCalls.add(request.url);
        final query = request.url.queryParameters;
        return overviewResponse({
          'query': {
            'from': query['from'],
            'to': query['to'],
            'tz': query['tz'],
          },
          'as_of': query['to'],
          'method': 'activity-timeline-v1',
          'status': 'no_records',
          'items': <Object>[],
          'next_cursor': null,
          'version': 1,
        });
      }
      return base(request);
    }

    await openOverviewVisual(
      tester,
      handler,
      briefing: true,
      ownerCapabilities: true,
    );
    expect(find.text('电量历史'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('overview-vehicle-detail-entry')),
      findsNothing,
      reason: '仅时间线能力不显示车况详情入口',
    );
    final currency = tester
        .widget<OverviewPage>(find.byType(OverviewPage))
        .currency;
    await tester.tap(find.text('电量历史'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('battery-history-page')), findsOneWidget);
    expect(
      tester
          .widget<BatteryHistoryPage>(find.byType(BatteryHistoryPage))
          .currency,
      same(currency),
    );
    expect(timelineCalls, hasLength(1));
    expect(
      calls.where((uri) => uri.path.endsWith('/battery-history')),
      isEmpty,
      reason: '仅有时间线时电量历史入口复用时间线，不发已声明不支持的请求',
    );
    expect(tester.takeException(), isNull);
  });
}
