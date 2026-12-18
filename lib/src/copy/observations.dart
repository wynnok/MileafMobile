/// 车况、续航和刷新时间。时间参数均已转为设备日历的本地时间。
library;

import 'dates.dart' show formatDayTime, formatRelative;

const rangeSource = '根据充电记录估算，仅供观察续航变化。';
const lastRefresh = '上次刷新';

String lastRefreshLine(DateTime time, DateTime today) =>
    '$lastRefresh ${formatDayTime(time, today)}';

String summarySource(String refreshedAt) =>
    '车况$lastRefresh $refreshedAt。本期与对比分别生成，非同时快照。';

/// 状态起始句。Prism 概览在充电时写「充电始于」，其余状态沿用「状态始于」。
String stateSince(DateTime since, DateTime now, {String? label}) =>
    '${label ?? '状态'}始于 ${formatRelative(since, now)}';

String? batteryRecordLine({
  required bool hasLevel,
  required bool hasRange,
  required DateTime? recordedAt,
  required DateTime today,
}) {
  final metric = switch ((hasLevel, hasRange)) {
    (false, false) => null,
    (false, true) => '续航',
    (true, false) => '电量',
    (true, true) => '电量与续航',
  };
  if (metric == null) return null;
  return recordedAt == null
      ? '$metric记录时间未知'
      : '$metric记录于 ${formatDayTime(recordedAt, today)}';
}
