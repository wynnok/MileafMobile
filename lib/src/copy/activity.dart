/// OX-A07 电量与活动页面的活动时间线文案。
library;

import '../activity_timeline.dart';

const sectionIntro = '按实际发生时间与自然日排列。事件可重叠，跨日事件在每个相交日期下出现。';
const sectionHint = '选择事件，可在电量曲线上查看对应的时间范围。';
const loading = '正在加载活动';
const retryAction = '重新加载活动';
const retrySemanticLabel = '重新加载活动时间线';
const loadFailed = '活动时间线没有加载出来';
const loadFailedHint = '电量历史仍可查看；可以单独重新加载活动。';
const unsupported = '当前站点不支持活动时间线';
const insufficient = '这段时间的活动数据不足';
const emptyTitle = '这段时间没有活动记录';
const emptyHint = '当前查询范围内没有返回活动记录。';
const retained = '活动时间线刷新失败，已保留上次加载的活动。';
const incomplete = '活动尚未全部加载';
const incompleteHint = '还可以继续加载更早的活动；加载完整前，不能据此判断这段时间没有活动。';
const loadMore = '加载更多活动';
const loadingMore = '正在加载更多活动';
const moreFailed = '更多活动没有加载出来';
const moreFailedHint = '已加载的活动仍然保留，可以重试加载更多。';
const moreRetry = '重试加载更多';
const ongoing = '未结束';
const crossDay = '跨日';
const startsBefore = '始于窗口之前';
const endsAfter = '止于窗口之后';
const originalTimeLabel = '原始起止';
const shownTimeLabel = '窗口内相交';
const selectedBadge = '已在曲线高亮';
const clearHighlight = '清除高亮';
const selectionPrompt = '在曲线上选一个时间点，查看与它相交的已加载活动。';
const selectionLoading = '正在加载活动；加载完成前，不能判断这个时刻是否无活动。';
const selectionFailed = '活动时间线没有加载出来，暂时不能判断这个时刻的相交活动。';
const selectionNone = '已加载的活动里，没有与这个时刻相交的事件。';
const selectionNoneIncomplete = '已加载的活动里没有与这个时刻相交的事件；活动尚未加载完整。';
const selectionOverlap = '同一时刻可以相交多个事件。';
String selectionPointTitle(String time) => '选点 $time 的已加载活动';
String selectionMatches(int count) => '选点处有 $count 条已加载活动与之相交。';
const bandLegendTitle = '图下事件带';
const bandNote = '事件带只显示已加载的活动，并按曲线时间范围裁剪。重叠时分泳道显示，超过三条时同泳道叠放。';
const scopeNote = '状态段来自站点记录。未结束只表示记录仍开放，不等同于正在充电。';
const boundaryNote = '事件按窗口裁剪后显示。事件未加载完整时，不能据此判断某段时间没有活动。';

String kindLabel(ActivityKind kind) => switch (kind) {
  ActivityKind.drive => '行程',
  ActivityKind.charging => '充电',
  ActivityKind.online => '在线',
  ActivityKind.asleep => '休眠',
  ActivityKind.offline => '离线',
  ActivityKind.unknown => '状态段',
};

String eventTitle(ActivityKind kind, int recordId) => switch (kind) {
  ActivityKind.drive => '行程 $recordId',
  ActivityKind.charging => '充电 $recordId',
  _ => kindLabel(kind),
};

String detailActionLabel(ActivityKind kind) => switch (kind) {
  ActivityKind.drive => '查看行程',
  ActivityKind.charging => '查看充电',
  _ => '',
};

String eventCount(int count) => '$count 条活动';
String highlightNotice(String title, String range) =>
    '已在曲线高亮 $title 的时间范围：$range';
String timelineRange(String start, String end) => '活动范围 $start–$end';
String timelineCheckedNote(String time) => '本机读取时间 $time。';
String joinParts(List<String> parts) => parts.join('，');
