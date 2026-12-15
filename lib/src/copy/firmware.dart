/// OX-A09 固件履历页面文案。
library;

const pageTitle = '固件履历';
const subtitle = '按服务端返回的顺序显示软件更新记录。';
const refreshTooltip = '刷新固件履历';
const errorHint = '确认网络与连接正常后重试。';
const retryAction = '重试';
const retryReading = '重试读取固件履历';
const insufficient = '固件履历数据不足';
const emptyTitle = '还没有固件更新记录';
const emptyHint = '车辆开始或完成软件更新后，这里会出现版本履历。';
const unsupported = '当前站点暂不支持固件履历';
const loadMore = '加载更多';
const loadingMore = '正在加载更多更新记录';
const endOfList = '已显示全部更新记录';

const ongoing = '升级中';
const completed = '已完成';
const versionMissing = '版本未记录';
const startedLabel = '开始时间';
const endedLabel = '结束时间';
const durationLabel = '有效耗时';
const intervalLabel = '更新间隔';
const previousLabel = '上次完成';
const endedOngoing = '尚未结束';
const durationOngoing = '结束后计算';
const previousMissing = '没有前驱记录';
const intervalMissing = '—';

String recordCount(int count) => '共 $count 条更新记录';
String loadedCount(int count) => '已加载 $count 条更新记录';
String versionLine(String? version) => version ?? versionMissing;
String recordSemantic({
  required String version,
  required String status,
  required String started,
  required String ended,
}) => '版本 $version，$status，开始 $started，结束 $ended';
String recordFullSemantic({
  required String version,
  required String status,
  required String started,
  required String ended,
  required String duration,
  required String previous,
  required String interval,
}) =>
    '${recordSemantic(version: version, status: status, started: started, ended: ended)}'
    '，$durationLabel $duration，$previousLabel $previous，$intervalLabel $interval';

const paginationObject = '固件更新';

const noteOrder = '按服务端返回的先后顺序显示，不按版本号或时间重新排序，同一版本可以有多条记录。';
const noteTime = '有效耗时取本次开始到完成的时长。升级中不预估耗时。更新间隔由站点提供，从上次完成算到本次开始，没有上次记录时留空。';
const noteYear = '年度更新次数需要完整的年度记录或服务端聚合结果，暂不在此页显示。';

String checkedNote(String time) => '读取于 $time';
