import 'package:flutter/material.dart';

import 'battery_history.dart';
import 'battery_history_chart.dart';
import 'copy/battery.dart' as copy;
import 'copy/dates.dart' as dates;
import 'copy/messages.dart' as messages;
import 'copy/units.dart' as units;
import 'design/components/components.dart';
import 'design/components/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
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
  });

  final VehicleWorkspace workspace;
  final BatteryWindow initialWindow;
  final BatteryMetric initialMetric;
  final ValueChanged<BatteryHistoryView>? onViewChanged;

  /// S07 的时间线接入位：页面只提供位置与共享状态，不实现完整时间线。
  final Widget Function(BuildContext context, BatteryHistoryLink link)?
  timelineSlot;

  @override
  State<BatteryHistoryPage> createState() => _BatteryHistoryPageState();
}

class _BatteryHistoryPageState extends State<BatteryHistoryPage>
    with WidgetsBindingObserver {
  late BatteryWindow _window = widget.initialWindow;
  late BatteryMetric _metric = widget.initialMetric;
  late final BatteryHistoryLink _link = BatteryHistoryLink(_selectTime);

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedId = widget.workspace.selectedId;
    _revision = widget.workspace.revision;
    widget.workspace.addListener(_onWorkspaceChanged);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.workspace.removeListener(_onWorkspaceChanged);
    _link.dispose();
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
    _publish();
    if (_selectedId == null || workspace.session.current == null) {
      _token++;
      setState(() => _loading = false);
      return;
    }
    _load();
  }

  DateTime _now() => widget.workspace.session.now();

  CalendarContext? get _calendar => widget.workspace.calendar;

  String get _timeZone => _calendar?.identifier ?? 'UTC';

  DateTime _wall(DateTime instant) =>
      _calendar?.local(instant) ?? instant.toUtc();

  DateTime _todayWall() => _wall(_now());

  String _dateText(DateTime at) => dates.formatDayTime(_wall(at), _todayWall());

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

  void _changeWindow(BatteryWindow window) {
    if (window == _window) return;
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
    final content = <Widget>[
      SectionHeader(
        title: copy.historyTitle,
        action: MileafIconButton(
          icon: MileafIconName.refresh,
          tooltip: copy.refreshTooltip,
          onPressed: _loading ? null : () => _load(force: true),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: MileafSpace.s4),
        child: Text(
          copy.subtitle,
          style: type.subheadline.copyWith(color: colors.textSecondary),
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
      if (_error != null && _data == null)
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
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: _controls(context),
        ),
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
      if (widget.timelineSlot != null && _timelineAvailable) ...[
        const SizedBox(height: MileafSpace.section),
        Padding(
          padding: const EdgeInsets.only(bottom: MileafSpace.s8),
          child: Text(
            copy.timelineSection,
            style: type.title2.copyWith(color: colors.text),
          ),
        ),
        widget.timelineSlot!(context, _link),
      ],
      const SizedBox(height: MileafSpace.section),
    ];
    return Scaffold(
      key: const ValueKey('battery-history-page'),
      appBar: mileafPageBar(context, title: const Text(copy.pageTitle)),
      body: MileafContent(
        child: SingleChildScrollView(
          padding: MileafLayout.pagePadding(context, top: MileafSpace.s8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: content,
          ),
        ),
      ),
    );
  }

  Widget _controls(BuildContext context) {
    return MileafModuleCard(
      hue: MileafDataDomain.energy.hue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChipRow(
            children: [
              for (final window in BatteryWindow.values)
                StatusChip(
                  label: copy.windowLabel(window),
                  selected: window == _window,
                  onTap: _loading ? null : () => _changeWindow(window),
                ),
            ],
          ),
          const SizedBox(height: MileafSpace.s12),
          ChipRow(
            children: [
              for (final metric in BatteryMetric.values)
                StatusChip(
                  label: copy.metricLabel(metric),
                  selected: metric == _metric,
                  onTap: () => _changeMetric(metric),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _reading(BuildContext context, BatterySeries series) {
    final colors = context.colors;
    final type = context.type;
    final index = _selectedIndex;
    final value = index == null ? null : series.samples[index].value;
    return MileafModuleCard.focused(
      hue: MileafDataDomain.energy.hue,
      padding: const EdgeInsets.all(MileafSpace.cardInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            copy.selectedReading,
            style: type.subheadline.copyWith(color: colors.heroMuted),
          ),
          const SizedBox(height: MileafSpace.s4),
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
        ],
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
    return MileafModuleCard(
      hue: MileafDataDomain.energy.hue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
              style: type.footnote.copyWith(color: colors.textFaint),
            ),
          ),
        ],
      ),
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
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => BatteryHistoryPage(
        workspace: workspace,
        initialWindow: window,
        initialMetric: metric,
        onViewChanged: onViewChanged,
        timelineSlot: timelineSlot,
      ),
    ),
  );
}
