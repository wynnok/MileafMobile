import 'copy/dates.dart' as copy_dates;
import 'copy/periods.dart' as periods;
import 'design/components/period_header.dart' show PeriodRange;
import 'workspace.dart';

enum StatisticsPeriod { week, recent, month, year, custom }

/// Inclusive calendar dates are kept separately from their UTC query boundaries.
class StatisticsSelection {
  const StatisticsSelection({
    this.period = StatisticsPeriod.month,
    this.offset = 0,
    this.recentDays = 7,
    this.start,
    this.end,
  });
  final StatisticsPeriod period;
  final DateTime? start, end;

  final int offset, recentDays;
  const StatisticsSelection.records()
    : this(period: StatisticsPeriod.recent, recentDays: 30);
  StatisticsSelection.custom(DateTime first, DateTime last)
    : this(
        period: StatisticsPeriod.custom,
        start: civil(first),
        end: civil(last),
      );
  static DateTime civil(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  String get identity => '$period/$offset/$recentDays/$start/$end';

  StatisticsSelection? step(int delta) {
    if (period == StatisticsPeriod.custom || offset + delta > 0) return null;
    return StatisticsSelection(
      period: period,
      offset: offset + delta,
      recentDays: recentDays,
    );
  }

  ({DateTime first, DateTime last}) dates(
    CalendarContext calendar,
    DateTime now,
  ) {
    final today = civil(calendar.local(now));
    DateTime boundary(int n) => switch (period) {
      StatisticsPeriod.week => DateTime.utc(
        today.year,
        today.month,
        today.day - today.weekday + 1 + 7 * n,
      ),
      StatisticsPeriod.recent => today.add(
        Duration(days: 1 + (n - 1) * recentDays),
      ),
      StatisticsPeriod.month => DateTime.utc(today.year, today.month + n),
      StatisticsPeriod.year => DateTime.utc(today.year + n),
      StatisticsPeriod.custom => civil(start!),
    };
    final first = boundary(offset);
    final last = period == StatisticsPeriod.custom
        ? civil(end!)
        : offset == 0
        ? today
        : boundary(offset + 1).subtract(const Duration(days: 1));
    return (first: first, last: last);
  }

  String get label {
    String name((String, String, String) labels) => switch (offset) {
      0 => labels.$1,
      -1 => labels.$2,
      _ => labels.$3,
    };
    return switch (period) {
      StatisticsPeriod.week => name(periods.weeks),
      StatisticsPeriod.month => name(periods.months),
      StatisticsPeriod.year => name(periods.years),
      StatisticsPeriod.recent => periods.recent(recentDays, offset == 0),
      StatisticsPeriod.custom => periods.customRange,
    };
  }

  /// Record endpoints permit a longer history than aggregate endpoints.
  StatisticsWindow recordsWindow(CalendarContext calendar, DateTime now) {
    final (:first, :last) = dates(calendar, now);
    final end = calendar.midnight(last, nextDays: 1);
    return StatisticsWindow(
      calendar.midnight(first),
      end.isAfter(now) ? now.toUtc() : end,
      'day',
    );
  }

  StatisticsWindow resolve(CalendarContext calendar, DateTime now) {
    final today = civil(calendar.local(now));
    final (:first, :last) = dates(calendar, now);
    if (last.isBefore(first) || last.isAfter(today)) {
      throw const FormatException(periods.invalid);
    }
    final StatisticsWindow(:from, :to) = recordsWindow(calendar, now);
    final duration = to.difference(from);
    if (duration <= Duration.zero) {
      throw const FormatException(periods.empty);
    }
    if (duration > const Duration(days: 730)) {
      // CP07：上界文案按文案规范改写（原「统计区间须大于 0 且不超过 730×24
      // 小时，请缩小区间」）。
      throw const FormatException(periods.tooLong);
    }
    final days = last.difference(first).inDays + 1;
    final bucket = switch (period) {
      StatisticsPeriod.week ||
      StatisticsPeriod.recent ||
      StatisticsPeriod.month => 'day',
      StatisticsPeriod.year => 'month',
      StatisticsPeriod.custom =>
        days <= 31
            ? 'day'
            : days <= 180
            ? 'week'
            : 'month',
    };
    return StatisticsWindow(from, to, bucket);
  }
}

class StatisticsWindow {
  const StatisticsWindow(this.from, this.to, this.bucket);
  final DateTime from, to;
  final String bucket;

  /// Legacy responses omit query. A server may cap the open end to its own clock.
  StatisticsWindow effective(Map<String, dynamic> body) {
    final query = body['query'];
    if (query is! Map || query['from'] is! String || query['to'] is! String) {
      return this;
    }
    return capped(
      DateTime.tryParse(query['from'] as String),
      DateTime.tryParse(query['to'] as String),
    );
  }

  StatisticsWindow capped(DateTime? start, DateTime? limit) {
    if (start != from ||
        limit == null ||
        !limit.isAfter(from) ||
        !limit.isBefore(to)) {
      return this;
    }
    return StatisticsWindow(from, limit.toUtc(), bucket);
  }

