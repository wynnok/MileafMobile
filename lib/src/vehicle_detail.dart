/// S08 OX-A08：车况详情的数据模型（纯函数，可单测）。
///
/// 最近观测与温度历史各自独立：没有数据时绝不回填旧胎压或旧温度，
/// 零值与负温度按原样保留。
library;

import 'dart:math' as math;

import 'number_format.dart' show applyMinusSign, grouped;
import 'owner_contract.g.dart' as dto;
import 'owner_reads.dart';

/// 车况详情提供的温度历史窗口：近 24 小时与近 7 天。
enum EnvironmentWindow {
  recentDay(Duration(hours: 24)),
  recentWeek(Duration(days: 7));

  const EnvironmentWindow(this.span);

  final Duration span;
}

OwnerRange environmentRange({
  required DateTime now,
  required EnvironmentWindow window,
  required String timeZone,
}) {
  final end = now.toUtc();
  return OwnerRange(end.subtract(window.span), end, timeZone);
}

/// 一个温度观测时刻。两项都可以缺失，缺失即断线，不用旧值填充。
class EnvironmentSample {
  const EnvironmentSample({
    required this.at,
    required this.insideTempC,
    required this.outsideTempC,
  });

  final DateTime at;
  final num? insideTempC;
  final num? outsideTempC;

  bool get hasInside => insideTempC != null;
  bool get hasOutside => outsideTempC != null;
  bool get hasAny => hasInside || hasOutside;

  num? valueOf({required bool inside}) => inside ? insideTempC : outsideTempC;
}

/// 某个窗口内两条温度系列。runs 各自断线：车内缺失只断车内，车外缺失只断车外。
enum EnvironmentMetricCoverage {
  available,
  insufficientData,
  noRecords,
  unknown,
}

EnvironmentMetricCoverage environmentMetricCoverageFrom(
  Map<String, dynamic> coverage,
  String metric,
) {
  final raw = coverage[metric];
  if (raw is! Map) return EnvironmentMetricCoverage.unknown;
  return switch (raw['status']) {
    'available' => EnvironmentMetricCoverage.available,
    'insufficient_data' => EnvironmentMetricCoverage.insufficientData,
    'no_records' => EnvironmentMetricCoverage.noRecords,
    _ => EnvironmentMetricCoverage.unknown,
  };
}

class EnvironmentSeries {
  const EnvironmentSeries({
    required this.from,
    required this.to,
    required this.samples,
    required this.insideRuns,
    required this.outsideRuns,
    required this.gaps,
    required this.gapsKnown,
    required this.truncated,
    this.status = 'available',
    this.insideCoverage = EnvironmentMetricCoverage.unknown,
    this.outsideCoverage = EnvironmentMetricCoverage.unknown,
  });

  final DateTime from, to;

  /// 窗口内全部观测时刻（含两项都为空的时刻）。
  final List<EnvironmentSample> samples;

  final List<List<EnvironmentSample>> insideRuns;
  final List<List<EnvironmentSample>> outsideRuns;

  /// 服务端给出的无覆盖区间；只用来画中性色带与断线。
  final List<({DateTime start, DateTime end})> gaps;
  final bool gapsKnown;
  final bool truncated;
  final String status;
  final EnvironmentMetricCoverage insideCoverage;
  final EnvironmentMetricCoverage outsideCoverage;

  int get points => samples.length;

  int get insideReadablePoints =>
      samples.where((sample) => sample.hasInside).length;

  int get outsideReadablePoints =>
      samples.where((sample) => sample.hasOutside).length;

  int get readablePoints => samples.where((sample) => sample.hasAny).length;

  bool get isEmpty => readablePoints == 0;
}

/// 只保留窗口 [from, to) 内的真实观测点，按时刻排序并去重。
EnvironmentSeries environmentSeries(
  dto.OwnerResultEnvironmentHistoryPoint data, {
  required DateTime from,
  required DateTime to,
}) {
  final start = from.toUtc(), end = to.toUtc();
  final seen = <DateTime>{};
  final samples = <EnvironmentSample>[];
  for (final item in data.items) {
    final at = item.at.toUtc();
    if (at.isBefore(start) || !at.isBefore(end)) continue;
    if (!seen.add(at)) continue;
    samples.add(
      EnvironmentSample(
        at: at,
        insideTempC: item.insideTempC,
        outsideTempC: item.outsideTempC,
      ),
    );
  }
  samples.sort((a, b) => a.at.compareTo(b.at));
  final gaps = OwnerGaps.parse(data.gaps);
  return EnvironmentSeries(
    from: start,
    to: end,
    samples: samples,
    insideRuns: environmentRuns(samples, gaps, (sample) => sample.insideTempC),
    outsideRuns: environmentRuns(
      samples,
      gaps,
      (sample) => sample.outsideTempC,
    ),
    gaps: gaps?.items ?? const [],
    gapsKnown: gaps != null,
    truncated: gaps?.truncated ?? false,
    status: data.status,
    insideCoverage: environmentMetricCoverageFrom(
      data.coverage,
      'inside_temp_c',
    ),
    outsideCoverage: environmentMetricCoverageFrom(
      data.coverage,
      'outside_temp_c',
    ),
  );
}

