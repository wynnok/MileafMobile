import 'owner_contract.g.dart' as dto;
import 'owner_reads.dart';

/// 电量历史的三个观察窗口。跨度固定，与设备时区无关。
enum BatteryWindow {
  recentDay(Duration(hours: 24)),
  recentWeek(Duration(days: 7)),
  recentMonth(Duration(days: 30));

  const BatteryWindow(this.span);

  final Duration span;
}

/// 四个独立读数，绝不互相替代。
enum BatteryMetric { level, usable, ratedRange, idealRange }

extension BatteryMetricSpec on BatteryMetric {
  /// 契约字段名（docs/contracts/openapi-owner-0.4.0.json BatteryHistoryPoint）。
  String get field => switch (this) {
    BatteryMetric.level => 'soc_pct',
    BatteryMetric.usable => 'usable_soc_pct',
    BatteryMetric.ratedRange => 'rated_range_km',
    BatteryMetric.idealRange => 'ideal_range_km',
  };

  String get unit => switch (this) {
    BatteryMetric.level || BatteryMetric.usable => '%',
    BatteryMetric.ratedRange || BatteryMetric.idealRange => 'km',
  };

  int get decimals => 0;

  num? read(dto.BatteryHistoryPoint point) => switch (this) {
    BatteryMetric.level => point.socPct,
    BatteryMetric.usable => point.usableSocPct,
    BatteryMetric.ratedRange => point.ratedRangeKm,
    BatteryMetric.idealRange => point.idealRangeKm,
  };
}

/// 服务端断点阈值缺省值：严格超过该间隔才记为无覆盖。
const defaultGapSeconds = 300;

/// 一个真实观测时刻，[value] 为空表示该字段在这一刻没有记录。
class BatterySample {
  const BatterySample({required this.at, required this.value});

  final DateTime at;
  final num? value;

  bool get hasValue => value != null;
}

class BatterySeries {
  const BatterySeries({
    required this.metric,
    required this.from,
    required this.to,
    required this.samples,
    required this.runs,
    required this.gaps,
    required this.gapsKnown,
    required this.truncated,
  });

  final BatteryMetric metric;
  final DateTime from, to;

  /// 窗口内全部观测时刻（含该字段为空的时刻）。
  final List<BatterySample> samples;

  /// 可连线的连续段；覆盖未知时每个点自成一段，只画点。
  final List<List<BatterySample>> runs;

  /// 服务端给出的无覆盖区间（已按窗口裁剪前保留原值）；只用于画中性色带。
  final List<({DateTime start, DateTime end})> gaps;

  /// 服务端是否给出了断点信息；false 表示覆盖未知。
  final bool gapsKnown;

  /// 断点数量超过上限：只提示覆盖不完整，不用来推断断采。
  final bool truncated;

  int get points => samples.length;

  int get readablePoints => samples.where((sample) => sample.hasValue).length;

  bool get isEmpty => readablePoints == 0;
}

OwnerRange batteryRange({
  required DateTime now,
  required BatteryWindow window,
  required String timeZone,
}) => OwnerRange(now.subtract(window.span), now, timeZone);

/// 只保留窗口 [from, to) 内的真实观测点，按时刻排序并去重。
BatterySeries batterySeries(
  dto.OwnerResultBatteryHistoryPoint data, {
  required BatteryMetric metric,
  required DateTime from,
  required DateTime to,
}) {
  final start = from.toUtc(), end = to.toUtc();
  final ordered = <BatterySample>[
    for (final item in data.items)
      if (!item.at.toUtc().isBefore(start) && item.at.toUtc().isBefore(end))
        BatterySample(at: item.at.toUtc(), value: metric.read(item)),
  ]..sort((a, b) => a.at.compareTo(b.at));
  final samples = <BatterySample>[];
  for (final sample in ordered) {
    if (samples.isNotEmpty && samples.last.at == sample.at) continue;
    samples.add(sample);
  }
  final gaps = OwnerGaps.parse(data.gaps);
  return BatterySeries(
    metric: metric,
    from: start,
    to: end,
    samples: samples,
    runs: batteryRuns(samples, gaps),
    gaps: gaps?.items ?? const [],
    gapsKnown: gaps != null,
    truncated: gaps?.truncated ?? false,
  );
}

