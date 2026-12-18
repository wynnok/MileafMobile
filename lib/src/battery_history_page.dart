import 'dart:async';

import 'package:flutter/material.dart';

import 'activity_timeline.dart';
import 'activity_timeline_section.dart';
import 'battery_history.dart';
import 'battery_history_chart.dart';
import 'charging_detail.dart';
import 'copy/activity.dart' as activity_copy;
import 'copy/battery.dart' as copy;
import 'copy/dates.dart' as dates;
import 'copy/messages.dart' as messages;
import 'copy/units.dart' as units;
import 'currency.dart';
import 'design/components/components.dart';
import 'design/components/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'drive_detail_page.dart';
import 'number_format.dart' show grouped;
import 'owner_contract.g.dart' as dto;
import 'owner_reads.dart';
import 'workspace.dart';

/// 电量与活动页对外暴露的阅读状态：S07 活动时间线、S08 车况都在这一层接入，
/// 不直接读页面内部字段。
class BatteryHistoryView {
  const BatteryHistoryView({
    required this.window,
    required this.metric,
    required this.from,
    required this.to,
    required this.selectedAt,
    required this.selectedValue,
    required this.readablePoints,
    required this.truncated,
    required this.gapsKnown,
    required this.timelineAvailable,
  });

  final BatteryWindow window;
  final BatteryMetric metric;
  final DateTime? from;
  final DateTime? to;

  /// 当前选中观测点（绝对时刻）；数据为空时为 null。
  final DateTime? selectedAt;
  final num? selectedValue;
  final int readablePoints;
  final bool truncated;
  final bool gapsKnown;
  final bool timelineAvailable;
}

/// S07 事件点选入口：时间线里点一个事件，就把曲线选中时刻挪到那一刻。
class BatteryHistoryLink extends ChangeNotifier {
  BatteryHistoryLink(this._select);

  final void Function(DateTime at) _select;
  BatteryHistoryView? view;

  /// 页面在每次重算后发布；联动方只读 [view]、只用 [selectTime]。
  void publish(BatteryHistoryView next) {
    view = next;
    notifyListeners();
  }

  void selectTime(DateTime at) => _select(at);
}

class BatteryHistoryPage extends StatefulWidget {
  const BatteryHistoryPage({
    super.key,
    required this.workspace,
    this.initialWindow = BatteryWindow.recentDay,
    this.initialMetric = BatteryMetric.level,
    this.onViewChanged,
    this.timelineSlot,
    this.currency,
  });

  final VehicleWorkspace workspace;
  final BatteryWindow initialWindow;
  final BatteryMetric initialMetric;
  final ValueChanged<BatteryHistoryView>? onViewChanged;

  /// 注入自定义时间线时关闭内建活动请求和联动。
  final Widget Function(BuildContext context, BatteryHistoryLink link)?
  timelineSlot;

  /// 行程／充电详情的币种偏好；缺省时页面创建并读取站点级设置。
  final CurrencySettings? currency;

  @override
  State<BatteryHistoryPage> createState() => _BatteryHistoryPageState();
}