/// 只把「相邻、有值、且不在服务端断点内」的点连成段。
///
/// 覆盖未知（gaps 为 null）时不能从点距推断断采：每个点单独成段。
List<List<EnvironmentSample>> environmentRuns(
  List<EnvironmentSample> samples,
  OwnerGaps? gaps,
  num? Function(EnvironmentSample sample) value,
) {
  final readable = <({int index, EnvironmentSample sample})>[];
  for (var index = 0; index < samples.length; index++) {
    if (value(samples[index]) != null) {
      readable.add((index: index, sample: samples[index]));
    }
  }
  if (readable.isEmpty) return const [];
  if (gaps == null || gaps.truncated && gaps.items.isEmpty) {
    return [
      for (final entry in readable) [entry.sample],
    ];
  }

  final runs = <List<EnvironmentSample>>[];
  var current = <EnvironmentSample>[readable.first.sample];
  for (var i = 1; i < readable.length; i++) {
    final previous = readable[i - 1], next = readable[i];
    final separated =
        next.index != previous.index + 1 ||
        (gaps.truncated && next.sample.at.isAfter(gaps.items.last.end)) ||
        gaps.items.any(
          (gap) =>
              gap.start.isBefore(next.sample.at) &&
              gap.end.isAfter(previous.sample.at),
        );
    if (separated) {
      runs.add(current);
      current = <EnvironmentSample>[next.sample];
    } else {
      current.add(next.sample);
    }
  }
  runs.add(current);
  return runs;
}

/// 离 [target] 最近、且至少有一项温度读数的观测点。
int? nearestEnvironmentIndex(
  List<EnvironmentSample> samples,
  DateTime? target,
) {
  final readable = [
    for (var index = 0; index < samples.length; index++)
      if (samples[index].hasAny) index,
  ];
  if (readable.isEmpty) return null;
  if (target == null) return readable.first;
  final at = target.toUtc();
  for (final index in readable) {
    if (!samples[index].at.isAfter(at) && !samples[index].at.isBefore(at)) {
      return index;
    }
  }
  var best = readable.first;
  var bestDelta = samples[best].at.difference(at).abs();
  for (final index in readable.skip(1)) {
    final delta = samples[index].at.difference(at).abs();
    if (delta < bestDelta) {
      best = index;
      bestDelta = delta;
    }
  }
  return best;
}

int? previousEnvironmentIndex(List<EnvironmentSample> samples, int? index) {
  if (index == null) return null;
  for (var i = index - 1; i >= 0; i--) {
    if (samples[i].hasAny) return i;
  }
  return null;
}

int? nextEnvironmentIndex(List<EnvironmentSample> samples, int? index) {
  if (index == null) return null;
  for (var i = index + 1; i < samples.length; i++) {
    if (samples[i].hasAny) return i;
  }
  return null;
}

/// 内外温共用的纵轴取值域。负温度不夹到 0，真实零值保留。
typedef TemperatureDomain = ({double low, double high, double step});

TemperatureDomain temperatureDomain(EnvironmentSeries series) {
  final values = <double>[
    for (final sample in series.samples) ...[
      if (sample.insideTempC != null) sample.insideTempC!.toDouble(),
      if (sample.outsideTempC != null) sample.outsideTempC!.toDouble(),
    ],
  ];
  if (values.isEmpty) return (low: -1, high: 1, step: 1);
  var low = values.reduce(math.min);
  var high = values.reduce(math.max);
  final span = high - low;
  final pad = span == 0 ? math.max(1.0, high.abs() * .1) : span * .15;
  low -= pad;
  high += pad;
  if (high - low < .001) high = low + 1;
  final step = _niceStep((high - low) / 4);
  low = (low / step).floorToDouble() * step;
  high = (high / step).ceilToDouble() * step;
  if (high - low < step) high = low + step;
  return (low: _clean(low), high: _clean(high), step: _clean(step));
}

/// 刻度步长只取 1/2/5×10ⁿ，与共享图表口径一致。
double _niceStep(double raw) {
  if (raw <= 0 || !raw.isFinite) return 1;
  final magnitude = math
      .pow(10, (math.log(raw) / math.ln10).floor())
      .toDouble();
  final fraction = raw / magnitude;
  final factor = fraction <= 1
      ? 1
      : fraction <= 2
      ? 2
      : fraction <= 5
      ? 5
      : 10;
  return factor * magnitude;
}

double _clean(double value) => (value * 1000000).round() / 1000000;

int temperatureDecimals(TemperatureDomain domain) => domain.step >= 1
    ? 0
    : domain.step >= .1
    ? 1
    : 2;

List<String> temperatureAxisLabels(TemperatureDomain domain) {
  final decimals = temperatureDecimals(domain);
  return [
    for (final value in [
      domain.high,
      (domain.low + domain.high) / 2,
      domain.low,
    ])
      applyMinusSign(grouped(value, decimals: decimals)),
  ];
}

/// 读数文本：整数值不带小数，其余保留一位（外部传入的原始小数保留一位）。
String temperatureText(num value) {
  final text = value == value.roundToDouble()
      ? grouped(value, decimals: 0)
      : grouped(value, decimals: 1);
  return applyMinusSign(text);
}

/// 一条固件更新在「已完成」状态下的有效耗时：结束时间减开始时间。
Duration? firmwareDuration(dto.FirmwareUpdate update) {
  final ended = update.endedAt;
  if (update.status != 'completed' || ended == null) return null;
  final duration = ended.difference(update.startedAt);
  return duration.isNegative ? null : duration;
}

/// 更新间隔只认服务端给的 previous_completed_at 与 interval_seconds。
/// 没有前驱（任一为空）时留空，不用本地列表或相邻记录推算。
bool firmwareIntervalKnown(dto.FirmwareUpdate update) =>
    update.previousCompletedAt != null &&
    update.intervalSeconds != null &&
    update.intervalSeconds!.isFinite &&
    update.intervalSeconds! >= 0;
