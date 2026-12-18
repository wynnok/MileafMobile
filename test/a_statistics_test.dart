import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mileaf/src/design/semantic.dart';
import 'package:mileaf/src/design/components/components.dart';

import 'statistics_test.dart' show openStats;
import 'statistics_insights_test.dart' show comparisonClient;

void main() {
  testWidgets('V10 里程与明细反白，每日里程和图表恢复普通前景', (tester) async {
    await openStats(
      tester,
      comparisonClient(),
      () => DateTime.utc(2026, 10, 28, 11),
      () => 'Asia/Shanghai',
      statisticsInsights: true,
    );
    final chart = find.byType(TimeSeriesChart);
    final colors = tester.element(chart).colors;
    final sky = colors.focusCard(MileafHue.sky);
    for (final label in ['本月里程', '5 趟', '查看对比明细']) {
      final text = find.text(label);
      expect(tester.element(text).colors.surface, sky.fill);
      expect(tester.widget<Text>(text).style?.color, sky.text);
    }
    expect(tester.widget<Text>(find.text('每日里程')).style?.color, colors.text);
    expect(MileafModuleCard.onSolid(tester.element(chart)), isFalse);
    expect(colors.surface, isNot(sky.fill));
  });
  testWidgets('V10 参照样本不足时保留原因和明细入口，隐藏参照图例', (tester) async {
    await openStats(
      tester,
      comparisonClient(sample: 'insufficient_data'),
      () => DateTime.utc(2026, 10, 28, 11),
      () => 'Asia/Shanghai',
      statisticsInsights: true,
    );
    expect(find.text('样本不足，暂不比较'), findsOneWidget);
    expect(find.text('查看对比明细'), findsOneWidget);
    expect(find.textContaining('上月同期 9月'), findsNothing);
    expect(find.text('与上月同期持平'), findsNothing);
  });

  testWidgets('A 长期专题不硬编码 316，未加载时显示破折号与查看专题', (tester) async {
    await openStats(
      tester,
      comparisonClient(),
      () => DateTime.utc(2026, 10, 28, 11),
      () => 'Asia/Shanghai',
      statisticsInsights: true,
    );
    await tester.scrollUntilVisible(
      find.text('长期'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    for (final (name, value, hue) in [
      ('节奏', '1 天', MileafHue.plum),
      ('能耗', '188 Wh/km', MileafHue.teal),
      ('补能', '160.0\u00A0kWh', MileafHue.mint),
      ('长期', '续航与停放', MileafHue.mutedPlum),
    ]) {
      final card = find.byKey(ValueKey('statistics-topic-$name'));
      final reading = find.descendant(of: card, matching: find.text(value));
      final colors = tester.element(card).colors;
      final style = tester.widget<Text>(reading).textSpan!.style!;
      expect(style.color, hue.strong(colors));
      expect(style.fontSize, 21);
      expect(MileafModuleCard.onSolid(tester.element(card)), isFalse);
    }
    expect(find.text('316'), findsNothing);
    // P06 专题卡：2×2 卡片，长期无值时只写「续航与停放」状态与「查看专题」。
    expect(find.byKey(const ValueKey('statistics-topic-长期')), findsOneWidget);
    expect(find.text('续航与停放'), findsOneWidget);
    expect(find.text('— km'), findsNothing);
    expect(find.text('查看专题'), findsOneWidget);
    expect(find.text('节奏'), findsOneWidget);
  });

  testWidgets('A 200% 章节单列且主图保留读数', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    await openStats(
      tester,
      comparisonClient(),
      () => DateTime.utc(2026, 10, 28, 11),
      () => 'Asia/Shanghai',
      statisticsInsights: true,
    );
    // Prism §5.5 卡头把期间名与 DF3 区间拆成两段 Text（不再拼成一句）；
    // 两者在 200% 下都不得被截断，须可换行（保留「标签完整可读」的意图）。
    final periodName = find.text('本月里程');
    expect(periodName, findsOneWidget);
    expect(tester.widget<Text>(periodName).maxLines, isNull);
    expect(tester.widget<Text>(periodName).overflow, isNull);
    final periodRange = find.text('10月1日\u201328日');
    expect(periodRange, findsWidgets);
    expect(tester.widget<Text>(periodRange.first).maxLines, isNull);
    expect(tester.widget<Text>(periodRange.first).overflow, isNull);
    await tester.scrollUntilVisible(
      find.text('节奏'),
      160,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.scrollUntilVisible(
      find.text('能耗'),
      160,
      scrollable: find.byType(Scrollable).last,
    );
    final rhythm = tester.getTopLeft(find.text('节奏'));
    final energy = tester.getTopLeft(find.text('能耗'));
    expect(energy.dx, rhythm.dx);
    expect(energy.dy, greaterThan(rhythm.dy));
    expect(tester.takeException(), isNull);
  });
}
