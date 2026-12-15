import 'owner_contract.g.dart';

/// Stable presentation-level classification for one activity event.
enum ActivityKind { drive, charging, online, asleep, offline, unknown }

ActivityKind activityKindOf(ActivityEvent event) {
  if (event.kind == 'drive') return ActivityKind.drive;
  if (event.kind == 'charging_session') return ActivityKind.charging;
  if (event.kind == 'state_segment') {
    return switch (event.state) {
      'online' => ActivityKind.online,
      'asleep' => ActivityKind.asleep,
      'offline' => ActivityKind.offline,
      _ => ActivityKind.unknown,
    };
  }
  return ActivityKind.unknown;
}

/// Appends a server page while keeping the first occurrence of each event_id.
/// The server order is retained across page boundaries.
List<ActivityEvent> mergeActivityEvents(
  Iterable<ActivityEvent> existing,
  Iterable<ActivityEvent> incoming,
) {
  final seen = <String>{};
  final merged = <ActivityEvent>[];
  for (final event in [...existing, ...incoming]) {
    if (seen.add(event.eventId)) merged.add(event);
  }
  return merged;
}

/// Half-open intersection: a selection exactly at an event end is outside it.
bool activityContainsInstant(ActivityEvent event, DateTime instant) =>
    !instant.isBefore(event.intersectionStart) &&
    instant.isBefore(event.intersectionEnd);

List<ActivityEvent> activityEventsAt(
  Iterable<ActivityEvent> events,
  DateTime instant,
) => [
  for (final event in events)
    if (activityContainsInstant(event, instant)) event,
];

/// True when the original boundary lies before the returned intersection.
bool activityStartsBeforeRange(ActivityEvent event) =>
    event.startedAt.isBefore(event.intersectionStart);

/// True when the real end exists beyond the returned intersection.
bool activityEndsAfterRange(ActivityEvent event) =>
    event.endedAt != null && event.endedAt!.isAfter(event.intersectionEnd);

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Calendar-day test using the supplied local-wall-clock conversion. An open
/// record uses the clipped intersection end, never a synthetic end time.
bool activityCrossesDay(
  ActivityEvent event,
  DateTime Function(DateTime instant) toWall,
) {
  final start = toWall(event.startedAt);
  final end = toWall(event.endedAt ?? event.intersectionEnd);
  return !_sameDay(start, end);
}

class ActivityDayGroup {
  const ActivityDayGroup({required this.day, required this.events});
  final DateTime day;
  final List<ActivityEvent> events;
}

/// Groups an event under every natural day its displayed intersection
/// touches. The intersection is half-open, so an event ending at midnight does
/// not enter the next day. Days run newest first; server order is retained
/// inside each day, and an event spanning several days appears in each.
List<ActivityDayGroup> groupActivityEventsByDay(
  Iterable<ActivityEvent> events,
  DateTime Function(DateTime instant) toWall,
) {
  final groups = <DateTime, List<ActivityEvent>>{};
  for (final event in events) {
    final startWall = toWall(event.intersectionStart);
    final endWall = toWall(
      event.intersectionEnd.subtract(const Duration(microseconds: 1)),
    );
    var cursor = DateTime.utc(startWall.year, startWall.month, startWall.day);
    final last = DateTime.utc(endWall.year, endWall.month, endWall.day);
    while (!cursor.isAfter(last)) {
      final key = DateTime(cursor.year, cursor.month, cursor.day);
      (groups[key] ??= []).add(event);
      cursor = cursor.add(const Duration(days: 1));
    }
  }
  final days = groups.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days) ActivityDayGroup(day: day, events: groups[day]!),
  ];
}

class ActivityChartSpan {
  const ActivityChartSpan({
    required this.eventId,
    required this.kind,
    required this.start,
    required this.end,
    required this.ongoing,
    this.lane = 0,
  });
  final String eventId;
  final ActivityKind kind;
  final DateTime start;
  final DateTime end;
  final bool ongoing;
  final int lane;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActivityChartSpan &&
          other.eventId == eventId &&
          other.kind == kind &&
          other.start == start &&
          other.end == end &&
          other.ongoing == ongoing &&
          other.lane == lane;

  @override
  int get hashCode => Object.hash(eventId, kind, start, end, ongoing, lane);
}

/// More than three simultaneous bands stop being legible on a phone chart.
/// Additional overlap is folded into the lane that becomes free first.
const activityMaxChartLanes = 3;

List<ActivityChartSpan> assignActivityChartLanes(
  List<ActivityChartSpan> spans,
) {
  final laneEnds = List<DateTime?>.filled(activityMaxChartLanes, null);
  // Allocate in chronological order even for newest-first server results.
  // Keep the original order for painting and the event list.
  final order = List.generate(spans.length, (i) => i)
    ..sort((a, b) {
      final byStart = spans[a].start.compareTo(spans[b].start);
      return byStart == 0 ? a.compareTo(b) : byStart;
    });
  final placed = spans.toList();
  for (final index in order) {
    final span = spans[index];
    var lane = laneEnds.indexWhere(
      (end) => end == null || !span.start.isBefore(end),
    );
    if (lane < 0) {
      lane = 0;
      for (var i = 1; i < laneEnds.length; i++) {
        if (laneEnds[i]!.isBefore(laneEnds[lane]!)) lane = i;
      }
      if (span.end.isAfter(laneEnds[lane]!)) laneEnds[lane] = span.end;
    } else {
      laneEnds[lane] = span.end;
    }
    placed[index] = ActivityChartSpan(
      eventId: span.eventId,
      kind: span.kind,
      start: span.start,
      end: span.end,
      ongoing: span.ongoing,
      lane: lane,
    );
  }
  return placed;
}

int activityLaneCount(Iterable<ActivityChartSpan> spans) {
  var count = 0;
  for (final span in spans) {
    if (span.lane + 1 > count) count = span.lane + 1;
  }
  return count.clamp(0, activityMaxChartLanes);
}

/// Bands shown behind the battery chart, clipped to its time axis. Zero-width
/// intersections are omitted. The original events are never mutated.
List<ActivityChartSpan> activityChartSpans(
  Iterable<ActivityEvent> events,
  DateTime from,
  DateTime to,
) {
  final spans = <ActivityChartSpan>[];
  for (final event in events) {
    final start = event.intersectionStart.isBefore(from)
        ? from
        : event.intersectionStart;
    final end = event.intersectionEnd.isAfter(to) ? to : event.intersectionEnd;
    if (!end.isAfter(start)) continue;
    spans.add(
      ActivityChartSpan(
        eventId: event.eventId,
        kind: activityKindOf(event),
        start: start,
        end: end,
        ongoing: event.status == 'ongoing' || event.endedAt == null,
      ),
    );
  }
  return assignActivityChartLanes(spans);
}