class _BatteryHistoryPageState extends State<BatteryHistoryPage>
    with WidgetsBindingObserver {
  late BatteryWindow _window = widget.initialWindow;
  late BatteryMetric _metric = widget.initialMetric;
  late final BatteryHistoryLink _link = BatteryHistoryLink(_selectTime);
  final ScrollController _scrollController = ScrollController();

  dto.OwnerResultBatteryHistoryPoint? _data;
  BatterySeries? _series;
  DateTime? _from;
  DateTime? _to;
  DateTime? _selectedAt;
  int? _selectedIndex;
  DateTime? _checkedAt;
  String? _error;
  bool _loading = true;
  bool _unsupportedHistory = false;
  bool _timelineAvailable = false;
  int _token = 0;
  int? _selectedId;
  int _revision = 0;

  late final CurrencySettings _currency;
  late final bool _ownsCurrency;

  List<dto.ActivityEvent> _events = const [];
  // The cursor binds to the original query, while the visible range ends at as_of.
  OwnerRange? _timelineRange;
  OwnerRange? _timelineRequest;
  DateTime? _timelineEnd;
  String? _timelineStatus;
  String? _nextCursor;
  String? _selectedEventId;
  bool _timelineLoaded = false;
  bool _timelineLoading = false;
  bool _timelineLoadingMore = false;
  bool _timelineFailed = false;
  bool _timelineMoreFailed = false;
  DateTime? _timelineCheckedAt;
  int _timelineGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedId = widget.workspace.selectedId;
    _revision = widget.workspace.revision;
    widget.workspace.addListener(_onWorkspaceChanged);
    _ownsCurrency = widget.currency == null;
    _currency =
        widget.currency ??
        CurrencySettings(
          widget.workspace.session.current?.site.uri.toString() ?? '',
          PreferenceCurrencyStore(),
        );
    if (_ownsCurrency) {
      unawaited(_currency.restore().catchError((_) {}));
    }
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.workspace.removeListener(_onWorkspaceChanged);
    _link.dispose();
    _scrollController.dispose();
    if (_ownsCurrency) _currency.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      widget.workspace.foreground();
    }
  }

  void _onWorkspaceChanged() {
    final workspace = widget.workspace;
    if (workspace.selectedId == _selectedId &&
        workspace.revision == _revision) {
      return;
    }
    _selectedId = workspace.selectedId;
    _revision = workspace.revision;
    _data = null;
    _series = null;
    _checkedAt = null;
    _timelineAvailable = false;
    _unsupportedHistory = false;
    _from = null;
    _to = null;
    _selectedAt = null;
    _selectedIndex = null;
    _resetTimeline();
    _publish();
    if (_selectedId == null || workspace.session.current == null) {
      _token++;
      setState(() => _loading = false);
      return;
    }
    _load();
  }

  void _resetTimeline() {
    _timelineGeneration++;
    _timelineEnd = null;
    _timelineRequest = null;
    _events = const [];
    _timelineRange = null;
    _timelineStatus = null;
    _nextCursor = null;
    _selectedEventId = null;
    _timelineLoaded = false;
    _timelineLoading = false;
    _timelineLoadingMore = false;
    _timelineFailed = false;
    _timelineMoreFailed = false;
    _timelineCheckedAt = null;
  }

  DateTime _now() => widget.workspace.session.now();

  CalendarContext? get _calendar => widget.workspace.calendar;

  String get _timeZone => _calendar?.identifier ?? 'UTC';

  DateTime _wall(DateTime instant) =>
      _calendar?.local(instant) ?? instant.toUtc();

  DateTime _todayWall() => _wall(_now());

  String _dateText(DateTime at) => dates.formatDayTime(_wall(at), _todayWall());

  /// 卡头区间与保留错误文案同源：都用手机墙钟，不在两处各写一套格式。
  PeriodRange? get _periodRange {
    final from = _series?.from ?? _from;
    final to = _series?.to ?? _to;
    if (from == null || to == null) return null;
    final text = '${_dateText(from)}${dates.rangeSeparator}${_dateText(to)}';
    return (text: text, reading: dates.readRangeLabel(text));
  }

  String _valueText(num value) =>
      units.valueUnit(value, _metric.unit, decimals: _metric.decimals);

  String _tickLabel(DateTime at) {
    final wall = _wall(at);
    if (_window == BatteryWindow.recentDay) return dates.formatTime(wall);
    return dates.formatDay(wall, _todayWall());
  }

  BatteryWindow? _retryWindow;

  Future<void> _load({bool force = false, BatteryWindow? target}) async {
    final token = ++_token;
    final requested = target ?? _window;
    final previousWindow = _window;
    final workspace = widget.workspace;
    setState(() {
      _loading = true;
      _error = null;
      _retryWindow = null;
    });
    try {
      final reads = await OwnerReads.open(workspace, force: force);
      if (!mounted || token != _token) return;
      final range = batteryRange(
        now: _now().toUtc(),
        window: requested,
        timeZone: _timeZone,
      );
      _timelineAvailable = reads.supports(OwnerFeature.activityTimeline);
      if (_data == null) {
        _from = range.from;
        _to = range.to;
        _window = requested;
      }
      if (!_timelineAvailable) _resetTimeline();
      // 两路独立读取。保留旧曲线时，只联动同一窗口的活动。
      _startTimelineReload(
        range,
        windowChanged: previousWindow != requested || !_sameWindow,
        force: force,
        reads: reads,
      );
      final result = reads.supports(OwnerFeature.batteryHistory)
          ? await reads.battery(range, force: force)
          : null;
      if (!mounted || token != _token) return;
      final data = result?.data;
      final end = data == null ? range.to : dto.instant(data.query['to']);
      final available = data != null && data.status == 'available';
      final series = available
          ? batterySeries(data, metric: _metric, from: range.from, to: end)
          : null;
      setState(() {
        _window = requested;
        _unsupportedHistory = data == null || data.status == 'unsupported';
        _data = data;
        _checkedAt = result?.checkedAt;
        _from = range.from;
        _to = end;
        _series = series;
        if (series == null) {
          _selectedAt = null;
          _selectedIndex = null;
        } else {
          _selectNearest(_selectedAt);
        }
      });
    } catch (_) {
      if (!mounted || token != _token) return;
      _retryWindow = requested;
      _error = messages.readFailedMessage(copy.historyTitle);
    } finally {
      if (mounted && token == _token) {
        setState(() => _loading = false);
        _publish();
      }
    }
  }

  void _retry() => _load(force: true, target: _retryWindow);

  static const _timelinePageSize = 20;

  void _startTimelineReload(
    OwnerRange next, {
    required bool windowChanged,
    required bool force,
    required OwnerReads reads,
  }) {
    if (!_timelineAvailable || widget.timelineSlot != null) return;
    final previousRange = _timelineRequest;
    final changed =
        previousRange == null ||
        previousRange.from != next.from ||
        previousRange.to != next.to ||
        previousRange.tz != next.tz;
    if (!changed && !force) return;
    unawaited(
      _reloadTimeline(
        next,
        force: force,
        reads: reads,
        clear: changed && windowChanged,
      ),
    );
  }

  Future<void> _reloadTimeline(
    OwnerRange range, {
    required bool force,
    required OwnerReads? reads,
    required bool clear,
  }) async {
    final generation = ++_timelineGeneration;
    setState(() {
      _timelineRequest = range;
      _timelineLoading = true;
      _timelineFailed = false;
      _timelineMoreFailed = false;
      _timelineLoadingMore = false;
      if (clear) {
        _timelineRange = null;
        _timelineEnd = null;
        _events = const [];
        _nextCursor = null;
        _timelineStatus = null;
        _timelineLoaded = false;
        _timelineCheckedAt = null;
        _selectedEventId = null;
      }
    });
    try {
      final owner = reads ?? await OwnerReads.open(widget.workspace);
      if (!mounted || generation != _timelineGeneration) return;
      final result = await owner.timeline(
        range,
        limit: _timelinePageSize,
        force: force,
      );
      if (!mounted || generation != _timelineGeneration) return;
      final next = mergeActivityEvents(const [], result.data.items);
      setState(() {
        _timelineRange = range;
        _timelineEnd = dto.instant(result.data.query['to']);
        _events = next;
        _nextCursor = result.data.nextCursor;
        _timelineStatus = result.data.status;
        _timelineCheckedAt = result.checkedAt;
        _timelineLoaded = true;
        if (_selectedEventId != null &&
            !next.any((event) => event.eventId == _selectedEventId)) {
          _selectedEventId = null;
        }
      });
    } catch (_) {
      if (!mounted || generation != _timelineGeneration) return;
      setState(() => _timelineFailed = true);
    } finally {
      if (mounted && generation == _timelineGeneration) {
        setState(() => _timelineLoading = false);
      }
    }
  }

  void _retryTimeline() {
    final range = _timelineRequest;
    if (range == null || _timelineLoading) return;
    unawaited(_reloadTimeline(range, force: true, reads: null, clear: false));
  }

  Future<void> _loadMoreTimeline() async {
    final cursor = _nextCursor;
    final range = _timelineRange;
    if (cursor == null || cursor.isEmpty || range == null) return;
    if (_timelineLoading || _timelineLoadingMore) return;
    final generation = _timelineGeneration;
    setState(() {
      _timelineLoadingMore = true;
      _timelineMoreFailed = false;
    });
    try {
      final reads = await OwnerReads.open(widget.workspace);
      if (!mounted || generation != _timelineGeneration) return;
      final result = await reads.timeline(
        range,
        limit: _timelinePageSize,
        cursor: cursor,
      );
      if (!mounted || generation != _timelineGeneration) return;
      if (result.data.nextCursor == cursor ||
          result.data.status == 'unsupported' ||
          result.data.status == 'insufficient_data') {
        throw const FormatException();
      }
      final merged = mergeActivityEvents(_events, result.data.items);
      final nextCursor = result.data.nextCursor;
      setState(() {
        _events = merged;
        _nextCursor = nextCursor;
        if (_selectedEventId != null &&
            !merged.any((event) => event.eventId == _selectedEventId)) {
          _selectedEventId = null;
        }
      });
    } catch (_) {
      if (!mounted || generation != _timelineGeneration) return;
      setState(() => _timelineMoreFailed = true);
    } finally {
      if (mounted && generation == _timelineGeneration) {
        setState(() => _timelineLoadingMore = false);
      }
    }
  }

  void _selectEvent(dto.ActivityEvent event) {
    setState(() => _selectedEventId = event.eventId);
  }

  void _clearSelectedEvent() {
    if (_selectedEventId == null) return;
    setState(() => _selectedEventId = null);
  }

  dto.ActivityEvent? get _selectedEvent {
    final selected = _selectedEventId;
    if (selected == null) return null;
    for (final event in _events) {
      if (event.eventId == selected) return event;
    }
    return null;
  }

  List<ActivityChartSpan> _activityBands() {
    final from = _from;
    final to = _to;
    if (from == null || to == null || _events.isEmpty) return const [];
    return activityChartSpans(_events, from, to);
  }

  String _activityRangeText(DateTime start, DateTime end) =>
      dates.formatTimeRange(_wall(start), _wall(end), today: _todayWall());

  Future<void> _openDrive(int id) async {
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => DriveDetailPage(workspace: widget.workspace, id: id),
      ),
    );
  }

  Future<void> _openCharging(int id) async {
    if (!mounted) return;
    await openChargingDetail(context, widget.workspace, _currency, id);
  }

  void _selectNearest(DateTime? target) {
    final series = _series;
    if (series == null) return;
    final index = nearestSampleIndex(series.samples, target);
    _selectedIndex = index;
    _selectedAt = index == null ? null : series.samples[index].at;
  }

  void _selectTime(DateTime at) {
    if (_series == null) return;
    setState(() => _selectNearest(at));
    _publish();
  }

  void _selectIndex(int index) {
    final series = _series;
    if (series == null) return;
    setState(() {
      _selectedIndex = index;
      _selectedAt = series.samples[index].at;
    });
    _publish();
  }

  bool get _sameWindow =>
      _timelineRequest == null ||
      _timelineRequest!.to.difference(_timelineRequest!.from) == _window.span;

  void _changeWindow(BatteryWindow window) {
    if (window == _window && _sameWindow) return;
    _load(target: window);
  }

  void _changeMetric(BatteryMetric metric) {
    if (metric == _metric) return;
    final previous = _selectedAt;
    setState(() {
      _metric = metric;
      final data = _data;
      if (data?.status == 'available' && _from != null && _to != null) {
        _series = batterySeries(data!, metric: metric, from: _from!, to: _to!);
        _selectNearest(previous);
      }
    });
    _publish();
  }

  void _publish() {
    final series = _series;
    final index = _selectedIndex;
    final view = BatteryHistoryView(
      window: _window,
      metric: _metric,
      from: _from,
      to: _to,
      selectedAt: _selectedAt,
      selectedValue: index == null ? null : series?.samples[index].value,
      readablePoints: series?.readablePoints ?? 0,
      truncated: series?.truncated ?? false,
      gapsKnown: series?.gapsKnown ?? false,
      timelineAvailable: _timelineAvailable,
    );
    _link.publish(view);
    widget.onViewChanged?.call(view);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final series = _series;
    final canLink =
        _sameWindow &&
        series != null &&
        !series.isEmpty &&
        _timelineStatus != 'unsupported';
    final content = <Widget>[
      _periodRow(context),
      Padding(
        padding: const EdgeInsets.only(top: MileafSpace.s8),
        child: Text(
          copy.subtitle,
          style: type.footnote.copyWith(color: colors.textSecondary),
        ),
      ),
      if (_calendar?.fallback ?? true)
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s8),
          child: InlineBanner(
            message: messages.timezoneUnreadableMessage(),
            tone: BannerTone.neutral,
          ),
        ),
      if (_loading) const MileafProgressLine(),
      if (_error != null && (_data == null || _unsupportedHistory))
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: StateView(
            kind: StateViewKind.error,
            title: _error!,
            message: copy.errorHint,
            actionLabel: copy.retryAction,
            actionSemanticLabel: copy.retrySemanticLabel,
            onAction: _retry,
          ),
        )
      else if (_unsupportedHistory)
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: StateView(
            kind: StateViewKind.empty,
            title: messages.unsupportedMessage(copy.historyTitle),
          ),
        )
      else if (_data != null) ...[
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: InlineBanner(
              message:
                  '$_error  ${copy.retained(copy.windowLabel(_window), _dateText(_from!), _dateText(_to!))}',
              tone: BannerTone.error,
              actionLabel: copy.retryAction,
              actionSemanticLabel: copy.retrySemanticLabel,
              onAction: _retry,
            ),
          ),
        if (_data!.status == 'insufficient_data')
          const StateView(
            kind: StateViewKind.empty,
            title: copy.insufficient,
            message: copy.metricEmptyHint,
          )
        else if (series == null || series.points == 0)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: StateView(
              kind: StateViewKind.empty,
              title: copy.emptyHistoryLine,
              message: copy.emptyHistoryHint,
              actionLabel: copy.retryAction,
              actionSemanticLabel: copy.retrySemanticLabel,
              onAction: () => _load(force: true),
            ),
          )
        else if (series.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: StateView(
              kind: StateViewKind.empty,
              title: copy.metricEmptyMessage,
              message: copy.coverageNote(metricCoverageStatus(_data!, _metric)),
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: _reading(context, series),
          ),
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: _chart(context, series),
          ),
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.section),
            child: _notes(context),
          ),
        ],
      ],
      if (_timelineAvailable) ...[
        const SizedBox(height: MileafSpace.section),
        Padding(
          padding: const EdgeInsets.only(bottom: MileafSpace.s8),
          child: Text(
            copy.timelineSection,
            style: type.title2.copyWith(color: colors.text),
          ),
        ),
        if (widget.timelineSlot != null)
          widget.timelineSlot!(context, _link)
        else ...[
          Text(
            activity_copy.sectionIntro,
            style: type.footnote.copyWith(color: colors.textSecondary),
          ),
          if (_timelineRange != null && _timelineEnd != null)
            Text(
              activity_copy.timelineRange(
                _dateText(_timelineRange!.from),
                _dateText(_timelineEnd!),
              ),
              style: type.footnote.copyWith(color: colors.textSecondary),
            ),
          if (canLink && _events.isNotEmpty)
            Text(
              activity_copy.sectionHint,
              style: type.footnote.copyWith(color: colors.textMuted),
            ),
          ActivityTimelineSection(
            events: _events,
            status: _timelineStatus,
            loaded: _timelineLoaded,
            loading: _timelineLoading,
            loadingMore: _timelineLoadingMore,
            failed: _timelineFailed,
            moreFailed: _timelineMoreFailed,
            hasMore: _nextCursor != null && _nextCursor!.isNotEmpty,
            selectedEventId: canLink ? _selectedEventId : null,
            today: _todayWall(),
            toWall: _wall,
            onRetry: _retryTimeline,
            onLoadMore: _loadMoreTimeline,
            onSelectEvent: canLink ? _selectEvent : null,
            onOpenDrive: _openDrive,
            onOpenCharging: _openCharging,
          ),
          if (_timelineCheckedAt != null)
            Padding(
              padding: const EdgeInsets.only(top: MileafSpace.s8),
              child: Text(
                activity_copy.timelineCheckedNote(
                  dates.formatPrecise(_wall(_timelineCheckedAt!)),
                ),
                style: type.footnote.copyWith(color: colors.textSecondary),
              ),
            ),
        ],
      ],
      const SizedBox(height: MileafSpace.section),
    ];
    return Scaffold(
      key: const ValueKey('battery-history-page'),
      appBar: mileafPageBar(context, title: const Text(copy.pageTitle)),
      body: MileafContent(
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: MileafLayout.pagePadding(context, top: MileafSpace.s8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: content,
          ),
        ),
      ),
    );
  }

  /// Prism S15.1：窗口选择属于控制面，用期间行（分段轨道 + 行尾刷新圆钮），
  /// 不再包一张内容卡；加载中只禁用按下，不收起轨道。
  Widget _periodRow(BuildContext context) {
    return MileafPeriodRow(
      trailing: MileafIconButton(
        icon: MileafIconName.refresh,
        tooltip: copy.refreshTooltip,
        fill: MileafIconButtonFill.surface,
        onPressed: _loading ? null : () => _load(force: true),
      ),
      children: [
        for (final window in BatteryWindow.values)
          StatusChip(
            label: copy.windowLabel(window),
            selected: window == _window,
            onTap: _loading ? null : () => _changeWindow(window),
          ),
      ],
    );
  }

  /// 四个系列是控制面（切的是曲线与读数），并排等宽放在焦点卡发丝线之后：
  /// 读数卡先给出当前值，紧接着就是可切换的系列，不用回页顶找。
  Widget _metricChips() {
    return ChipRow(
      equalWidth: true,
      children: [
        for (final metric in BatteryMetric.values)
          StatusChip(
            label: copy.metricLabel(metric),
            selected: metric == _metric,
            onTap: () => _changeMetric(metric),
          ),
      ],
    );
  }

  /// Prism S15.1 焦点卡：卡头（电池图标 +「选中读数」+ 本窗口区间）→ 大号
  /// 读数与口径旁注 → 发丝线 → 四个系列的等宽分段。区间只在这里出现一次。
  Widget _reading(BuildContext context, BatterySeries series) {
    final energy = MileafDataDomain.energy.hue;
    final index = _selectedIndex;
    final value = index == null ? null : series.samples[index].value;
    return MileafModuleCard.focused(
      key: const ValueKey('battery-reading'),
      hue: value == null ? null : energy,
      padding: const EdgeInsets.all(MileafSpace.cardInset),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(
          MileafSpace.cardInset,
          0,
          MileafSpace.cardInset,
          MileafSpace.cardInset,
        ),
        child: _metricChips(),
      ),
      child: Builder(
        builder: (context) {
          final colors = context.colors;
          final type = context.type;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MileafPeriodHeader(
                label: copy.selectedReading,
                range: _periodRange,
                leading: MileafIcon(
                  MileafIconName.battery,
                  size: MileafIconMetrics.cardIcon,
                  color: colors.textMuted,
                ),
              ),
              const SizedBox(height: MileafSpace.s12),
              MileafNumber(
                value: value == null
                    ? null
                    : grouped(value, decimals: _metric.decimals),
                unit: _metric.unit,
                scale: MetricValueScale.metricLg,
                onHero: true,
              ),
              const SizedBox(height: MileafSpace.s4),
              Text(
                copy.liveNote,
                style: type.footnote.copyWith(color: colors.heroFaint),
              ),
              const SizedBox(height: MileafSpace.s12),
              Container(height: MileafStroke.painted, color: colors.lineStrong),
            ],
          );
        },
      ),
    );
  }

  Widget _chart(BuildContext context, BatterySeries series) {
    final colors = context.colors;
    final type = context.type;
    final selectedAt = _selectedAt;
    final index = _selectedIndex;
    final value = index == null ? null : series.samples[index].value;
    final previous = previousReadableIndex(series.samples, index);
    final next = nextReadableIndex(series.samples, index);
    final bands = _sameWindow && _timelineAvailable
        ? _activityBands()
        : const <ActivityChartSpan>[];
    final selectedEvent = _selectedEvent;
    return MileafModuleCard(
      hue: MileafDataDomain.energy.hue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MileafPeriodHeader(
            label: copy.historyTitle,
            leading: MileafIconBadge(
              MileafIconName.battery,
              hue: MileafDataDomain.energy.hue,
            ),
          ),
          const SizedBox(height: MileafSpace.s12),
          if (series.truncated)
            Padding(
              padding: const EdgeInsets.only(bottom: MileafSpace.s8),
              child: InlineBanner(
                message: copy.truncatedMessage,
                tone: BannerTone.warning,
              ),
            ),
          if (!series.gapsKnown)
            Padding(
              padding: const EdgeInsets.only(bottom: MileafSpace.s8),
              child: InlineBanner(
                message: copy.coverageUnknownMessage,
                tone: BannerTone.neutral,
              ),
            ),
          MileafChartReadout(
            sentence: copy.readoutSentence(
              metric: copy.metricLabel(_metric),
              time: selectedAt == null ? '' : _dateText(selectedAt),
              value: value == null
                  ? copy.noValueAtTime
                  : _metric.unit == '%'
                  ? '${units.semanticsUnit('%')}${grouped(value, decimals: _metric.decimals)}'
                  : units.valueUnit(
                      value,
                      units.semanticsUnit(_metric.unit),
                      decimals: _metric.decimals,
                    ),
            ),
            date: selectedAt == null ? '' : _dateText(selectedAt),
            value: value == null ? copy.noValueAtTime : _valueText(value),
            contextLine: copy.samplesLine(series.readablePoints),
            dateStyle: type.subheadline.copyWith(color: colors.textSecondary),
            valueStyle: type.metricSm.copyWith(color: colors.text),
            contextStyle: type.footnote.copyWith(color: colors.textSecondary),
            colors: colors,
            type: type,
            onPrevious: previous == null ? null : () => _selectIndex(previous),
            onNext: next == null ? null : () => _selectIndex(next),
          ),
          const SizedBox(height: MileafSpace.s8),
          if (selectedAt != null)
            BatteryHistoryChart(
              key: const ValueKey('battery-history-chart'),
              series: series,
              selectedAt: selectedAt,
              onSelect: _selectTime,
              tickLabel: _tickLabel,
              activityBands: bands,
              highlightedEventId: _timelineAvailable ? _selectedEventId : null,
              // Prism S15.1：曲线卡高 160；大字下抬到 240，轴文字不挤。
              height: MileafLayout.largeText(context) ? 240 : 160,
            ),
          if (series.readablePoints == 1)
            Padding(
              padding: const EdgeInsets.only(top: MileafSpace.s8),
              child: Text(
                copy.singlePointMessage,
                style: type.footnote.copyWith(color: colors.textSecondary),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s8),
            child: Text(
              copy.axisUnitNote(_metric),
              style: type.footnote.copyWith(color: colors.textSecondary),
            ),
          ),
          if (_sameWindow &&
              _timelineAvailable &&
              widget.timelineSlot == null &&
              _timelineStatus != 'unsupported') ...[
            const SizedBox(height: MileafSpace.s12),
            _activitySelectionHint(context),
            if (selectedEvent != null) ...[
              const SizedBox(height: MileafSpace.s8),
              _highlightedActivity(context, selectedEvent),
            ],
            if (bands.isNotEmpty) ...[
              const SizedBox(height: MileafSpace.s12),
              _activityBandLegend(context, bands),
            ],
          ],
        ],
      ),
    );
  }

  String _activitySummary(dto.ActivityEvent event) => activity_copy.joinParts([
    activity_copy.eventTitle(activityKindOf(event), event.recordId),
    _activityRangeText(event.intersectionStart, event.intersectionEnd),
  ]);

  Widget _activitySelectionHint(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final style = type.footnote.copyWith(color: colors.textSecondary);
    final selectedAt = _selectedAt;
    if (selectedAt == null) {
      return Text(activity_copy.selectionPrompt, style: style);
    }
    if (!_timelineLoaded) {
      return Text(
        _timelineFailed
            ? activity_copy.selectionFailed
            : activity_copy.selectionLoading,
        style: style,
      );
    }
    if (_timelineRange == null ||
        _timelineEnd == null ||
        selectedAt.isBefore(_timelineRange!.from) ||
        !selectedAt.isBefore(_timelineEnd!)) {
      return Text(activity_copy.selectionNoneIncomplete, style: style);
    }
    final matches = activityEventsAt(_events, selectedAt);
    if (matches.isEmpty) {
      if (_timelineFailed) {
        return Text(activity_copy.selectionFailed, style: style);
      }
      // Only a complete availability answer can say no loaded activity
      // intersects this selection. "insufficient_data"/"unsupported" and an
      // open cursor both keep the wording qualified.
      final statusPartial =
          _timelineStatus != null &&
          _timelineStatus != 'available' &&
          _timelineStatus != 'no_records';
      final incomplete =
          statusPartial ||
          _timelineLoading ||
          (_nextCursor != null && _nextCursor!.isNotEmpty) ||
          _timelineLoadingMore;
      return Text(
        incomplete
            ? activity_copy.selectionNoneIncomplete
            : activity_copy.selectionNone,
        style: style,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          activity_copy.selectionPointTitle(_dateText(selectedAt)),
          style: type.subheadline.copyWith(color: colors.text),
        ),
        const SizedBox(height: MileafSpace.s4),
        Text(activity_copy.selectionMatches(matches.length), style: style),
        const SizedBox(height: MileafSpace.s4),
        for (final event in matches)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s4),
            child: Text(
              _activitySummary(event),
              style: type.subheadline.copyWith(color: colors.textSecondary),
            ),
          ),
        if (matches.length > 1) ...[
          const SizedBox(height: MileafSpace.s4),
          Text(activity_copy.selectionOverlap, style: style),
        ],
      ],
    );
  }

  Widget _highlightedActivity(BuildContext context, dto.ActivityEvent event) {
    final colors = context.colors;
    final type = context.type;
    final kind = activityKindOf(event);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          activity_copy.highlightNotice(
            activity_copy.eventTitle(kind, event.recordId),
            _activityRangeText(event.intersectionStart, event.intersectionEnd),
          ),
          style: type.footnote.copyWith(color: colors.text),
        ),
        const SizedBox(height: MileafSpace.s4),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: MileafButton(
            key: const ValueKey('activity-clear-highlight'),
            label: activity_copy.clearHighlight,
            kind: MileafButtonKind.ghost,
            onPressed: _clearSelectedEvent,
          ),
        ),
      ],
    );
  }

  Widget _activityBandLegend(
    BuildContext context,
    List<ActivityChartSpan> bands,
  ) {
    final colors = context.colors;
    final type = context.type;
    final kinds = [
      for (final kind in ActivityKind.values)
        if (bands.any((band) => band.kind == kind)) kind,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          activity_copy.bandLegendTitle,
          style: type.subheadline.copyWith(color: colors.text),
        ),
        const SizedBox(height: MileafSpace.s4),
        Wrap(
          spacing: MileafSpace.s12,
          runSpacing: MileafSpace.s4,
          children: [
            for (final kind in kinds)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: MileafSpace.s8,
                    height: MileafSpace.s8,
                    decoration: BoxDecoration(
                      color: activityKindHue(kind).solid(colors),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: MileafSpace.s4),
                  Text(
                    activity_copy.kindLabel(kind),
                    style: type.footnote.copyWith(color: colors.textSecondary),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: MileafSpace.s4),
        Text(
          activity_copy.bandNote,
          style: type.footnote.copyWith(color: colors.textMuted),
        ),
      ],
    );
  }

  Widget _notes(BuildContext context) {
    final data = _data;
    final checkedAt = _checkedAt;
    return MileafDataNotes(
      groups: [
        MileafDataNoteGroup(
          category: DataNoteCategory.source,
          note: copy.sourceNote,
        ),
        MileafDataNoteGroup(
          category: DataNoteCategory.records,
          note: copy.recordsNote,
        ),
        MileafDataNoteGroup(
          category: DataNoteCategory.time,
          note: copy.timeNote,
        ),
        MileafDataNoteGroup(
          category: DataNoteCategory.caliber,
          note: copy.caliberNote,
        ),
        MileafDataNoteGroup(
          category: DataNoteCategory.technical,
          note: [
            copy.technicalNote,
            if (data != null) copy.gapThresholdNote(maxGapSeconds(data)),
            if (data != null)
              copy.sourceTimes(
                dates.formatPrecise(_wall(data.asOf)),
                data.sourceLastAt == null
                    ? null
                    : dates.formatPrecise(_wall(data.sourceLastAt!)),
              ),
            if (checkedAt != null)
              copy.checkedNote(dates.formatPrecise(_wall(checkedAt))),
          ].join(' '),
        ),
      ],
    );
  }
}

/// 从概览等入口打开电量与活动页。返回后由调用方决定是否恢复滚动位置。
Future<void> openBatteryHistory(
  BuildContext context,
  VehicleWorkspace workspace, {
  BatteryWindow window = BatteryWindow.recentDay,
  BatteryMetric metric = BatteryMetric.level,
  ValueChanged<BatteryHistoryView>? onViewChanged,
  Widget Function(BuildContext context, BatteryHistoryLink link)? timelineSlot,
  CurrencySettings? currency,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => BatteryHistoryPage(
        workspace: workspace,
        initialWindow: window,
        initialMetric: metric,
        onViewChanged: onViewChanged,
        timelineSlot: timelineSlot,
        currency: currency,
      ),
    ),
  );
}
