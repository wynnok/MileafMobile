import 'dart:async';

import 'package:mileaf/src/record_drill.dart';
import 'package:mileaf/src/statistics_period.dart';
import 'package:mileaf/src/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/overview_page.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:http/testing.dart';

import 'charging_expansion_test.dart' as charges;
import 'statistics_test.dart' as stats;
import 'statistics_charging_test.dart' show statisticsChargingResponse;
import 'reading_integration_test.dart' show journeyClient;
import 'overview_statistics_reading_test.dart' as r;

Future<void> press(WidgetTester t, Finder f) async {
  // Prism 统计页把专题入口排到焦点卡之后，懒加载列表里尚未构建时需要先滚动
  // 到该入口，再从可见位置居中（不改变被测行为）。
  if (f.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      f,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
  }
  await Scrollable.ensureVisible(t.element(f), alignment: .5);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  for (final filtered in [false, true]) {
    testWidgets('补能月桶按实际截止查记录，拒绝丢失筛选 filtered=$filtered', (t) async {
      final seen = <Uri>[];
      await stats.openStats(
        t,
        MockClient((req) async {
          final u = req.url;
          seen.add(u);
          if (u.path.endsWith('/stats') &&
              u.queryParameters['kind'] == 'charging') {
            final body = r.chargingDaysV2(u, days: 1);
            body['query']['from'] = u.queryParameters['from'];
            body['query']['to'] = '2026-03-14T18:00:00Z';
            if (filtered) body['query']['filters'] = {'cost_status': 'unknown'};
            body['buckets'][0]['bucket_start'] = '2026-03-01T00:00:00Z';
            return r.ok(body);
          }
          return statisticsChargingResponse(req);
        }),
        () => DateTime.utc(2026, 3, 15, 12),
        () => 'UTC',
        statisticsInsights: true,
      );
      await stats.pickPeriod(t, '本年');
      await press(t, find.byKey(const ValueKey('statistics-topic-补能')));
      final chart = t.widget<TimeSeriesChart>(
        find.byType(TimeSeriesChart).first,
      );
      final action = find.textContaining('全部充电');
      if (filtered) {
        expect(action, findsNothing);
        return;
      }
      expect(chart.title, '每月充电量');
      expect(chart.readoutDate!(chart.times.first), '3月');
      expect(find.text('查看3月1日–14日全部充电'), findsOneWidget);
      expect(find.bySemanticsLabel('查看3月1日至14日全部充电'), findsOneWidget);
      await press(t, action);
      final q = seen
          .singleWhere((u) => u.path.endsWith('/charging-sessions'))
          .queryParameters;
      expect(q['from'], '2026-03-01T00:00:00.000Z');
      expect(q['to'], '2026-03-14T18:00:00.000Z');
      expect(q['time_basis'], 'ended_at');
      expect(find.text('每月充电量，3月1日–14日，按结束日期统计'), findsOneWidget);
      expect(find.bySemanticsLabel('每月充电量，3月1日至14日，按结束日期统计'), findsOneWidget);
    });
  }

  testWidgets('概览充电量缺测不作零，零费用可查，回显时区不符不能下钻', (t) async {
    await r.pumpReadingApp(
      t,
      MockClient((req) async {
        final u = req.url;
        if (u.path.endsWith('/stats')) {
          if (u.queryParameters['kind'] == 'driving') {
            final data = r.dayStats(u);
            data['query']['tz'] = 'Asia/Shanghai';
            return r.ok(data);
          }
          final data = r.chargingDaysV2(u, days: 1);
          data['buckets'][0]['energy_known_sessions'] = 0;
          data['buckets'][0]['energy_added_kwh'] = 0;
          return r.ok(data);
        }
        return charges.expansionResponse(req);
      }),
      now: () => DateTime.utc(2026, 3, 30, 12),
    );
    expect(find.text('查看当天全部行程'), findsNothing);
    await r.tapChipIn(t, OverviewPage, '充电');
    final chart = t.widget<TimeSeriesChart>(find.byType(TimeSeriesChart).first);
    expect(chart.series.first.values.single, isNull);
    expect(find.text('查看当天全部充电'), findsNothing);
    await r.tapChipIn(t, OverviewPage, '费用');
    expect(find.text('查看当天全部充电'), findsOneWidget);
  });

  testWidgets('统计日图步进不跳页，独立动作按所选日期查询并恢复', (t) async {
    final seen = <Uri>[];
    await r.pumpReadingApp(t, journeyClient(seen));
    await r.selectTab(t, '统计');
    await press(t, find.bySemanticsLabel(MileafChartGrammar.previousStep));
    expect(seen.where((u) => u.path.endsWith('/drives')), isEmpty);
    final action = find.text('当天全部行程');
    final chosen = r.chartDate(t);
    await press(t, action);
    final query = seen
        .lastWhere((u) => u.path.endsWith('/drives'))
        .queryParameters;
    expect(query['from'], '2026-03-06T00:00:00.000Z');
    expect(query['to'], '2026-03-07T00:00:00.000Z');
    expect(find.textContaining('每日里程'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(r.chartDate(t), chosen);
  });
  testWidgets('无法匹配的统计筛选不扩大为当天全集', (t) async {
    await r.pumpReadingApp(
      t,
      r.readingClient(
        [],
        driving: (uri) {
          final data = r.dayStats(uri);
          data['query']['filters'] = {'energy_status': 'unknown'};
          return data;
        },
      ),
    );
    expect(find.byType(TimeSeriesChart), findsWidgets);
    expect(find.text('查看当天全部行程'), findsNothing);
    await r.selectTab(t, '统计');
    expect(find.byType(TimeSeriesChart), findsWidgets);
    expect(find.text('当天全部行程'), findsNothing);
  });

  testWidgets('320 深色双倍字与减弱动效下读屏可独立查看，空桶无动作', (t) async {
    t.view.physicalSize = const Size(320, 800);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
      t.platformDispatcher.clearTextScaleFactorTestValue();
      t.platformDispatcher.clearPlatformBrightnessTestValue();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
    });
    await r.pumpReadingApp(
      t,
      r.readingClient(
        [],
        driving: (uri) {
          final data = r.dayStats(uri);
          data['buckets'][0]['drives'] = 0;
          data['buckets'][0]['distance_km'] = 0;
          return data;
        },
      ),
    );
    final action = find.text('查看当天全部行程');
    await t.scrollUntilVisible(
      action,
      300,
      scrollable: r.tabScrollable(OverviewPage),
    );
    await Scrollable.ensureVisible(t.element(action), alignment: .8);
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('查看当天全部行程'), findsOneWidget);
    await r.tapPlot(t, .02);
    expect(action, findsNothing);
    expect(t.takeException(), isNull);
  });

  test('周桶取交集，纽约春季周按本地周一截止，窗外无动作', () {
    final zone = CalendarContext('America/New_York');
    final source = StatisticsWindow(
      DateTime.utc(2026, 3, 5, 5),
      DateTime.utc(2026, 4, 15, 4),
      'week',
    );
    final w = recordWindow(source, zone, DateTime.utc(2026, 3, 2, 5))!;
    expect(w.from, DateTime.utc(2026, 3, 5, 5));
    expect(w.to, DateTime.utc(2026, 3, 9, 4));
    final monday = DateTime.utc(2026, 3, 2, 5);
    expect(bucketReadout(source, zone, source.to, monday), '3月5日–8日');
    expect(bucketTicks(source, zone, source.to, [monday])(monday), '3月2日');
    expect(recordWindow(source, zone, DateTime.utc(2026, 2, 23, 5)), isNull);
  });
  testWidgets('切车后旧行程请求迟到也不复用记录', (t) async {
    final done = Completer<void>();
    final client = MockClient((req) async {
      final u = req.url;
      if (u.path.endsWith('/drives')) {
        await done.future;
        return r.ok(r.readingFixture('drives'));
      }
      if (u.path.endsWith('/meta')) return r.ok({'version': '0.1.0'});
      if (u.path.endsWith('/stats')) {
        return r.ok(
          u.queryParameters['kind'] == 'charging'
              ? r.chargingDays(u)
              : r.dayStats(u),
        );
      }
      return r.ok(
        r.readingFixture(u.path.endsWith('/vehicles') ? 'vehicles' : 'summary'),
      );
    });
    await r.pumpReadingApp(t, client);
    final ws = t.widget<OverviewPage>(find.byType(OverviewPage)).workspace;
    final f = find.text('查看当天全部行程');
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    ws.select(2);
    await t.pump();
    done.complete();
    await t.pumpAndSettle();
    expect(find.textContaining('阅读条件已改变'), findsOneWidget);
    expect(find.byKey(const ValueKey('drive-17')), findsNothing);
  });

  testWidgets('耗电可选，旧站点不能用开始日列表匹配结束日统计', (t) async {
    await r.pumpReadingApp(
      t,
      r.readingClient([], driving: r.dayStats, charging: r.chargingDays),
    );
    await r.tapChipIn(t, OverviewPage, '耗电');
    expect(find.text('查看当天全部行程'), findsOneWidget);
    await r.tapChipIn(t, OverviewPage, '费用');
    expect(find.text('查看当天全部充电'), findsNothing);
  });
  for (final basis in ['started_at', 'ended_at']) {
    testWidgets('跨夜充电按来源 $basis 归期，截止时刻冻结', (t) async {
      final records = <Uri>[];
      final client = MockClient((req) async {
        final u = req.url;
        if (u.path.endsWith('/meta')) return charges.expansionResponse(req);
        if (u.path.endsWith('/stats') &&
            u.queryParameters['kind'] == 'charging') {
          final data = r.chargingDays(u, days: 1);
          data['query'] = {
            ...charges.chargingQuery(),
            'time_basis': basis,
            'to': '2026-03-02T10:00:00Z',
          };
          if (basis == 'ended_at') {
            data['buckets'][0]['bucket_start'] = '2026-03-02T00:00:00Z';
          }
          return r.ok(data);
        }
        if (u.path.endsWith('/charging-sessions')) {
          records.add(u);
          final page = charges.chargingPageV2();
          final item = page['items'][0];
          final q = u.queryParameters;
          final instant = DateTime.parse(
            q['time_basis'] == 'ended_at'
                ? '2026-03-02T01:00:00Z'
                : '2026-03-01T23:00:00Z',
          );
          final included =
              !instant.isBefore(DateTime.parse(q['from']!)) &&
              instant.isBefore(DateTime.parse(q['to']!));
          page['query'] = {...charges.chargingQuery(), ...q};
          page['matched_sessions'] = included ? 1 : 0;
          page['items'] = [
            if (included)
              {
                ...item as Map,
                'started_at': '2026-03-01T23:00:00Z',
                'ended_at': '2026-03-02T01:00:00Z',
              },
          ];
          return r.ok(page);
        }
        return r.ok(
          r.readingFixture(
            u.path.endsWith('/vehicles')
                ? 'vehicles'
                : u.path.endsWith('/summary')
                ? 'summary'
                : 'driving-stats',
          ),
        );
      });
      await r.pumpReadingApp(t, client);
      await r.tapChipIn(t, OverviewPage, '充电');
      await press(t, find.text('查看当天全部充电'));
      expect(find.text('家 · 地库'), findsOneWidget);
      final q = records.single.queryParameters;
      expect(q['time_basis'], basis);
      expect(
        q['from'],
        basis == 'ended_at'
            ? '2026-03-02T00:00:00.000Z'
            : '2026-03-01T00:00:00.000Z',
      );
      expect(
        q['to'],
        basis == 'ended_at'
            ? '2026-03-02T10:00:00.000Z'
            : '2026-03-02T00:00:00.000Z',
      );
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('查看当天全部充电'), findsOneWidget);
    });
  }

  testWidgets('统计本年月桶裁到回显截止，返回保留期间', (t) async {
    final seen = <Uri>[];
    await r.pumpReadingApp(
      t,
      r.readingClient(
        seen,
        driving: (uri) {
          final data = r.dayStats(uri, days: 1);
          if (uri.queryParameters['bucket'] == 'month' &&
              uri.queryParameters['from']!.startsWith('2026')) {
            (data['buckets'] as List).first['bucket_start'] =
                '2026-03-01T00:00:00Z';
            data['query']['to'] = '2026-03-14T18:00:00Z';
          }
          return data;
        },
      ),
    );
    await r.selectTab(t, '统计');
    await stats.pickPeriod(t, '本年');
    final action = find.textContaining('全部行程');
    await press(t, action);
    final q = seen.lastWhere((u) => u.path.endsWith('/drives')).queryParameters;
    expect(q['from'], '2026-03-01T00:00:00.000Z');
    expect(q['to'], '2026-03-14T18:00:00.000Z');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(action, findsOneWidget);
    expect(find.textContaining('14日'), findsWidgets);
  });

  testWidgets('概览选点只读，明确查看全部行程，详情两次返回保留读数和位置', (t) async {
    final seen = <Uri>[];
    await r.pumpReadingApp(t, journeyClient(seen));
    final action = find.text('查看当天全部行程');
    await Scrollable.ensureVisible(t.element(action), alignment: .8);
    await t.pumpAndSettle();
    await r.tapPlot(t, .04);
    expect(seen.where((u) => u.path.endsWith('/drives')), isEmpty);
    final before = r.tabOffset(t, OverviewPage);
    await t.tap(action);
    await t.pumpAndSettle();
    final q = seen.lastWhere((u) => u.path.endsWith('/drives')).queryParameters;
    expect(q['from'], '2026-03-01T00:00:00.000Z');
    expect(q['to'], '2026-03-02T00:00:00.000Z');
    await press(t, find.byKey(const ValueKey('drive-17')));
    expect(seen.any((u) => u.path.endsWith('/drives/17')), isTrue);
    expect(find.text('行程详情'), findsWidgets);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(r.tabOffset(t, OverviewPage), closeTo(before, 1));
    expect(
      t
          .widget<TimeSeriesChart>(find.byType(TimeSeriesChart).first)
          .selectedIndex,
      0,
    );
  });
}