  PeriodRange? range(CalendarContext calendar, DateTime now) {
    if (!from.isBefore(to)) return null;
    final start = calendar.local(from);
    final end = calendar.local(to.subtract(const Duration(microseconds: 1)));
    final today = calendar.local(now);
    return (
      text: copy_dates.formatRange(start, end, today: today),
      reading: copy_dates.formatRangeReading(start, end, today: today),
    );
  }

  ({String unit, String mileageTitle}) get labels => switch (bucket) {
    'week' => periods.weekly,
    'month' => periods.monthly,
    _ => periods.daily,
  };
  Map<String, String> query(String kind, CalendarContext calendar) => {
    'kind': kind,
    'bucket': bucket,
    'from': from.toIso8601String(),
    'to': to.toIso8601String(),
    'tz': calendar.identifier,
  };
}

/// Freeze the intersection at the instant the chart was read.
StatisticsWindow? recordWindow(
  StatisticsWindow? source,
  CalendarContext calendar,
  DateTime? start,
) {
  if (source == null || start == null) return null;
  final day = calendar.local(start);
  final end = switch (source.bucket) {
    'day' => calendar.midnight(day, nextDays: 1),
    'week' => calendar.midnight(day, nextDays: 7),
    'month' => calendar.midnight(DateTime.utc(day.year, day.month + 1)),
    _ => null,
  };
  if (end == null) return null;
  final from = start.isAfter(source.from) ? start : source.from;
  final to = end.isBefore(source.to) ? end : source.to;
  return from.isBefore(to) ? StatisticsWindow(from, to, source.bucket) : null;
}

/// The bucket at [at], else the nearest earlier bucket, else 0. Null when
/// there is no date to preserve or no bucket to land on.
int? bucketIndexAt(List<DateTime> times, DateTime? at) {
  if (at == null || times.isEmpty) return null;
  for (var i = 0; i < times.length; i++) {
    if (times[i].isAtSameMomentAs(at)) return i;
  }
  for (var i = times.length - 1; i >= 0; i--) {
    if (!times[i].isAfter(at)) return i;
  }
  return 0;
}

String statisticsDate(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

StatisticsWindow? referenceWindow(
  StatisticsWindow w,
  CalendarContext cal,
  StatisticsPeriod period,
) {
  final start = cal.local(w.from), end = cal.local(w.to);
  final days =
      DateTime.utc(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
      (end.hour + end.minute + end.second + end.millisecond + end.microsecond >
              0
          ? 1
          : 0);
  // Equal day counts need not put calendar bucket boundaries at the same
  // positions. Only whole-week shifts preserve Monday alignment.
  if (period == StatisticsPeriod.custom &&
      (w.bucket == 'month' || (w.bucket == 'week' && days % 7 != 0))) {
    return null;
  }
  DateTime? shift(DateTime d) {
    final civil = switch (period) {
      StatisticsPeriod.week || StatisticsPeriod.recent => DateTime.utc(
        d.year,
        d.month,
        d.day - 7,
        d.hour,
        d.minute,
        d.second,
        d.millisecond,
        d.microsecond,
      ),
      StatisticsPeriod.month => DateTime.utc(
        d.year,
        d.month - 1,
        d.day,
        d.hour,
        d.minute,
        d.second,
        d.millisecond,
        d.microsecond,
      ),
      StatisticsPeriod.year => DateTime.utc(
        d.year - 1,
        d.month,
        d.day,
        d.hour,
        d.minute,
        d.second,
        d.millisecond,
        d.microsecond,
      ),
      StatisticsPeriod.custom => DateTime.utc(
        d.year,
        d.month,
        d.day - days,
        d.hour,
        d.minute,
        d.second,
        d.millisecond,
        d.microsecond,
      ),
    };
    if (period == StatisticsPeriod.month && civil.day != d.day ||
        period == StatisticsPeriod.year && civil.day != d.day) {
      return null;
    }
    // An IANA civil time must map to exactly one instant. Enumerating the
    // location's offsets also handles half-hour transitions without normalizing
    // a missing time or silently choosing one side of an ambiguous time.
    final candidates = <int>{};
    for (final zone in cal.location.zones) {
      final instant = civil.microsecondsSinceEpoch - zone.offset.inMicroseconds;
      final local = cal.local(
        DateTime.fromMicrosecondsSinceEpoch(instant, isUtc: true),
      );
      if (local.year == civil.year &&
          local.month == civil.month &&
          local.day == civil.day &&
          local.hour == civil.hour &&
          local.minute == civil.minute &&
          local.second == civil.second &&
          local.millisecond == civil.millisecond &&
          local.microsecond == civil.microsecond) {
        candidates.add(instant);
      }
    }
    return candidates.length == 1
        ? DateTime.fromMicrosecondsSinceEpoch(candidates.single, isUtc: true)
        : null;
  }

  final from = shift(start), to = shift(end);
  return from == null ||
          to == null ||
          !to.isAfter(from) ||
          to.difference(from) > const Duration(days: 730)
      ? null
      : StatisticsWindow(from, to, w.bucket);
}
