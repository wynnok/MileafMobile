import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/activity_timeline.dart';
import 'package:mileaf/src/owner_contract.g.dart';

ActivityEvent _event(
  String id,
  String kind,
  DateTime start,
  DateTime? end, {
  String? state,
  int recordId = 7,
  DateTime? intersectionStart,
  DateTime? intersectionEnd,
  String status = 'completed',
}) => ActivityEvent(
  eventId: id,
  kind: kind,
  state: state,
  recordId: recordId,
  startedAt: start,
  endedAt: end,
  intersectionStart: intersectionStart ?? start,
  intersectionEnd: intersectionEnd ?? end ?? DateTime.utc(2026, 12, 2),
  status: status,
);

void main() {
  final from = DateTime.utc(2026, 12, 1);
  final to = DateTime.utc(2026, 12, 2);

  test('跨页按 event_id 去重并保留服务端顺序', () {
    final a = _event(
      'drive:1',
      'drive',
      DateTime.utc(2026, 12, 1, 8),
      DateTime.utc(2026, 12, 1, 9),
    );
    final b = _event(
      'state:1',
      'state_segment',
      DateTime.utc(2026, 12, 1, 9),
      DateTime.utc(2026, 12, 1, 10),
      state: 'online',
    );
    final c = _event(
      'charging:1',
      'charging_session',
      DateTime.utc(2026, 12, 1, 10),
      null,
      status: 'ongoing',
    );
    final merged = mergeActivityEvents([a, b], [b, c]);
    expect(merged.map((e) => e.eventId), ['drive:1', 'state:1', 'charging:1']);
    expect(merged.first, same(a));
  });

  test('重叠事件可以同时存在，选点按左闭右开相交', () {
    final a = _event('drive:1', 'drive', from, DateTime.utc(2026, 12, 1, 8));
    final b = _event(
      'state:1',
      'state_segment',
      from,
      DateTime.utc(2026, 12, 1, 10),
      state: 'online',
    );
    expect(activityEventsAt([a, b], from).map((e) => e.eventId), [
      'drive:1',
      'state:1',
    ]);
    expect(
      activityEventsAt([
        a,
        b,
      ], DateTime.utc(2026, 12, 1, 8)).map((e) => e.eventId),
      ['state:1'],
    );
    expect(activityEventsAt([a, b], DateTime.utc(2026, 12, 1, 10)), isEmpty);
  });

  test('按相交起点落入自然日，并识别跨日与范围裁剪', () {
    final cross = _event(
      'drive:2',
      'drive',
      DateTime.utc(2026, 11, 30, 23),
      DateTime.utc(2026, 12, 2, 1),
      intersectionStart: from,
      intersectionEnd: to,
    );
    final morning = _event(
      'state:1',
      'state_segment',
      DateTime.utc(2026, 12, 1, 8),
      DateTime.utc(2026, 12, 1, 9),
      state: 'asleep',
    );
    final groups = groupActivityEventsByDay([cross, morning], (i) => i.toUtc());
    expect(groups.length, 1);
    expect(groups.single.day, DateTime(2026, 12, 1));
    expect(groups.single.events.map((e) => e.eventId), ['drive:2', 'state:1']);
    expect(activityCrossesDay(cross, (i) => i.toUtc()), isTrue);
    expect(activityCrossesDay(morning, (i) => i.toUtc()), isFalse);
    expect(activityStartsBeforeRange(cross), isTrue);
    expect(activityEndsAfterRange(cross), isTrue);
    expect(activityStartsBeforeRange(morning), isFalse);
    expect(activityEndsAfterRange(morning), isFalse);
  });

  test('本地时区决定自然日归属', () {
    final e = _event(
      'drive:1',
      'drive',
      DateTime.utc(2026, 12, 1, 23, 30),
      DateTime.utc(2026, 12, 2, 0, 30),
    );
    DateTime plusEight(DateTime i) => i.toUtc().add(const Duration(hours: 8));
    final groups = groupActivityEventsByDay([e], plusEight);
    expect(groups.single.day, DateTime(2026, 12, 2));
    expect(activityCrossesDay(e, plusEight), isFalse);
    expect(activityCrossesDay(e, (i) => i.toUtc()), isTrue);
  });

  test('跨日事件与每个自然日相交展示，恰在零点结束不进入下一天', () {
    final cross = _event(
      'drive:3',
      'drive',
      DateTime.utc(2026, 12, 1, 23),
      DateTime.utc(2026, 12, 2, 1),
      intersectionStart: DateTime.utc(2026, 12, 1, 23),
      intersectionEnd: DateTime.utc(2026, 12, 2, 1),
    );
    final endingAtMidnight = _event(
      'state:3',
      'state_segment',
      DateTime.utc(2026, 12, 1, 22),
      DateTime.utc(2026, 12, 2),
      state: 'online',
    );
    final groups = groupActivityEventsByDay([
      cross,
      endingAtMidnight,
    ], (i) => i.toUtc());
    expect(groups.map((g) => g.day), [
      DateTime(2026, 12, 2),
      DateTime(2026, 12, 1),
    ]);
    expect(groups[0].events.map((e) => e.eventId), ['drive:3']);
    expect(groups[1].events.map((e) => e.eventId), ['drive:3', 'state:3']);
  });

  test('事件带按查询区间裁剪，并保留事件类型与未结束标识', () {
    final clipped = _event(
      'drive:1',
      'drive',
      DateTime.utc(2026, 11, 30, 22),
      DateTime.utc(2026, 12, 1, 3),
      intersectionStart: from,
      intersectionEnd: DateTime.utc(2026, 12, 1, 3),
    );
    final tail = _event(
      'charging:1',
      'charging_session',
      DateTime.utc(2026, 12, 1, 22),
      null,
      intersectionStart: DateTime.utc(2026, 12, 1, 22),
      intersectionEnd: to,
      status: 'ongoing',
    );
    final outside = _event(
      'state:1',
      'state_segment',
      to,
      DateTime.utc(2026, 12, 2, 1),
      state: 'online',
    );
    final spans = activityChartSpans([clipped, tail, outside], from, to);
    expect(spans.length, 2);
    expect(spans.first.start, from);
    expect(spans.first.end, DateTime.utc(2026, 12, 1, 3));
    expect(spans.first.kind, ActivityKind.drive);
    expect(spans.last.kind, ActivityKind.charging);
    expect(spans.last.ongoing, isTrue);
  });

  test('状态段和未知事件有稳定分类', () {
    for (final state in ['online', 'asleep', 'offline']) {
      expect(
        activityKindOf(
          _event('state:$state', 'state_segment', from, to, state: state),
        ).name,
        state,
      );
    }
    expect(activityKindOf(_event('x', 'weird', from, to)).name, 'unknown');
  });

  test('重叠色带分泳道，相接事件复用同一泳道', () {
    final first = _event(
      'drive:1',
      'drive',
      from,
      DateTime.utc(2026, 12, 1, 4),
    );
    final overlapping = _event(
      'state:1',
      'state_segment',
      from,
      DateTime.utc(2026, 12, 1, 2),
      state: 'online',
    );
    final touching = _event(
      'charging:1',
      'charging_session',
      DateTime.utc(2026, 12, 1, 4),
      DateTime.utc(2026, 12, 1, 5),
    );
    final spans = activityChartSpans([first, overlapping, touching], from, to);
    expect(spans.map((s) => s.lane), [0, 1, 0]);
    expect(activityLaneCount(spans), 2);
    final descending = activityChartSpans(
      [touching, first, overlapping],
      from,
      to,
    );
    expect(descending.map((s) => s.eventId), [
      'charging:1',
      'drive:1',
      'state:1',
    ]);
    expect(activityLaneCount(descending), 2);
  });

  test('超过三条同时重叠的色带稳定收进三条泳道', () {
    final events = [
      for (var i = 0; i < 5; i++)
        _event('drive:$i', 'drive', from, DateTime.utc(2026, 12, 1, 5 + i)),
    ];
    final spans = activityChartSpans(events, from, to);
    expect(spans.length, 5);
    expect(
      spans.every((s) => s.lane >= 0 && s.lane < activityMaxChartLanes),
      isTrue,
    );
    expect(activityLaneCount(spans), activityMaxChartLanes);
    expect(spans.map((s) => s.eventId), [
      'drive:0',
      'drive:1',
      'drive:2',
      'drive:3',
      'drive:4',
    ]);
  });

  test('相同事件带跨重建等值，供图表跳过无变化的重绘', () {
    final event = _event(
      'drive:same',
      'drive',
      DateTime.utc(2026, 12, 1, 1),
      DateTime.utc(2026, 12, 1, 2),
    );
    final first = activityChartSpans([event], from, to);
    final rebuilt = activityChartSpans([event], from, to);
    expect(rebuilt, first);
    expect(rebuilt.single.hashCode, first.single.hashCode);
  });
}
