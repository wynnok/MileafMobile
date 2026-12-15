/// 期间名称、步进与日期校验。日历运算由 StatisticsSelection 负责。
library;

const previous = '上一期';
const next = '下一期';
String returnTo(String period) => '回到$period';
const choose = '选择日期';
const custom = '自定义';
const futureEnd = '结束日期不能晚于今天';
const reversed = '开始日期不能晚于结束日期';
String earliest(int year) => '开始日期不能早于 $year 年';
const recordsOnly = '超过 730 天只能查看记录';
const invalid = '请选择开始日期不晚于结束日期、且不含未来日期的区间';
const empty = '请选择开始日期早于结束日期的区间';
const tooLong = '最长可选 730 天，请缩短时间段';

const weeks = ('本周', '上周', '整周');
const months = ('本月', '上月', '整月');
const years = ('本年', '去年', '全年');
String recent(int days, bool current) => current ? '近 $days 天' : '$days 天';
const customRange = '自定义区间';

const daily = (unit: '天', mileageTitle: '每日里程');
const weekly = (unit: '周', mileageTitle: '每周里程');
const monthly = (unit: '月', mileageTitle: '每月里程');
