import 'package:flutter/material.dart';

import 'overview_statistics_reading_test.dart' as app;
import 'statistics_test.dart' as stats;

import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/overview_page.dart';
import 'package:mileaf/src/statistics_period.dart';
import 'package:mileaf/src/workspace.dart';

void main() {
  testWidgets('嵌入节奏专题在周一零点可从空的本周恢复到上周', (tester) async {
    final seen = <Uri>[];
    await app.pumpReadingApp(
      tester,
      app.readingClient(seen, driving: app.dayStats),
      now: () => DateTime.utc(2026, 3, 16),
    );
    final rhythm = find.descendant(
      of: find.byType(OverviewPage),
      matching: find.text('节奏'),
    );
    await tester.scrollUntilVisible(rhythm, 300);
    await Scrollable.ensureVisible(tester.element(rhythm), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(rhythm);
    await tester.pumpAndSettle();
    expect(find.text('用车节奏'), findsWidgets);
    seen.clear();
    await stats.pickPeriod(tester, '本周');
    expect(tester.takeException(), isNull);
    expect(seen.where((u) => u.path.endsWith('/driving-analysis')), isEmpty);
    await stats.pickPeriod(tester, '上周');
    expect(
      seen
          .lastWhere((u) => u.path.endsWith('/driving-analysis'))
          .queryParameters['from'],
      '2026-03-09T00:00:00.000Z',
    );
  });

  testWidgets('充电单独裁至昨天，概览和补能入口保留两路各自的实际日期', (tester) async {
    final seen = <Uri>[];
    await app.pumpReadingApp(
      tester,
      app.readingClient(
        seen,
        driving: app.dayStats,
        charging: (url) {
          return app.chargingDays(url)
            ..['query'] = {
              'from': url.queryParameters['from'],
              'to': '2026-03-15T00:00:00Z',
            };
        },
      ),
    );
    await app.tapChipIn(tester, OverviewPage, '充电');
    expect(find.textContaining('3月1日–15日'), findsWidgets);
    expect(find.textContaining('3月1日–14日'), findsWidgets);
    await app.selectTab(tester, '统计');
    final entry = find.byKey(const ValueKey('statistics-topic-补能'));
    // Prism 统计页把专题入口排到焦点卡之后：懒加载列表里先滚到入口再居中。
    if (entry.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        entry,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }
    await Scrollable.ensureVisible(tester.element(entry), alignment: .5);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: entry, matching: find.textContaining('3月1日–14日')),
      findsOneWidget,
    );
    seen.clear();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(
      seen
          .lastWhere((u) => u.queryParameters['kind'] == 'charging')
          .queryParameters['to'],
      '2026-03-15T00:00:00.000Z',
    );
  });

  testWidgets('320 宽深色双倍字号可退回上一段 30 天，下一期返回今天', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    });
    final seen = <Uri>[];
    await app.pumpReadingApp(tester, app.readingClient(seen));
    await app.selectTab(tester, '行程');
    await stats.openDateSheet(tester);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '下一期'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('上一期'));
    await tester.pumpAndSettle();
    expect(
      seen.lastWhere((u) => u.path.endsWith('/drives')).queryParameters['from'],
      '2026-01-15T00:00:00.000Z',
    );
    await tester.ensureVisible(find.text('下一期'));
    await tester.tap(find.text('下一期'));
    await tester.pumpAndSettle();
    expect(find.text('近 30 天'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  for (final tab in ['概览', '统计']) {
    testWidgets('$tab 以服务端截止时间显示实际日期', (tester) async {
      await app.pumpReadingApp(
        tester,
        app.readingClient(
          [],
          driving: (url) {
            final body = app.dayStats(url);
            if (url.queryParameters['from'] == '2026-03-01T00:00:00.000Z') {
              (body['query'] as Map)['to'] = '2026-03-15T00:00:00Z';
            }
            return body;
          },
        ),
      );
      if (tab == '统计') await app.selectTab(tester, tab);
      expect(find.textContaining('3月1日–14日'), findsWidgets);
    });
  }

  testWidgets('周一零点没有本周时段，统计可改选上周且不发送空窗', (tester) async {
    final seen = <Uri>[];
    await app.pumpReadingApp(
      tester,
      app.readingClient(seen, driving: app.dayStats),
      now: () => DateTime.utc(2026, 3, 16),
    );
    await app.selectTab(tester, '统计');
    seen.clear();
    await stats.pickPeriod(tester, '本周');
    expect(tester.takeException(), isNull);
    expect(seen.where((u) => u.path.endsWith('/stats')), isEmpty);
    await stats.pickPeriod(tester, '上周');
    expect(
      seen.any((u) => u.queryParameters['from'] == '2026-03-09T00:00:00.000Z'),
      isTrue,
    );
  });
  test('自定义按月分桶时不按相同天数硬配不同月份', () {
    final cal = CalendarContext('UTC');
    final window = StatisticsSelection.custom(
      DateTime.utc(2025, 1, 15),
      DateTime.utc(2025, 11, 3),
    ).resolve(cal, DateTime.utc(2026));
    expect(referenceWindow(window, cal, StatisticsPeriod.custom), isNull);
  });

  test('纽约夏令时日和滚动 30 天均按本地日历平移', () {
    final cal = CalendarContext('America/New_York');
    final now = DateTime.utc(2026, 11, 2, 15);
    for (final (date, hours) in [
      (DateTime.utc(2026, 3, 8), 23),
      (DateTime.utc(2026, 11, 1), 25),
    ]) {
      final day = StatisticsSelection.custom(date, date).resolve(cal, now);
      expect(day.to.difference(day.from).inHours, hours);
    }
    final previous = const StatisticsSelection.records().step(-1)!;
    final w = previous.recordsWindow(cal, now);
    expect(w.from, DateTime.utc(2026, 9, 4, 4));
    expect(w.to, DateTime.utc(2026, 10, 4, 4));
    expect(previous.step(1)!.recordsWindow(cal, now).to, now);
  });
  test('跨年周一和七天滚动窗口互不混用', () {
    final cal = CalendarContext('Asia/Shanghai');
    final now = DateTime.utc(2025, 12, 31, 17);
    final week = const StatisticsSelection(period: StatisticsPeriod.week)
        .resolve(cal, now);
    expect(week.from, DateTime.utc(2025, 12, 28, 16));
    expect(week.to, now);
    final recent = const StatisticsSelection(period: StatisticsPeriod.recent)
        .step(-1)!
        .resolve(cal, now);
    expect(recent.from, DateTime.utc(2025, 12, 18, 16));
    expect(recent.to, DateTime.utc(2025, 12, 25, 16));
  });
  testWidgets('统计年窗口标出实际年份，按月展示里程', (tester) async {
    await app.pumpReadingApp(
      tester,
      app.readingClient([], driving: app.dayStats),
    );
    await app.selectTab(tester, '统计');
    await stats.pickPeriod(tester, '去年');
    expect(find.textContaining('2025年1月1日–12月31日'), findsOneWidget);
    expect(find.bySemanticsLabel('每月里程图表'), findsWidgets);
  });

  for (final tab in ['概览', '行程', '充电', '统计']) {
    testWidgets('$tab 上周按周一至周一查询，再往前一周', (tester) async {
      final seen = <Uri>[];
      await app.pumpReadingApp(
        tester,
        app.readingClient(seen, driving: app.dayStats),
      );
      if (tab != '概览') await app.selectTab(tester, tab);
      seen.clear();
      await stats.pickPeriod(tester, '上周');
      final path = switch (tab) {
        '行程' => '/drives',
        '充电' => '/charging-sessions',
        _ => '/stats',
      };
      bool requested(String from, String to) => seen.any(
        (u) =>
            u.path.endsWith(path) &&
            u.queryParameters['from'] == from &&
            u.queryParameters['to'] == to,
      );
      expect(
        requested('2026-03-02T00:00:00.000Z', '2026-03-09T00:00:00.000Z'),
        isTrue,
      );
      await tester.tap(find.text('上一期'));
      await tester.pumpAndSettle();
      expect(
        requested('2026-02-23T00:00:00.000Z', '2026-03-02T00:00:00.000Z'),
        isTrue,
      );
    });
  }

  testWidgets('统计上年按月查询并回到本年', (tester) async {
    final queries = <Map<String, String>>[];
    await stats.openStats(
      tester,
      stats.statsClient(queries),
      () => DateTime.utc(2026, 1, 2, 12),
      () => 'UTC',
    );
    await stats.pickPeriod(tester, '去年');
    expect(queries.last['from'], '2025-01-01T00:00:00.000Z');
    expect(queries.last['to'], '2026-01-01T00:00:00.000Z');
    expect(queries.last['bucket'], 'month');
    await tester.tap(find.text('回到本年'));
    await tester.pumpAndSettle();
    expect(queries.last['from'], '2026-01-01T00:00:00.000Z');
  });
  test('三月末退到完整闰月，再返回本月截至当前，禁止向未来步进', () {
    final cal = CalendarContext('UTC', fallback: true);
    final now = DateTime.utc(2024, 3, 31, 12);
    const current = StatisticsSelection();
    final prior = current.step(-1)!;
    final feb = prior.resolve(cal, now);
    expect(feb.from, DateTime.utc(2024, 2));
    expect(feb.to, DateTime.utc(2024, 3));
    expect(prior.step(1)!.resolve(cal, now).to, now);
    expect(current.step(1), isNull);
  });
}
