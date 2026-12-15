/// OX-A06 电量历史的页面文案（CP02 一个概念一个词，CP11 单位中文朗读）。
library;

import '../battery_history.dart';

const pageTitle = '电量与活动';
const historyTitle = '电量历史';
const subtitle = '只展示站点记录的历史观测点，断开处不连线';

const refreshTooltip = '刷新电量历史';
const retryAction = '重试';
const retrySemanticLabel = '重试读取电量历史';

const selectedReading = '选中读数';
const liveNote = '历史观测，非实时';

const singlePointMessage = '只有一个观测点，只显示该时刻的读数';
const truncatedMessage = '覆盖不完整，无法确认连续的部分只显示观测点';
const coverageUnknownMessage = '站点没有返回覆盖区间，无法判断断点，只显示观测点';

const emptyHistoryLine = '这段时间没有电量记录';
const emptyHistoryHint = '换一个时间窗口，或稍后刷新。';
const metricEmptyMessage = '这个系列在所选期间没有可用记录';
const metricEmptyHint = '换一个系列或时间窗口。';
const errorHint = '请检查网络或站点后重试。';
const insufficient = '电量历史样本不足';
const noValueAtTime = '该时刻没有记录';
String sourceTimes(String generated, String? sampled) =>
    '服务端生成时间 $generated。${sampled == null ? '' : '最后观测时间 $sampled。'}';
String retained(String period, String start, String end) =>
    '保留上次的$period数据（$start–$end）';
const timelineSection = '活动时间线';
const chartLabel = '电量历史曲线，可用横向拖动或键盘左右键查看观测点';

const sourceNote = '每个点来自站点保存的位置采样。';
const recordsNote = '曲线在站点标记的断点或读数缺失处断开。';
const timeNote = '时间按手机时区显示，只影响日期和坐标文字，不改变请求区间。';
const caliberNote = '四个系列分别展示各自的读数。缺失的读数留空。';
const technicalNote = '观测点较多时，站点会选取部分样本用于绘图。';

String windowLabel(BatteryWindow window) => switch (window) {
  BatteryWindow.recentDay => '近 24 小时',
  BatteryWindow.recentWeek => '近 7 天',
  BatteryWindow.recentMonth => '近 30 天',
};

String metricLabel(BatteryMetric metric) => switch (metric) {
  BatteryMetric.level => '仪表电量',
  BatteryMetric.usable => '可用电量',
  BatteryMetric.ratedRange => '额定续航',
  BatteryMetric.idealRange => '理想续航',
};

String checkedNote(String time) => '本机读取时间 $time。';

String gapThresholdNote(int seconds) => '站点按原始采样判断断点，间隔超过 $seconds 秒时标记。';

String samplesLine(int points) => '窗口内 $points 个观测点';

String readoutSentence({
  required String metric,
  required String time,
  required String value,
}) => '$metric，$time，$value';

String axisUnitNote(BatteryMetric metric) => switch (metric.unit) {
  '%' => '纵轴刻度为百分比',
  _ => '纵轴刻度为公里',
};

String coverageNote(String? status) => switch (status) {
  'insufficient_data' => '站点记录了观测，但没有这个字段的值。',
  'no_records' => emptyHistoryLine,
  _ => metricEmptyHint,
};
