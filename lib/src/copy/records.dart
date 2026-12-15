const driveRecords = '行程记录';
const chargeRecords = '充电记录';
const readingChanged = '阅读条件已改变，请返回重新选择';
String viewRecords(String? range, {required bool charging}) =>
    '查看${range ?? '当天'}全部${charging ? '充电' : '行程'}';
String recordPeriod(String? metric, String range, {required bool byEnd}) =>
    '${metric == null ? '' : '$metric，'}$range，按${byEnd ? '结束' : '开始'}日期统计';
const String consumptionShort = '耗电';
const allDrives = '当天全部行程';

String chargingTitle(String bucket, int metric) {
  final period = switch (bucket) {
    'month' => '每月',
    'week' => '每周',
    _ => '每日',
  };
  return ['$period充电量', '$period已记录费用', '充入均价', '$period充电次数'][metric];
}