/// 覆盖已知时，相邻两点之间若与任一无覆盖区间相交就断开。
/// 覆盖未知（gaps 为 null）时不能从点距推断断采：每个点单独成段。
List<List<BatterySample>> batteryRuns(
  List<BatterySample> samples,
  OwnerGaps? gaps,
) {
  final points = <({int index, BatterySample sample})>[
    for (var index = 0; index < samples.length; index++)
      if (samples[index].hasValue) (index: index, sample: samples[index]),
  ];
  if (points.isEmpty) return const [];
  if (gaps == null || gaps.truncated && gaps.items.isEmpty) {
    return [
      for (final point in points) [point.sample],
    ];
  }
  final runs = <List<BatterySample>>[];
  var current = <BatterySample>[points.first.sample];
  for (var cursor = 1; cursor < points.length; cursor++) {
    final previous = points[cursor - 1], next = points[cursor];
    final adjacent = next.index == previous.index + 1;
    // The server returns the first gaps in chronological order. The tail
    // after the last reported gap has unknown coverage when truncated.
    if (!adjacent ||
        (gaps.truncated && next.sample.at.isAfter(gaps.items.last.end)) ||
        _separated(previous.sample.at, next.sample.at, gaps.items)) {
      runs.add(current);
      current = <BatterySample>[next.sample];
    } else {
      current.add(next.sample);
    }
  }
  runs.add(current);
  return runs;
}

bool _separated(
  DateTime from,
  DateTime to,
  List<({DateTime start, DateTime end})> gaps,
) => gaps.any((gap) => gap.start.isBefore(to) && gap.end.isAfter(from));

/// 系列切换保留同一采样时刻，即使所选字段在该时刻缺失。
int? nearestSampleIndex(List<BatterySample> samples, DateTime? target) {
  int? best;
  Duration? distance;
  final moment = target?.toUtc();
  for (var index = 0; index < samples.length; index++) {
    final sample = samples[index];
    if (moment != null && sample.at.isAtSameMomentAs(moment)) return index;
    if (!sample.hasValue) continue;
    if (moment == null) {
      best = index;
      continue;
    }
    final delta = sample.at.difference(moment).abs();
    if (distance == null || delta < distance) {
      best = index;
      distance = delta;
    }
  }
  return best;
}

List<int> readableIndices(List<BatterySample> samples) => [
  for (var index = 0; index < samples.length; index++)
    if (samples[index].hasValue) index,
];

int? previousReadableIndex(List<BatterySample> samples, int? index) {
  if (index == null) return null;
  for (var cursor = index - 1; cursor >= 0; cursor--) {
    if (samples[cursor].hasValue) return cursor;
  }
  return null;
}

int? nextReadableIndex(List<BatterySample> samples, int? index) {
  if (index == null) return null;
  for (var cursor = index + 1; cursor < samples.length; cursor++) {
    if (samples[cursor].hasValue) return cursor;
  }
  return null;
}

/// 该指标在整段窗口内的覆盖状态；缺失或未知形状返回 null（保持中性）。
String? metricCoverageStatus(
  dto.OwnerResultBatteryHistoryPoint data,
  BatteryMetric metric,
) {
  final entry = data.coverage[metric.field];
  if (entry is! Map) return null;
  final status = entry['status'];
  return status is String ? status : null;
}

String batteryState(dto.OwnerResultBatteryHistoryPoint data) => data.status;

int maxGapSeconds(dto.OwnerResultBatteryHistoryPoint data) {
  final value = data.thresholds['max_gap_seconds'];
  return value is num ? value.toInt() : defaultGapSeconds;
}
