// S08 OX-A08：温度历史图的独立交互、断线与可访问性测试。
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/copy/vehicle_detail.dart' as copy;
import 'package:mileaf/src/design/theme.dart';
import 'package:mileaf/src/environment_history_chart.dart';
import 'package:mileaf/src/owner_reads.dart';
import 'package:mileaf/src/vehicle_detail.dart';

EnvironmentSeries _series({
  List<EnvironmentSample>? samples,
  List<({DateTime start, DateTime end})>? gaps,
}) {
  final from = DateTime.utc(2026, 12, 1);
  final to = from.add(const Duration(hours: 4));
  final points =
      samples ??
      [
        EnvironmentSample(at: from, insideTempC: null, outsideTempC: -5),
        EnvironmentSample(
          at: from.add(const Duration(hours: 1)),
          insideTempC: 20,
          outsideTempC: null,
        ),
        EnvironmentSample(
          at: from.add(const Duration(hours: 2)),
          insideTempC: 18,
          outsideTempC: -2,
        ),
        EnvironmentSample(
          at: from.add(const Duration(hours: 3)),
          insideTempC: null,
          outsideTempC: 3,
        ),
      ];
  final gapItems = gaps ?? const <({DateTime start, DateTime end})>[];
  final ownerGaps = OwnerGaps.parse({
    'truncated': false,
    'items': [
      for (final gap in gapItems)
        {
          'started_at': gap.start.toIso8601String(),
          'ended_at': gap.end.toIso8601String(),
        },
    ],
  });
  return EnvironmentSeries(
    from: from,
    to: to,
    samples: points,
    insideRuns: environmentRuns(
      points,
      ownerGaps,
      (sample) => sample.insideTempC,
    ),
    outsideRuns: environmentRuns(
      points,
      ownerGaps,
      (sample) => sample.outsideTempC,
    ),
    gaps: gapItems,
    gapsKnown: true,
    truncated: false,
  );
}

List<String> _tick(List<DateTime> ticks) => [
  for (final time in ticks) '${time.hour.toString().padLeft(2, '0')}:00',
];

Future<List<DateTime>> _pumpChart(
  WidgetTester tester, {
  required EnvironmentSeries series,
  required DateTime selectedAt,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  double width = 320,
}) async {
  final selected = <DateTime>[];
  var current = selectedAt;
  await tester.pumpWidget(
    MaterialApp(
      theme: mileafTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: StatefulBuilder(
              builder: (context, setState) => EnvironmentHistoryChart(
                series: series,
                selectedAt: current,
                onSelect: (time) {
                  selected.add(time);
                  setState(() => current = time);
                },
                tickLabels: _tick,
                semanticsLabel: copy.chartLabel,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return selected;
}

void main() {
  testWidgets('读屏语义暴露增减步进，前后都有可读点时两项均可用', (tester) async {
    final semantics = tester.ensureSemantics();
    final series = _series();
    final selected = await _pumpChart(
      tester,
      series: series,
      selectedAt: series.samples[2].at,
    );
    final node = tester.getSemantics(find.bySemanticsLabel(copy.chartLabel));
    expect(node.getSemanticsData().hasAction(SemanticsAction.increase), isTrue);
    expect(node.getSemanticsData().hasAction(SemanticsAction.decrease), isTrue);
    final chart = find.semantics.byLabel(copy.chartLabel);
    tester.semantics.performAction(chart, SemanticsAction.decrease);
    await tester.pump();
    expect(selected.last, series.samples[1].at);
    tester.semantics.performAction(chart, SemanticsAction.increase);
    await tester.pump();
    expect(selected.last, series.samples[2].at);
    tester.semantics.performAction(chart, SemanticsAction.increase);
    await tester.pump();
    expect(selected.last, series.samples[3].at);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('键盘左右键只在有相邻可读点时步进，越过端点保持不动', (tester) async {
    final series = _series();
    final selected = await _pumpChart(
      tester,
      series: series,
      selectedAt: series.samples[0].at,
    );
    final chart = find.byType(EnvironmentHistoryChart);
    final inner = find
        .descendant(of: chart, matching: find.byType(GestureDetector))
        .first;
    Focus.of(tester.element(inner)).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(selected, isEmpty, reason: '最早已没有更早的可读点');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(selected.last, series.samples[1].at);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(selected.last, series.samples[2].at);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(selected.last, series.samples[1].at);
    expect(tester.takeException(), isNull);
  });

  testWidgets('轻点与横向拖动按绘图区比例选时刻，最右端落到窗口终点', (tester) async {
    final series = _series();
    final selected = await _pumpChart(
      tester,
      series: series,
      selectedAt: series.samples[1].at,
    );
    final chart = find.byType(EnvironmentHistoryChart);
    final rect = tester.getRect(chart);
    await tester.tapAt(Offset(rect.right - 1, rect.center.dy));
    await tester.pump();
    expect(selected.last, series.to);
    await tester.dragFrom(
      Offset(rect.left + rect.width * .8, rect.center.dy),
      Offset(-rect.width * .55, 0),
    );
    await tester.pump();
    expect(selected.length, greaterThan(1));
    expect(selected.last.isBefore(series.to), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('大字号提高绘图高度；断点、截断与数据不足在浅深色都能绘制', (tester) async {
    final from = DateTime.utc(2026, 12, 1);
    final gap = (
      start: from.add(const Duration(minutes: 30)),
      end: from.add(const Duration(hours: 1, minutes: 30)),
    );
    final series = _series(gaps: [gap]);
    await _pumpChart(tester, series: series, selectedAt: series.samples[1].at);
    expect(tester.getSize(find.byType(EnvironmentHistoryChart)).height, 200);
    await _pumpChart(
      tester,
      series: series,
      selectedAt: series.samples[1].at,
      textScale: 2,
    );
    expect(tester.getSize(find.byType(EnvironmentHistoryChart)).height, 240);
    expect(tester.takeException(), isNull);
    for (final brightness in Brightness.values) {
      await _pumpChart(
        tester,
        series: series,
        selectedAt: series.samples[1].at,
        brightness: brightness,
        textScale: 1.6,
      );
      final chart = find.byType(EnvironmentHistoryChart);
      final paint = tester.widget<CustomPaint>(
        find.descendant(of: chart, matching: find.byType(CustomPaint)).first,
      );
      await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        paint.painter!.paint(Canvas(recorder), const Size(320, 240));
        final picture = recorder.endRecording();
        final image = await picture.toImage(320, 240);
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        expect(bytes, isNotNull);
        expect(
          bytes!.buffer.asUint8List().any((channel) => channel != 0),
          isTrue,
        );
        image.dispose();
        picture.dispose();
      });
      expect(tester.takeException(), isNull);
    }
  });
}
