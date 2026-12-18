import 'package:flutter/material.dart';

import 'copy/dates.dart' as dates;
import 'copy/messages.dart' as messages;
import 'copy/vehicle_detail.dart' as copy;
import 'design/components/components.dart';
import 'design/components/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'environment_history_chart.dart';
import 'firmware_history_page.dart';
import 'number_format.dart' show grouped;
import 'overview_contract.g.dart' as dto;
import 'owner_contract.g.dart' as owner;
import 'owner_reads.dart';
import 'vehicle_detail.dart';
import 'workspace.dart';

/// OX-A08 车况详情：车辆概览（复用概览摘要）、最近观测、温度变化与四轮胎压。
/// 固件卡只读摘要版本并给出 OX-A09 更新履历入口；各模块独立加载与重试。
class VehicleDetailPage extends StatefulWidget {
  const VehicleDetailPage({
    super.key,
    required this.workspace,
    required this.summary,
  });

  final VehicleWorkspace workspace;
  final dto.Summary summary;

  @override
  State<VehicleDetailPage> createState() => _VehicleDetailPageState();
}

class _VehicleDetailPageState extends State<VehicleDetailPage>
    with WidgetsBindingObserver {
  EnvironmentWindow _window = EnvironmentWindow.recentDay;

  // 最近观测
  owner.LatestObservation? _latest;
  DateTime? _latestChecked;
  bool _latestLoading = false;
  bool _latestLoaded = false;
  bool _latestUnsupported = false;
  String? _latestError;
  int _latestToken = 0;

  // 温度历史
  EnvironmentSeries? _series;
  DateTime? _historyChecked;
  bool _historyLoading = false;
  bool _historyLoaded = false;
  bool _historyUnsupported = false;
  String? _historyError;
  int _historyToken = 0;
  DateTime? _selectedAt;
  int? _selectedIndex;

  // 固件入口能力
  bool _firmwareSupported = false;
  bool _firmwareLoaded = false;
  String? _firmwareError;
  int _firmwareToken = 0;

  int? _selectedId;
  int _revision = 0;
  bool _latestInsufficient = false;
  dto.Summary? _summary;
  bool _summaryFailed = false;
  int _summaryToken = 0;

  Future<void> _readSummary() async {
    final workspace = widget.workspace;
    final session = workspace.session.current;
    final id = _selectedId;
    if (session == null || id == null) return;
    final token = ++_summaryToken;
    try {
      final result = await workspace.cache.get(
        session,
        'vehicles/$id/summary',
        query: {'tz': workspace.calendar?.identifier ?? 'UTC'},
      );
      if (!mounted || token != _summaryToken) return;
      final summary = dto.Summary.fromJson(result.body);
      if (summary.vehicle.id != id) throw const FormatException();
      setState(() {
        _summary = summary;
        _summaryFailed = false;
      });
    } catch (_) {
      if (mounted && token == _summaryToken) {
        setState(() => _summaryFailed = true);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedId = widget.workspace.selectedId;
    _revision = widget.workspace.revision;
    widget.workspace.addListener(_onWorkspaceChanged);
    if (widget.summary.vehicle.id == _selectedId) _summary = widget.summary;
    _loadAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.workspace.removeListener(_onWorkspaceChanged);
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
    if (_selectedId != workspace.selectedId) {
      _summary = null;
      _summaryFailed = false;
    }
    _summaryToken++;
    _selectedId = workspace.selectedId;
    _revision = workspace.revision;
    _latestToken++;
    _historyToken++;
    _firmwareToken++;
    if (!mounted) return;
    setState(() {
      _latest = null;
      _latestChecked = null;
      _latestLoaded = false;
      _latestUnsupported = false;
      _latestError = null;
      _series = null;
      _historyChecked = null;
      _historyLoaded = false;
      _historyUnsupported = false;
      _historyError = null;
      _selectedAt = null;
      _selectedIndex = null;
      _firmwareSupported = false;
      _firmwareLoaded = false;
      _firmwareError = null;
    });
    if (_selectedId == null || workspace.session.current == null) return;
    _loadAll();
  }

  DateTime _now() => widget.workspace.session.now();
  DateTime _wall(DateTime instant) =>
      widget.workspace.calendar?.local(instant) ?? instant.toUtc();
  DateTime _todayWall() => _wall(_now());
  String _dateText(DateTime at) => dates.formatDayTime(_wall(at), _todayWall());
  String _preciseText(DateTime at) => dates.formatPrecise(_wall(at));
  List<String> _tickLabels(List<DateTime> ticks) {
    final walls = [for (final at in ticks) _wall(at)];
    if (_window == EnvironmentWindow.recentDay) {
      return [for (final wall in walls) dates.formatTime(wall)];
    }
    return dates.formatAxisDayTicks(walls, _todayWall());
  }

  bool get _busy => _latestLoading || _historyLoading || !_firmwareLoaded;

  Future<void> _refreshAll() => _loadAll(force: true);

  Future<void> _loadAll({bool force = false}) async {
    final reads = OwnerReads.open(widget.workspace, force: force);
    await Future.wait([
      if (_summary == null) _readSummary(),
      _loadLatest(force: force, snapshot: reads),
      _loadHistory(force: force, snapshot: reads),
      _loadFirmwareEntry(force: force, snapshot: reads),
    ]);
  }

  Future<void> _loadLatest({
    bool force = false,
    Future<OwnerReads>? snapshot,
  }) async {
    final token = ++_latestToken;
    setState(() {
      _latestLoading = true;
      _latestError = null;
    });
    try {
      final reads =
          await (snapshot ?? OwnerReads.open(widget.workspace, force: force));
      if (!mounted || token != _latestToken) return;
      if (!reads.supports(OwnerFeature.vehicleObservations)) {
        setState(() {
          _latest = null;
          _latestLoaded = true;
          _latestUnsupported = true;
          _latestChecked = null;
        });
        return;
      }
      final result = await reads.latest(force: force);
      if (!mounted || token != _latestToken) return;
      final data = result.data;
      owner.LatestObservation? latest;
      if (data.status == 'available' && data.items.isNotEmpty) {
        latest = data.items.reduce(
          (a, b) => a.sampledAt.isAfter(b.sampledAt) ? a : b,
        );
      }
      setState(() {
        _latest = latest;
        _latestInsufficient = data.status == 'insufficient_data';
        _latestChecked = result.checkedAt;
        _latestLoaded = true;
        _latestUnsupported = data.status == 'unsupported';
      });
    } catch (_) {
      if (!mounted || token != _latestToken) return;
      setState(
        () => _latestError = messages.readFailedMessage(copy.latestTitle),
      );
    } finally {
      if (mounted && token == _latestToken) {
        setState(() => _latestLoading = false);
      }
    }
  }

  OwnerRange _range(EnvironmentWindow window) => environmentRange(
    now: _now().toUtc(),
    window: window,
    timeZone: widget.workspace.calendar?.identifier ?? 'UTC',
  );

  Future<void> _loadHistory({
    bool force = false,
    Future<OwnerReads>? snapshot,
  }) async {
    final token = ++_historyToken;
    final requested = _window;
    setState(() {
      _historyLoading = true;
      _historyError = null;
    });
    try {
      final reads =
          await (snapshot ?? OwnerReads.open(widget.workspace, force: force));
      if (!mounted || token != _historyToken) return;
      if (!reads.supports(OwnerFeature.environmentHistory)) {
        setState(() {
          _series = null;
          _historyLoaded = true;
          _historyUnsupported = true;
          _historyChecked = null;
          _selectedAt = null;
          _selectedIndex = null;
        });
        return;
      }
      final range = _range(requested);
      final result = await reads.environment(range, force: force);
      if (!mounted || token != _historyToken) return;
      final data = result.data;
      final end = dto.instant(data.query['to']);
      final readableStatus =
          data.status == 'available' || data.status == 'insufficient_data';
      final series = readableStatus
          ? environmentSeries(data, from: range.from, to: end)
          : null;
      setState(() {
        _historyLoaded = true;
        _historyUnsupported = data.status == 'unsupported';
        _historyChecked = result.checkedAt;
        _series = series;
        if (series == null || series.isEmpty) {
          _selectedAt = null;
          _selectedIndex = null;
        } else {
          final target = _selectedAt;
          final index = target == null
              ? series.samples.lastIndexWhere((sample) => sample.hasAny)
              : nearestEnvironmentIndex(series.samples, target);
          _selectedIndex = index;
          _selectedAt = index == null ? null : series.samples[index].at;
        }
      });
    } catch (_) {
      if (!mounted || token != _historyToken) return;
      setState(
        () => _historyError = messages.readFailedMessage(copy.temperatureTitle),
      );
    } finally {
      if (mounted && token == _historyToken) {
        setState(() => _historyLoading = false);
      }
    }
  }

  Future<void> _loadFirmwareEntry({
    bool force = false,
    Future<OwnerReads>? snapshot,
  }) async {
    final token = ++_firmwareToken;
    setState(() => _firmwareError = null);
    try {
      final reads =
          await (snapshot ?? OwnerReads.open(widget.workspace, force: force));
      if (!mounted || token != _firmwareToken) return;
      setState(() {
        _firmwareSupported = reads.supports(OwnerFeature.softwareUpdates);
        _firmwareLoaded = true;
      });
    } catch (_) {
      if (!mounted || token != _firmwareToken) return;
      setState(() {
        _firmwareLoaded = true;
        _firmwareError = copy.firmwareReadFailed;
      });
    }
  }

  void _changeWindow(EnvironmentWindow window) {
    if (window == _window || _historyLoading) return;
    setState(() {
      _window = window;
      _series = null;
      _historyLoaded = false;
      _historyUnsupported = false;
      _historyError = null;
      _selectedAt = null;
      _selectedIndex = null;
    });
    _loadHistory();
  }

  void _selectEnvironment(DateTime at) {
    final series = _series;
    if (series == null) return;
    final index = nearestEnvironmentIndex(series.samples, at);
    setState(() {
      _selectedIndex = index;
      _selectedAt = index == null ? null : series.samples[index].at;
    });
  }

  void _selectIndex(int? index) {
    final series = _series;
    if (series == null || index == null) return;
    setState(() {
      _selectedIndex = index;
      _selectedAt = series.samples[index].at;
    });
  }

  void _openFirmware() => openFirmwareHistory(context, widget.workspace);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final content = <Widget>[
      Padding(
        padding: const EdgeInsets.only(top: MileafSpace.s4),
        child: Text(
          copy.pageSubtitle,
          style: type.footnote.copyWith(color: colors.textSecondary),
        ),
      ),
      if (widget.workspace.calendar?.fallback ?? true)
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s8),
          child: InlineBanner(
            message: messages.timezoneUnreadableMessage(),
            tone: BannerTone.neutral,
          ),
        ),
      const SizedBox(height: MileafSpace.s16),
      if (_summary case final summary?)
        _summaryCard(context, summary)
      else if (_summaryFailed)
        _moduleBanner(
          messages.readFailedMessage(copy.summaryTitle),
          _readSummary,
        )
      else
        const MileafProgressLine(),
      if (_capabilityError() != null) ...[
        const SizedBox(height: MileafSpace.s12),
        _capabilityBanner(),
      ],
      const SizedBox(height: MileafSpace.section),
      _latestSection(context),
      const SizedBox(height: MileafSpace.s16),
      _temperatureSection(context),
      const SizedBox(height: MileafSpace.s16),
      _tiresSection(context),
      const SizedBox(height: MileafSpace.s16),
      _firmwareSection(context),
      const SizedBox(height: MileafSpace.section),
      MileafDataNotes(
        groups: [
          const MileafDataNoteGroup(
            category: DataNoteCategory.source,
            note: copy.noteLatestSource,
          ),
          const MileafDataNoteGroup(
            category: DataNoteCategory.records,
            note: copy.noteNoBackfill,
          ),
          const MileafDataNoteGroup(
            category: DataNoteCategory.caliber,
            note: copy.noteSharedScale,
          ),
          const MileafDataNoteGroup(
            category: DataNoteCategory.time,
            note: copy.noteGap,
          ),
          const MileafDataNoteGroup(
            category: DataNoteCategory.technical,
            note: '${copy.noteTemperatureSource}${copy.noteTireSource}',
          ),
        ],
      ),
      const SizedBox(height: MileafSpace.section),
    ];
    return Scaffold(
      key: const ValueKey('vehicle-detail-page'),
      appBar: mileafPageBar(
        context,
        title: const Text(copy.pageTitle),
        actions: [
          MileafIconButton(
            icon: MileafIconName.refresh,
            tooltip: copy.refreshTooltip,
            fill: MileafIconButtonFill.surface,
            onPressed: _busy ? null : _refreshAll,
          ),
        ],
      ),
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

  /// 三项能力都从同一个读取会话打开；只有读取失败且尚无任何模块结果时
  /// 才在摘要下给出一条整体提示，模块本身仍各自显示错误与重试。
  String? _capabilityError() {
    if (_latestError != null &&
        _latest == null &&
        _historyError != null &&
        _series == null &&
        _firmwareError != null) {
      return copy.errorHint;
    }
    return null;
  }

  Widget _capabilityBanner() => InlineBanner(
    message: messages.readFailedMessage(copy.pageTitle),
    tone: BannerTone.error,
    actionLabel: copy.retryAction,
    actionSemanticLabel: copy.retryReading,
    onAction: _refreshAll,
  );

  Widget _summaryCard(BuildContext context, dto.Summary d) {
    final colors = context.colors;
    final type = context.type;
    final hue = MileafDataDomain.energy.hue;
    final vehicle = d.vehicle;
    final name = vehicle.name?.trim();
    final model = vehicle.model?.trim();
    final title = name == null || name.isEmpty
        ? (model == null || model.isEmpty ? copy.identityMissing : model)
        : name;
    final modelText = model == null || model.isEmpty
        ? copy.identityMissing
        : model;
    final vin = vehicle.vinSuffix.trim();
    final identity = vin.isEmpty ? copy.plateMissing : '${copy.vinPrefix} $vin';
    final energyHue = MileafDataDomain.energy.hue;
    final dwellHue = MileafDataDomain.dwell.hue;
    final sample = d.freshness.lastPositionAt;
    final recorded = sample == null
        ? copy.recordTimeUnknown
        : copy.recordTimeLine(_dateText(sample));
    return MileafModuleCard(
      key: const ValueKey('vehicle-detail-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Prism S15.2：车况页不加 hero，分类徽章承担身份色；读数在卡内按数据域染色。
          MileafPeriodHeader(
            label: copy.summaryTitle,
            leading: MileafIconBadge(MileafIconName.car, hue: hue),
          ),
          const SizedBox(height: MileafSpace.s12),
          Text(title, style: type.title2.copyWith(color: colors.text)),
          const SizedBox(height: MileafSpace.s4),
          Wrap(
            spacing: MileafSpace.s12,
            runSpacing: MileafSpace.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                modelText,
                style: type.footnote.copyWith(color: colors.textSecondary),
              ),
              Text(
                identity,
                style: type.footnote.copyWith(color: colors.textSecondary),
              ),
              StatusChip(
                label: copy.stateLabel(d.state?.value),
                selected: d.state?.value == 'charging',
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: MileafSpace.s16),
          // Prism S09：三列指标走 MetricStrip（标签 13、值 19、列间发丝线），
          // 数值与单位不拆行，大字时自动纵向堆叠。
          MetricStrip(
            children: [
              MetricColumn(
                label: copy.batteryLabel,
                value: d.battery?.level == null
                    ? null
                    : grouped(d.battery!.level!, decimals: 0),
                unit: d.battery?.level == null ? null : '%',
                hue: energyHue,
              ),
              MetricColumn(
                label: copy.rangeLabel,
                value: d.battery?.rangeKm == null
                    ? null
                    : grouped(d.battery!.rangeKm!, decimals: 0),
                unit: d.battery?.rangeKm == null ? null : 'km',
                note: copy.rangeKindLabel(d.battery?.rangeKind),
                hue: energyHue,
              ),
              MetricColumn(
                label: copy.odometerLabel,
                value: d.odometerKm == null
                    ? null
                    : grouped(d.odometerKm!, decimals: 0),
                unit: d.odometerKm == null ? null : 'km',
                hue: dwellHue,
              ),
            ],
          ),
          const SizedBox(height: MileafSpace.s12),
          Text(
            recorded,
            style: type.footnote.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _moduleBanner(String message, VoidCallback onRetry) => InlineBanner(
    message: message,
    tone: BannerTone.error,
    actionLabel: copy.retryAction,
    onAction: onRetry,
  );

  Widget _retainedBanner(DateTime? checkedAt) => InlineBanner(
    message: checkedAt == null
        ? copy.retainedNote
        : messages.staleMessage(checkedAt, _now()),
    tone: BannerTone.warning,
  );

  /// 温度读数带度数符号，按中文排版紧贴数值（不插空格），整串放进 value；
  /// unit 槽留空，避免渲染成 "21.5 °C"。
  String? _metricReadout(owner.MetricObservation? metric) =>
      metric != null &&
          metric.status == 'available' &&
          metric.value != null &&
          metric.value!.isFinite
      ? copy.temperatureValue(metric.value!)
      : null;

  String _metricNote(owner.MetricObservation? metric) {
    if (metric == null) return copy.temperatureNoValue;
    if (metric.status == 'unsupported') return copy.temperatureUnsupported;
    if (metric.status == 'available' && metric.value != null) return '';
    return copy.temperatureMissing;
  }

  bool _insufficientTemperature(EnvironmentSeries series) =>
      series.status == 'insufficient_data' ||
      series.insideCoverage == EnvironmentMetricCoverage.insufficientData ||
      series.outsideCoverage == EnvironmentMetricCoverage.insufficientData;

  String? _coverageNote(
    EnvironmentMetricCoverage coverage, {
    required bool inside,
  }) => switch (coverage) {
    EnvironmentMetricCoverage.insufficientData =>
      inside
          ? copy.temperatureInsideInsufficientNote
          : copy.temperatureOutsideInsufficientNote,
    EnvironmentMetricCoverage.noRecords =>
      inside
          ? copy.temperatureInsideNoRecordsNote
          : copy.temperatureOutsideNoRecordsNote,
    _ => null,
  };

  Widget _latestSection(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final hue = MileafDataDomain.climate.hue;
    final latest = _latest;
    // Prism S09：标题与区间并进卡头；模块自己的刷新圆钮留在卡头行尾。
    final head = Row(
      children: [
        MileafIconBadge(MileafIconName.thermometer, hue: hue),
        const SizedBox(width: MileafSpace.s12),
        Expanded(
          child: Text(
            copy.latestTitle,
            style: type.headline.copyWith(color: colors.text),
          ),
        ),
        const SizedBox(width: MileafSpace.s8),
        MileafIconButton(
          icon: MileafIconName.refresh,
          tooltip: copy.retryLatest,
          fill: MileafIconButtonFill.surface,
          onPressed: _latestLoading ? null : () => _loadLatest(force: true),
        ),
      ],
    );
    final children = <Widget>[
      if (_latestLoading)
        const Padding(
          padding: EdgeInsets.only(top: MileafSpace.s8),
          child: MileafProgressLine(),
        ),
      if (_latestError != null && latest != null) ...[
        const SizedBox(height: MileafSpace.s8),
        _retainedBanner(_latestChecked),
        const SizedBox(height: MileafSpace.s8),
        _moduleBanner(_latestError!, () => _loadLatest(force: true)),
      ],
      if (latest == null && _latestError != null && !_latestLoading)
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: StateView(
            kind: StateViewKind.error,
            title: _latestError!,
            message: copy.errorHint,
            actionLabel: copy.retryAction,
            onAction: () => _loadLatest(force: true),
          ),
        )
      else if (latest == null && _latestUnsupported && !_latestLoading)
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: StateView(
            kind: StateViewKind.empty,
            title: copy.latestUnsupported,
          ),
        )
      else if (latest == null && _latestLoaded && !_latestLoading)
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: StateView(
            kind: StateViewKind.empty,
            title: _latestInsufficient
                ? copy.temperatureMissing
                : copy.latestEmpty,
            message: _latestInsufficient ? null : copy.latestEmptyHint,
          ),
        ),
      if (latest != null) ...[
        const SizedBox(height: MileafSpace.s12),
        MileafModuleCard(
          key: const ValueKey('vehicle-detail-latest'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              head,
              const SizedBox(height: MileafSpace.s12),
              Text(
                copy.latestDocumented,
                style: type.footnote.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: MileafSpace.s4),
              Text(
                copy.latestSampled(_dateText(latest.sampledAt)),
                style: type.footnote.copyWith(color: colors.text),
              ),
              if (_latestChecked != null)
                Padding(
                  padding: const EdgeInsets.only(top: MileafSpace.s4),
                  child: Text(
                    copy.latestChecked(_preciseText(_latestChecked!)),
                    style: type.footnote.copyWith(color: colors.textSecondary),
                  ),
                ),
              const SizedBox(height: MileafSpace.s16),
              _temperatureMetrics(context, latest),
            ],
          ),
        ),
      ],
    ];
    return Column(
      key: const ValueKey('vehicle-detail-latest-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _temperatureMetrics(
    BuildContext context,
    owner.LatestObservation latest,
  ) {
    final inside = latest.metrics['inside_temp_c'];
    final outside = latest.metrics['outside_temp_c'];
    final driver = latest.metrics['driver_temp_setting_c'];
    return MetricStrip(
      children: [
        for (final entry in [
          (copy.temperatureInside, inside),
          (copy.temperatureOutside, outside),
          (copy.temperatureDriver, driver),
        ])
          MetricColumn(
            label: entry.$1,
            value: _metricReadout(entry.$2),
            note: _metricNote(entry.$2).isEmpty ? null : _metricNote(entry.$2),
            hue: MileafDataDomain.climate.hue,
          ),
      ],
    );
  }

  Widget _temperatureSection(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final series = _series;
    return Column(
      key: const ValueKey('vehicle-detail-environment'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Prism S09：窗口选择是控制面，贴着它控制的曲线卡；标题进卡头。
        ChipRow(
          children: [
            for (final window in EnvironmentWindow.values)
              StatusChip(
                label: window == EnvironmentWindow.recentDay
                    ? copy.windowDay
                    : copy.windowWeek,
                selected: window == _window,
                onTap: _historyLoading ? null : () => _changeWindow(window),
              ),
          ],
        ),
        if (_historyLoading)
          const Padding(
            padding: EdgeInsets.only(top: MileafSpace.s8),
            child: MileafProgressLine(),
          ),
        if (_historyError != null && series != null) ...[
          const SizedBox(height: MileafSpace.s8),
          _retainedBanner(_historyChecked),
          const SizedBox(height: MileafSpace.s8),
          _moduleBanner(_historyError!, () => _loadHistory(force: true)),
        ],
        if (series == null && _historyError != null && !_historyLoading)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: StateView(
              kind: StateViewKind.error,
              title: _historyError!,
              message: copy.errorHint,
              actionLabel: copy.retryAction,
              onAction: () => _loadHistory(force: true),
            ),
          )
        else if (series == null && _historyUnsupported && !_historyLoading)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: StateView(
              kind: StateViewKind.empty,
              title: copy.temperatureUnsupportedSection,
            ),
          )
        else if (series == null && _historyLoaded && !_historyLoading)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: StateView(
              kind: StateViewKind.empty,
              title: copy.temperatureEmpty,
              message: copy.temperatureEmptyHint,
            ),
          )
        else if (series != null && series.isEmpty && !_historyLoading)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: StateView(
              kind: StateViewKind.empty,
              title: _insufficientTemperature(series)
                  ? copy.temperatureInsufficient
                  : copy.temperatureEmpty,
              message: _insufficientTemperature(series)
                  ? copy.temperatureInsufficientHint
                  : copy.temperatureEmptyHint,
            ),
          ),
        if (series != null && !series.isEmpty) ...[
          const SizedBox(height: MileafSpace.s12),
          _temperatureCard(context, series),
          if (_historyChecked != null)
            Padding(
              padding: const EdgeInsets.only(top: MileafSpace.s8),
              child: Text(
                copy.checkedNote(_preciseText(_historyChecked!)),
                style: type.footnote.copyWith(color: colors.textSecondary),
              ),
            ),
        ],
      ],
    );
  }

  Widget _temperatureCard(BuildContext context, EnvironmentSeries series) {
    final colors = context.colors;
    final type = context.type;
    final hue = MileafDataDomain.climate.hue;
    final selectedAt = _selectedAt;
    final index = _selectedIndex;
    final sample = selectedAt == null
        ? null
        : (index == null ? null : series.samples[index]);
    final inside = sample?.insideTempC;
    final outside = sample?.outsideTempC;
    final previous = previousEnvironmentIndex(series.samples, index);
    final next = nextEnvironmentIndex(series.samples, index);
    final selectedLabel = selectedAt == null ? '' : _dateText(selectedAt);
    final singlePoint =
        series.insideRuns.every((run) => run.length < 2) &&
        series.outsideRuns.every((run) => run.length < 2);
    final coverageNotes = [
      _coverageNote(series.insideCoverage, inside: true),
      _coverageNote(series.outsideCoverage, inside: false),
    ].whereType<String>().toList();
    return MileafModuleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              MileafIconBadge(MileafIconName.thermometer, hue: hue),
              const SizedBox(width: MileafSpace.s12),
              Expanded(
                child: Text(
                  copy.temperatureTitle,
                  style: type.headline.copyWith(color: colors.text),
                ),
              ),
              const SizedBox(width: MileafSpace.s8),
              MileafIconButton(
                icon: MileafIconName.refresh,
                tooltip: copy.retryHistory,
                fill: MileafIconButtonFill.surface,
                onPressed: _historyLoading
                    ? null
                    : () => _loadHistory(force: true),
              ),
            ],
          ),
          const SizedBox(height: MileafSpace.s12),
          if (!series.gapsKnown)
            Padding(
              padding: const EdgeInsets.only(bottom: MileafSpace.s8),
              child: InlineBanner(
                message: copy.gapsUnknownMessage,
                tone: BannerTone.neutral,
              ),
            ),
          if (series.truncated)
            Padding(
              padding: const EdgeInsets.only(bottom: MileafSpace.s8),
              child: InlineBanner(
                message: copy.gapsTruncatedMessage,
                tone: BannerTone.warning,
              ),
            ),
          MileafChartReadout(
            sentence: copy.temperatureReadout(
              time: selectedLabel,
              inside: inside == null ? null : copy.temperatureSemantic(inside),
              outside: outside == null
                  ? null
                  : copy.temperatureSemantic(outside),
            ),
            date: selectedLabel,
            value: copy.temperatureLine(
              inside: inside == null ? null : copy.temperatureValue(inside),
              outside: outside == null ? null : copy.temperatureValue(outside),
            ),
            contextLine: copy.samplesLine(
              series.insideReadablePoints,
              series.outsideReadablePoints,
            ),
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
            EnvironmentHistoryChart(
              key: const ValueKey('environment-history-chart'),
              series: series,
              selectedAt: selectedAt,
              onSelect: _selectEnvironment,
              tickLabels: _tickLabels,
              semanticsLabel: copy.chartLabel,
            ),
          const SizedBox(height: MileafSpace.s12),
          Wrap(
            spacing: MileafSpace.s12,
            runSpacing: MileafSpace.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                label: copy.legendInside,
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const EnvironmentLineSwatch(dashed: false),
                      const SizedBox(width: MileafSpace.s4),
                      Text(
                        copy.legendInside,
                        style: type.footnote.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Semantics(
                label: copy.legendOutside,
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const EnvironmentLineSwatch(dashed: true),
                      const SizedBox(width: MileafSpace.s4),
                      Text(
                        copy.legendOutside,
                        style: type.footnote.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (series.gaps.isNotEmpty)
                Text(
                  copy.legendGap,
                  style: type.footnote.copyWith(color: colors.textSecondary),
                ),
            ],
          ),
          if (singlePoint)
            Padding(
              padding: const EdgeInsets.only(top: MileafSpace.s8),
              child: Text(
                copy.singlePointMessage,
                style: type.footnote.copyWith(color: colors.textSecondary),
              ),
            ),
          if (coverageNotes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: MileafSpace.s8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final note in coverageNotes)
                    Text(
                      note,
                      style: type.footnote.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  copy.axisUnitNote,
                  style: type.footnote.copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: MileafSpace.s4),
                Text(
                  copy.chartHint,
                  style: type.footnote.copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tiresSection(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final hue = MileafDataDomain.climate.hue;
    final latest = _latest;
    return Column(
      key: const ValueKey('vehicle-detail-tires'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (latest == null && _latestError != null && !_latestLoading)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: StateView(
              kind: StateViewKind.error,
              title: messages.readFailedMessage(copy.tireTitle),
              message: copy.errorHint,
              actionLabel: copy.retryAction,
              onAction: () => _loadLatest(force: true),
            ),
          )
        else if (latest == null && _latestUnsupported && !_latestLoading)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: StateView(
              kind: StateViewKind.empty,
              title: copy.tireUnsupported,
            ),
          )
        else if (latest == null && _latestLoaded && !_latestLoading)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: StateView(
              kind: StateViewKind.empty,
              title: _latestInsufficient
                  ? copy.tireInsufficient
                  : copy.tireEmpty,
              message: _latestInsufficient ? null : copy.tireEmptyHint,
            ),
          ),
        if (latest != null) ...[
          const SizedBox(height: MileafSpace.s12),
          MileafModuleCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MileafPeriodHeader(
                  label: copy.tireTitle,
                  leading: MileafIconBadge(MileafIconName.speed, hue: hue),
                ),
                const SizedBox(height: MileafSpace.s4),
                Text(
                  copy.tireSubtitle,
                  style: type.footnote.copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: MileafSpace.s16),
                _tireDiagram(context, latest),
                const SizedBox(height: MileafSpace.s12),
                Text(
                  copy.tireUnitNote,
                  style: type.footnote.copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: MileafSpace.s4),
                Text(
                  copy.tireNoDiagnosisNote,
                  style: type.footnote.copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _tireDiagram(BuildContext context, owner.LatestObservation latest) {
    final colors = context.colors;
    final type = context.type;
    final large = MileafLayout.largeText(context);
    final readings = [
      _TireReading(
        position: copy.tireFrontLeft,
        metric: latest.metrics['tpms_fl_bar'],
      ),
      _TireReading(
        position: copy.tireFrontRight,
        metric: latest.metrics['tpms_fr_bar'],
      ),
      _TireReading(
        position: copy.tireRearLeft,
        metric: latest.metrics['tpms_rl_bar'],
      ),
      _TireReading(
        position: copy.tireRearRight,
        metric: latest.metrics['tpms_rr_bar'],
      ),
    ];
    Widget cell(_TireReading reading) {
      final at = reading.metric?.sampledAt ?? latest.sampledAt;
      final time = _dateText(at);
      return _TireCell(
        reading: reading,
        timeText: '${copy.tireRecorded} $time',
        semanticTime: time,
      );
    }

    Widget axis(String label) => Row(
      children: [
        Text(label, style: type.footnote.copyWith(color: colors.textSecondary)),
        const SizedBox(width: MileafSpace.s8),
        Expanded(child: Divider(height: 1, thickness: 1, color: colors.line)),
      ],
    );
    if (large) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          axis(copy.tireFront),
          const SizedBox(height: MileafSpace.s8),
          cell(readings[0]),
          const SizedBox(height: MileafSpace.s8),
          cell(readings[1]),
          const SizedBox(height: MileafSpace.s12),
          axis(copy.tireRear),
          const SizedBox(height: MileafSpace.s8),
          cell(readings[2]),
          const SizedBox(height: MileafSpace.s8),
          cell(readings[3]),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        axis(copy.tireFront),
        const SizedBox(height: MileafSpace.s8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: cell(readings[0])),
              const SizedBox(width: MileafSpace.s8),
              Expanded(child: cell(readings[1])),
            ],
          ),
        ),
        const SizedBox(height: MileafSpace.s12),
        Divider(height: 1, thickness: 1, color: colors.line),
        const SizedBox(height: MileafSpace.s12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: cell(readings[2])),
              const SizedBox(width: MileafSpace.s8),
              Expanded(child: cell(readings[3])),
            ],
          ),
        ),
        const SizedBox(height: MileafSpace.s8),
        axis(copy.tireRear),
      ],
    );
  }

  Widget _firmwareSection(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final hue = MileafHue.mutedPlum;
    final firmware = _summary?.firmware;
    final version = firmware?.version?.trim();
    final versionText = version == null || version.isEmpty
        ? copy.firmwareVersionMissing
        : version;
    return Column(
      key: const ValueKey('vehicle-detail-firmware'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MileafModuleCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(MileafSpace.cardPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MileafPeriodHeader(
                      label: copy.firmwareTitle,
                      leading: MileafIconBadge(
                        MileafIconName.settings,
                        hue: hue,
                      ),
                    ),
                    const SizedBox(height: MileafSpace.s12),
                    Text(
                      copy.firmwareVersionLabel,
                      style: type.footnote.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: MileafSpace.s4),
                    Text(
                      versionText,
                      style: type.title2.copyWith(color: colors.text),
                    ),
                    if (firmware != null)
                      Padding(
                        padding: const EdgeInsets.only(top: MileafSpace.s4),
                        child: Text(
                          copy.firmwareInstalled(
                            _dateText(firmware.installedAt),
                          ),
                          style: type.footnote.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (_firmwareError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    MileafSpace.cardPad,
                    0,
                    MileafSpace.cardPad,
                    MileafSpace.s8,
                  ),
                  child: _moduleBanner(
                    _firmwareError!,
                    () => _loadFirmwareEntry(force: true),
                  ),
                ),
              if (!_firmwareSupported &&
                  _firmwareLoaded &&
                  _firmwareError == null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    MileafSpace.cardPad,
                    0,
                    MileafSpace.cardPad,
                    MileafSpace.s16,
                  ),
                  child: Text(
                    copy.firmwareUnsupported,
                    style: type.footnote.copyWith(color: colors.textSecondary),
                  ),
                ),
              if (_firmwareSupported) ...[
                Divider(height: 1, thickness: 1, color: colors.line),
                Semantics(
                  container: true,
                  button: true,
                  label: copy.firmwareHistorySemantic(versionText),
                  onTap: _openFirmware,
                  excludeSemantics: true,
                  child: InkWell(
                    key: const ValueKey('firmware-history-entry'),
                    onTap: _openFirmware,
                    child: MileafFocusRing(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: MileafSpace.cardPad,
                          vertical: MileafSpace.s12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    copy.firmwareHistoryEntry,
                                    style: type.control.copyWith(
                                      color: colors.text,
                                    ),
                                  ),
                                  const SizedBox(height: MileafSpace.inline2),
                                  Text(
                                    copy.firmwareHistoryHint,
                                    style: type.footnote.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: MileafSpace.s8),
                            MileafIcon(
                              MileafIconName.chevron,
                              size: MileafIconMetrics.inline,
                              color: colors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TireReading {
  const _TireReading({required this.position, required this.metric});
  final String position;
  final owner.MetricObservation? metric;
}

class _TireCell extends StatelessWidget {
  const _TireCell({
    required this.reading,
    required this.timeText,
    required this.semanticTime,
  });
  final _TireReading reading;
  final String timeText;
  final String semanticTime;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final metric = reading.metric;
    final hasValue =
        metric != null &&
        metric.status == 'available' &&
        metric.value != null &&
        metric.value!.isFinite;
    final valueText = hasValue ? grouped(metric.value!, decimals: 2) : null;
    final readingState = hasValue
        ? null
        : metric == null
        ? copy.tireNoValue
        : metric.status == 'unsupported'
        ? copy.tireNotProvided
        : copy.tireInsufficient;
    final accessibleReading = hasValue
        ? '$valueText ${copy.tireUnit}'
        : readingState!;
    return Semantics(
      container: true,
      label: copy.tireSemantic(
        position: reading.position,
        reading: accessibleReading,
        time: semanticTime,
      ),
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(MileafSpace.s12),
          decoration: BoxDecoration(
            borderRadius: MileafRadius.smAll,
            border: Border.all(color: colors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                reading.position,
                style: type.subheadline.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: MileafSpace.s4),
              if (hasValue)
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: MileafSpace.s4,
                  children: [
                    Text(
                      valueText!,
                      style: type.metricMd.copyWith(color: colors.text),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: MileafSpace.inline2,
                      ),
                      child: Text(
                        copy.tireUnit,
                        style: type.footnote.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                )
              else
                Text(
                  '—',
                  style: type.metricMd.copyWith(color: colors.textSecondary),
                ),
              if (readingState != null)
                Padding(
                  padding: const EdgeInsets.only(top: MileafSpace.s4),
                  child: Text(
                    readingState,
                    style: type.footnote.copyWith(color: colors.textSecondary),
                  ),
                ),
              const SizedBox(height: MileafSpace.s4),
              Text(
                timeText,
                style: type.footnote.copyWith(color: colors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> openVehicleDetail(
  BuildContext context,
  VehicleWorkspace workspace, {
  required dto.Summary summary,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) =>
          VehicleDetailPage(workspace: workspace, summary: summary),
    ),
  );
}
