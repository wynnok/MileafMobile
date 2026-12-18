import 'package:flutter/material.dart';

import 'api.dart';
import 'charging_cost.dart';
import 'copy/dates.dart' as copy;
import 'copy/durations.dart' as copy;
import 'copy/messages.dart' as messages;
import 'copy/terms.dart' as terms;
import 'copy/vehicle_detail.dart' as vehicle_copy;
import 'copy/state_feedback.dart' as state_feedback;

import 'design/components/components.dart';
import 'design/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'charging_detail_contract.g.dart' as dto;
import 'charging_experience_contract.g.dart' as expanded;
import 'currency.dart';
import 'workspace.dart';
import 'map/map_consent.dart';
import 'map/map_panel.dart';
import 'map/map_platform.dart';
import 'map/map_scene.dart';

/// Prism 文案复用：同一句在页内多处出现时收敛为一个常量（文案守卫按行计数）。
const _lPower = '功率', _lUnknown = '未知', _lEnergy = '电量', _lDuration = '时长';
const _lStart = '开始', _lEnd = '结束', _lRetry = '重试', _lCost = '补录费用';
const _lDetail = '充电明细', _lRated = '额定续航', _lIdeal = '理想续航', _lOn = '开启';
const _lOff = '关闭', _curve = '充电曲线';

Future<void> openChargingDetail(
  BuildContext context,
  VehicleWorkspace workspace,
  CurrencySettings currency,
  int id, {
  MapConsentController? mapConsent,
  MapPlatform? mapPlatform,
}) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (_) => ChargingDetailPage(
      workspace: workspace,
      currency: currency,
      id: id,
      mapConsent: mapConsent,
      mapPlatform: mapPlatform,
    ),
  ),
);

class ChargingDetailPage extends StatefulWidget {
  const ChargingDetailPage({
    super.key,
    required this.workspace,
    required this.currency,
    required this.id,
    this.mapConsent,
    this.mapPlatform,
  });
  final VehicleWorkspace workspace;
  final CurrencySettings currency;
  final int id;
  final MapConsentController? mapConsent;
  final MapPlatform? mapPlatform;
  @override
  State<ChargingDetailPage> createState() => _ChargingDetailPageState();
}

class _ChargingDetailPageState extends State<ChargingDetailPage>
    with WidgetsBindingObserver {
  VehicleWorkspace get workspace => widget.workspace;
  late final owner = workspace.session.current!;
  late final vehicle = workspace.selectedId!;
  late final _mapConsent = widget.mapConsent ?? MapConsentController();
  late final _mapPlatform = widget.mapPlatform ?? defaultMapPlatform();
  dto.ChargingSessionDetail? detail;
  dto.ChargingSessionSeries? series;
  expanded.ChargingSessionDetail? expandedDetail;
  expanded.ChargingSessionSeries? expandedSeries;
  String? detailError, seriesError;
  DateTime? detailCheckedAt, seriesCheckedAt;
  bool detailLoading = false,
      seriesLoading = false,
      unavailable = false,
      leaving = false,
      ownershipMismatch = false;
  int detailSequence = 0, seriesSequence = 0;
  String processMetric = 'power';
  bool costSupported = false;
  bool costSheetOpen = false;
  bool get current =>
      mounted &&
      workspace.session.isCurrent(owner) &&
      workspace.selectedId == vehicle;
  @override
  void initState() {
    super.initState();
    workspace.addListener(changed);
    workspace.addCostReader(refreshCost);
    WidgetsBinding.instance.addObserver(this);
    loadDetail();
    loadSeries();
    loadCostCapability();
  }

  Future<void> loadCostCapability() async {
    try {
      final meta = await workspace.cache.get(owner, 'meta');
      if (current) {
        setState(
          () => costSupported = supportsChargingCost(meta.body['version']),
        );
      }
    } catch (_) {
      // Older or unreachable sites remain fully readable.
    }
  }

  Future<void> fillCost() async {
    if (costSheetOpen || !current) return;
    costSheetOpen = true;
    await showChargingCostSheet(context, workspace, widget.currency, widget.id);
    costSheetOpen = false;
  }

  Future<bool> refreshCost() async {
    if (!current) return true;
    await loadDetail(force: true, refreshSeries: false);
    return detailError == null;
  }

  @override
  void dispose() {
    detailSequence++;
    seriesSequence++;
    workspace.removeListener(changed);
    workspace.removeCostReader(refreshCost);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void changed() {
    if (current || leaving) return;
    leaving = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route != null && route.isActive) {
        Navigator.of(context).removeRoute(route);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      foreground();
    }
  }

  Future<void> foreground() async {
    await workspace.foreground();
    if (current) {
      loadDetail();
      loadSeries();
    }
  }

  /// CP07：失败有旧数据用共享构造函数说明快照时间；技术原因进说明层。
  String failure(
    Object error, {
    required bool snapshot,
    required String object,
    DateTime? checkedAt,
  }) {
    if (snapshot && checkedAt != null) {
      return messages.staleMessage(
        workspace.calendar!.local(checkedAt),
        workspace.calendar!.local(workspace.session.now()),
      );
    }
    return error is FormatException
        ? messages.versionIncompatibleMessage()
        : error is ApiFailure
        ? error.message
        : messages.readFailedMessage(object);
  }

  Future<void> loadDetail({
    bool force = false,
    bool refreshSeries = true,
  }) async {
    if (!current) return;
    final attempt = ++detailSequence;
    setState(() {
      detailLoading = true;
      detailError = null;
    });
    try {
      final result = await workspace.cache.get(
        owner,
        'charging-sessions/${widget.id}',
        force: force,
      );
      final value = dto.ChargingSessionDetail.fromJson(result.body);
      if (!current || attempt != detailSequence) return;
      if (value.id != widget.id || value.vehicleId != vehicle) {
        ownershipMismatch = true;
        series = null;
        expandedSeries = null;
        expandedDetail = null;
        throw const FormatException();
      }
      expanded.ChargingSessionDetail? additional;
      if (result.body['capabilities'] is Map) {
        additional = expanded.ChargingSessionDetail.fromJson(result.body);
      }
      setState(() {
        detail = value;
        expandedDetail = additional;
        detailCheckedAt = result.checkedAt;
        unavailable = false;
        ownershipMismatch = false;
      });
      if (additional != null && refreshSeries) loadSeries(extended: true);
    } catch (error) {
      if (current && attempt == detailSequence) {
        setState(() {
          unavailable = error is BusinessFailure && error.status == 404;
          detailError = unavailable
              ? '该充电记录已不可用，可返回上一页'
              : failure(
                  error,
                  snapshot: detail != null,
                  object: _lDetail,
                  checkedAt: detailCheckedAt,
                );
        });
      }
    } finally {
      if (current && attempt == detailSequence) {
        setState(() => detailLoading = false);
      }
    }
  }

  Future<void> loadSeries({bool force = false, bool? extended}) async {
    if (!current) return;
    final useExpanded = extended ?? expandedDetail != null;
    final capabilities = expandedDetail?.capabilities?.fields ?? {};
    final fields = [
      'power',
      'soc',
      if (useExpanded)
        for (final name in [
          'voltage_v',
          'actual_current_a',
          'pilot_current_a',
          'outside_temp_c',
          'rated_range_km',
          'ideal_range_km',
          'charge_energy_added_kwh',
          'battery_heater',
          'battery_heater_on',
          'battery_heater_no_power',
          'not_enough_power_to_heat',
        ])
          if (capabilities[name] == true) name,
    ];
    final attempt = ++seriesSequence;
    setState(() {
      seriesLoading = true;
      seriesError = null;
    });
    try {
      final result = await workspace.cache.get(
        owner,
        'charging-sessions/${widget.id}/series',
        query: {'fields': fields.join(','), 'points': '200'},
        force: force,
      );
      final value = dto.ChargingSessionSeries.fromJson(result.body);
      final additional = useExpanded
          ? expanded.ChargingSessionSeries.fromJson(result.body)
          : null;
      if (!current || attempt != seriesSequence) return;
      if (value.sessionId != widget.id) throw const FormatException();
      if (!ownershipMismatch) {
        setState(() {
          series = value;
          expandedSeries = additional;
          seriesCheckedAt = result.checkedAt;
        });
      }
    } catch (error) {
      if (current && attempt == seriesSequence) {
        setState(
          () => seriesError = failure(
            error,
            snapshot: series != null,
            object: _curve,
            checkedAt: seriesCheckedAt,
          ),
        );
      }
    } finally {
      if (current && attempt == seriesSequence) {
        setState(() => seriesLoading = false);
      }
    }
  }

  String number(num? value, String unit) =>
      value == null ? '—' : '${decimal(value)} $unit';
  String precise(DateTime? value) => value == null
      ? '—'
      : copy.formatPrecise(workspace.calendar!.local(value));
  String windowReason(String status) => switch (status) {
    'incomplete_session' => '充电进行中',
    'insufficient_samples' => '有效电量采样不足',
    'not_reached' => '未记录到所需电量区间',
    'gap_or_ambiguous' => '采样间隔或电量变化不足以确认',
    _ => '数据不足',
  };

  /// R24 模块卡：卡与卡之间 12 间距；P05 每张卡内边 16。
  Widget _card(Widget child, {MileafHue? hue}) => _inset(
    Padding(
      padding: const EdgeInsets.only(bottom: MileafSpace.s12),
      child: MileafModuleCard(hue: hue, child: child),
    ),
  );

  Widget _loadingCard(String object) => _card(
    Column(
      children: [
        Text(messages.loadingMessage(object), style: context.type.footnote),
        const ExcludeSemantics(
          child: StateView(kind: StateViewKind.loading, compact: true),
        ),
      ],
    ),
  );

  Widget _failureCard(
    String message, {
    required String retryLabel,
    required VoidCallback retry,
    required DateTime? snapshot,
    bool canReturn = false,
  }) {
    final label = canReturn ? '返回上一页' : _lRetry;
    final action = canReturn ? () => Navigator.pop(context) : retry;
    if (snapshot == null) {
      return _card(
        StateView(
          compact: true,
          kind: StateViewKind.error,
          title: message,
          actionLabel: label,
          actionSemanticLabel: canReturn ? null : retryLabel,
          onAction: action,
        ),
      );
    }
    return _inset(
      InlineBanner(
        message: message,
        tone: BannerTone.warning,
        statusLine: state_feedback.dataAsOfLine(
          workspace.calendar!.local(snapshot),
        ),
        actionLabel: label,
        actionSemanticLabel: canReturn ? null : retryLabel,
        onAction: action,
      ),
    );
  }

  Widget _inset(Widget child) =>
      Padding(padding: MileafLayout.pageHorizontal(context), child: child);

  DateTime get _today => workspace.calendar!.local(workspace.session.now());

  /// CP04 身份行：10月26日 周一 06:10–06:44。
  String _when(dto.ChargingSessionDetail d) {
    final start = workspace.calendar!.local(d.startedAt);
    final today = _today;
    final yesterday = DateTime.utc(today.year, today.month, today.day - 1);
    final day =
        DateUtils.isSameDay(start, today) ||
            DateUtils.isSameDay(start, yesterday)
        ? copy.formatDay(start, today)
        : copy.formatDayGroup(start, today);
    final end = d.endedAt == null
        ? null
        : workspace.calendar!.local(d.endedAt!);
    if (end == null) return '$day ${copy.formatTime(start)} 起';
    final range = copy.formatTimeRange(start, end, today: today);
    return DateUtils.isSameDay(start, end) ? '$day $range' : range;
  }

  String _recordDate(DateTime value) =>
      copy.formatDayTime(workspace.calendar!.local(value), _today);

  Widget _identity(dto.ChargingSessionDetail d) {
    final colors = context.colors;
    final type = context.type;
    final name = d.location.displayName?.trim() ?? '';
    final address = d.location.address?.trim() ?? '';
    return _inset(
      Padding(
        padding: const EdgeInsets.only(
          top: MileafSpace.s8,
          bottom: MileafSpace.s12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: MileafSpace.s8,
              runSpacing: MileafSpace.s4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(name.isEmpty ? '未知地点' : name, style: type.title2),
                switch (d.isDc) {
                  true => const StatusChip(
                    label: 'DC',
                    compact: true,
                    hue: MileafHue.mint,
                  ),
                  false => const StatusChip(
                    label: 'AC',
                    compact: true,
                    hue: MileafHue.teal,
                  ),
                  null => const StatusChip(label: '类型未知', compact: true),
                },
              ],
            ),
            if (address.isNotEmpty && address != name) ...[
              const SizedBox(height: MileafSpace.s8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MileafIcon(
                    MileafIconName.mapPin,
                    size: MileafSpace.s16,
                    color: colors.textMuted,
                  ),
                  const SizedBox(width: MileafSpace.s8),
                  Expanded(
                    child: Text(
                      address,
                      style: type.footnote.copyWith(color: colors.textMuted),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Prism S13.3：状态与时长同处一条伴随信息行——时长不进三列读数，
  /// 用单个 Text 呈现「34 分钟」（不拆数值与单位），窄屏/大字靠 Wrap 换行。
  Widget _metaLine(BuildContext context, dto.ChargingSessionDetail d) => Wrap(
    spacing: MileafSpace.s8,
    runSpacing: MileafSpace.s4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [_stateLine(context, d), _durationInline(context, d)],
  );

  Widget _durationInline(BuildContext context, dto.ChargingSessionDetail d) {
    final colors = context.colors;
    final type = context.type;
    final minutes = d.durationMin;
    final text = minutes == null
        ? '—'
        : copy.duration(Duration(minutes: minutes.round()));
    // 时长可能是「1 小时 37 分钟」这类长读数，用 Wrap 而不是 Row：
    // 放不下时整体换行，不把数值与单位裁掉。
    return Wrap(
      spacing: MileafSpace.s4,
      runSpacing: MileafSpace.s4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          _lDuration,
          style: type.footnote.copyWith(color: colors.textMuted),
        ),
        Semantics(
          label: '$_lDuration $text',
          excludeSemantics: true,
          child: Text(
            text,
            style: type.subheadline.copyWith(color: colors.text),
          ),
        ),
      ],
    );
  }

  Widget _stateLine(BuildContext context, dto.ChargingSessionDetail d) => Text(
    d.isActive ? '充电中，已充入 ${number(d.energyAddedKwh, 'kWh')}，结束后计入统计' : '已结束',
    style: context.type.footnote.copyWith(color: context.colors.textSecondary),
  );

  /// 缺费补录入口的可用性：缺费用、站点支持、记录归属本车、且未失效。
  bool _fillable(dto.ChargingSessionDetail d) =>
      d.cost == null &&
      costSupported &&
      !ownershipMismatch &&
      !unavailable &&
      canFillChargingCost(
        cost: d.cost,
        active: d.isActive,
        endedAt: d.endedAt,
        added: d.energyAddedKwh,
        used: d.energyUsedKwh,
      );

  bool _hasEnergy(dto.ChargingSessionDetail d) =>
      d.endSoc != null || d.energyAddedKwh != null;

  /// V11 电光瓷充电详情：有真实电量时以 Mint 实色焦点压住电量环与读数，
  /// 缺值时退回中性。SOC 区间条与三格电量/费用留作中性卡尾，让数值继续用
  /// Mint / Coral，动作保持钴蓝，不把反白前景带进普通内容。
  Widget _socCard(dto.ChargingSessionDetail d) {
    final active = _hasEnergy(d);
    final fillable = _fillable(d);
    return _inset(
      Padding(
        padding: const EdgeInsets.only(bottom: MileafSpace.s12),
        child: MileafModuleCard.focused(
          key: const ValueKey('charging-summary'),
          hue: active ? MileafDataDomain.energy.hue : null,
          padding: const EdgeInsets.fromLTRB(
            MileafSpace.cardPad,
            MileafSpace.cardPad,
            MileafSpace.cardPad,
            MileafSpace.s12,
          ),
          footer: Builder(
            builder: (context) => _socFooter(context, d, fillable: fillable),
          ),
          child: Builder(builder: (context) => _socFocus(context, d)),
        ),
      ),
    );
  }

  Widget _socFocus(BuildContext context, dto.ChargingSessionDetail d) {
    final colors = context.colors;
    final type = context.type;
    final large = MileafLayout.largeText(context);
    final when = _when(d);
    String level(int? value) => value == null ? '—' : '$value%';
    final interval = Text(
      d.startSoc == null && d.endSoc == null
          ? '$_lEnergy$_lUnknown'
          : '${level(d.startSoc)} → ${level(d.endSoc)}',
      style: type.metricMd.copyWith(color: colors.text),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MileafPeriodHeader(
          label: '充电摘要',
          leading: MileafIcon(
            MileafIconName.bolt,
            size: MileafIconMetrics.cardIcon,
            color: colors.textMuted,
          ),
          range: (
            text: when,
            reading: when.replaceAll(copy.rangeSeparator, '至'),
          ),
        ),
        const SizedBox(height: MileafSpace.s12),
        if (large) ...[
          interval,
          const SizedBox(height: MileafSpace.s8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _socArc(d, large: true),
              const SizedBox(width: MileafSpace.s12),
              Expanded(child: _metaLine(context, d)),
            ],
          ),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _socArc(d, large: false),
              const SizedBox(width: MileafSpace.s16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    interval,
                    const SizedBox(height: MileafSpace.s4),
                    _metaLine(context, d),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _socFooter(
    BuildContext context,
    dto.ChargingSessionDetail d, {
    required bool fillable,
  }) {
    final colors = context.colors;
    final type = context.type;
    final interval = SocIntervalBar(
      start: d.startSoc,
      end: d.endSoc,
      beginLabel: _lStart,
      endLabel: _lEnd,
      compact: true,
      hue: d.endSoc == null ? null : MileafDataDomain.energy.hue,
    );
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        MileafSpace.cardPad,
        MileafSpace.s8,
        MileafSpace.cardPad,
        MileafSpace.cardPad,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (d.endSoc == null)
            Theme(
              data: theme.copyWith(
                extensions: [
                  ...theme.extensions.values,
                  colors.copyWith(accentStrong: colors.textMuted),
                ],
              ),
              child: interval,
            )
          else
            interval,
          const SizedBox(height: MileafSpace.s8),
          _plates(context, d, fillable: fillable),
          if (widget.currency.amountNote case final note?) ...[
            const SizedBox(height: MileafSpace.s8),
            Text(note, style: type.footnote.copyWith(color: colors.textMuted)),
          ],
        ],
      ),
    );
  }

  Widget _socArc(dto.ChargingSessionDetail d, {required bool large}) =>
      BatteryArc(
        hue: MileafDataDomain.energy.hue,
        onHero: _hasEnergy(d),
        level: d.endSoc,
        start: d.startSoc,
        label: '',
        showLabel: large,
        size: large
            ? MileafBatteryMetrics.largeTextSize
            : MileafBatteryMetrics.size,
        semanticsLabel: d.endSoc == null
            ? '$_lEnd$_lEnergy$_lUnknown'
            : '结束电量 ${d.endSoc}%',
      );

  Widget _plates(
    BuildContext context,
    dto.ChargingSessionDetail detail, {
    required bool fillable,
  }) {
    final colors = context.colors;
    final amount = widget.currency.amountValue(detail.cost);
    final cells = [
      MetricColumn(
        label: terms.chargedEnergy,
        value: detail.energyAddedKwh == null
            ? null
            : decimal(detail.energyAddedKwh!),
        unit: detail.energyAddedKwh == null ? null : 'kWh',
        hue: MileafDataDomain.energy.hue,
      ),
      MetricColumn(
        label: terms.gridEnergy,
        value: detail.energyUsedKwh?.toStringAsFixed(2),
        unit: detail.energyUsedKwh == null ? null : 'kWh',
        semanticLabel:
            '${terms.gridEnergy} ${number(detail.energyUsedKwh, 'kWh')}',
      ),
      MetricColumn(
        label: '费用',
        value: detail.cost == null ? '未记录' : amount,
        color: detail.cost == null
            ? colors.textMuted
            : MileafDataDomain.cost.strong(colors),
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final type = context.type;
        final widths = cells.map((cell) {
          return TextPainter.computeWidth(
            text: TextSpan(
              text: cell.value ?? '—',
              style: cell.value == null ? type.metricMd : type.metricSm,
              children: [
                if (cell.unit != null)
                  TextSpan(text: ' ${cell.unit}', style: type.caption),
              ],
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          ).ceilToDouble();
        }).toList();
        final readings = <Widget>[
          for (final (index, cell) in cells.indexed)
            if (widths[index] > box.maxWidth)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(width: widths[index], child: cell),
              )
            else
              cell,
        ];
        if (fillable) {
          readings.last = Wrap(
            spacing: MileafSpace.s8,
            runSpacing: MileafSpace.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              readings.last,
              Semantics(
                label: _lCost,
                button: true,
                excludeSemantics: true,
                onTap: fillCost,
                child: MileafFocusPill.action(
                  label: '补录',
                  icon: MileafActionIcon.addCost,
                  onPressed: fillCost,
                ),
              ),
            ],
          );
        }
        const gap = MileafSpace.s8;
        const separator = gap * 2 + MileafStroke.painted;
        final third = (box.maxWidth - separator * 2) / 3;
        if (MileafLayout.largeText(context) ||
            (MediaQuery.sizeOf(context).width >= MileafBreakpoints.wide &&
                widths.every((width) => width <= third))) {
          return MetricStrip(spacing: gap, children: readings);
        }
        const pairGap = MileafSpace.s4;
        final half = (box.maxWidth - MileafStroke.painted) / 2 - pairGap;
        if (widths.take(2).any((width) => width > half)) {
          return MetricGrid(columns: 1, children: readings);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MetricStrip(spacing: pairGap, children: readings.take(2).toList()),
            const SizedBox(height: MileafSpace.s12),
            readings.last,
          ],
        );
      },
    );
  }

  /// P05 充电过程卡：标题与指标控件在读数头之上，绘图区 200、步进圆钮。
  Widget _processCard() {
    final points = expandedSeries?.series;
    final basic = series?.series ?? const <dto.ChargePoint>[];
    // 图表按站点墙钟时间作图与写轴（R29 + CP04）：先把 UTC 采样换成本地墙钟。
    final times = <DateTime>[
      if (points != null)
        for (final point in points) workspace.calendar!.local(point.t)
      else
        for (final point in basic) workspace.calendar!.local(point.t),
    ];
    final power = <num?>[
      if (points != null)
        for (final point in points) point.power
      else
        for (final point in basic) point.power,
    ];
    final soc = <num?>[
      if (points != null)
        for (final point in points) point.soc
      else
        for (final point in basic) point.soc,
    ];
    final fields =
        expandedSeries?.capabilities.fields ?? const <String, bool>{};
    final extras = <String, (String, String, List<num?>)>{
      for (final entry in const [
        ('voltage_v', '电压', 'V'),
        ('actual_current_a', '实际电流', 'A'),
        ('pilot_current_a', '引导电流', 'A'),
        ('outside_temp_c', '室外温度', '°C'),
        ('rated_range_km', _lRated, 'km'),
        ('ideal_range_km', _lIdeal, 'km'),
        ('charge_energy_added_kwh', '累计充入', 'kWh'),
      ])
        if (points != null && fields[entry.$1] == true)
          entry.$1: (
            entry.$2,
            entry.$3,
            [
              for (final point in points)
                switch (entry.$1) {
                  'voltage_v' => point.voltageV,
                  'actual_current_a' => point.actualCurrentA,
                  'pilot_current_a' => point.pilotCurrentA,
                  'outside_temp_c' => point.outsideTempC,
                  'rated_range_km' => point.ratedRangeKm,
                  'ideal_range_km' => point.idealRangeKm,
                  _ => point.chargeEnergyAddedKwh,
                },
            ],
          ),
    };
    final extra = extras[processMetric];
    final label = switch (processMetric) {
      'power' => _lPower,
      'soc' => _lEnergy,
      _ => extra?.$1 ?? _lPower,
    };
    final unit = switch (processMetric) {
      'power' => 'kW',
      'soc' => '%',
      _ => extra?.$2 ?? 'kW',
    };
    final values = switch (processMetric) {
      'power' => power,
      'soc' => soc,
      _ => extra?.$3 ?? power,
    };
    final hue = processMetric == 'outside_temp_c' && extra != null
        ? MileafDataDomain.climate.hue
        : MileafDataDomain.energy.hue;
    return _card(
      hue: values.any((value) => value != null) ? hue : null,
      TimeSeriesChart(
        hue: hue,
        title: '充电过程',
        unit: unit,
        times: times,
        series: [ChartSeries(label: label, values: values)],
        semanticsLabel: '$label充电曲线',
        plotKey: const Key('charging-time-chart'),
        height: MileafSpace.detailChartHeight,
        showYAxis: true,
        yRange: processMetric == 'soc' ? (0, 100) : null,
        tickLabel: copy.formatAxisTime,
        readoutDate: copy.formatAxisTime,
        readoutScale: ChartReadoutScale.detail,
        emptyMessage: '这次充电没有采样点',
        headerTrailing: ChipRow(
          equalWidth: true,
          children: [
            StatusChip(
              label: _lPower,
              selected: processMetric == 'power',
              onTap: () => setState(() => processMetric = 'power'),
            ),
            StatusChip(
              label: _lEnergy,
              selected: processMetric == 'soc',
              onTap: () => setState(() => processMetric = 'soc'),
            ),
            for (final entry in extras.entries)
              StatusChip(
                label: entry.value.$1,
                selected: processMetric == entry.key,
                onTap: () => setState(() => processMetric = entry.key),
              ),
          ],
        ),
      ),
    );
  }

  Widget _mapCard(dto.ChargingSessionDetail d) => _group(
    title: '充电地点',
    rows: [
      MapPanel(
        key: ValueKey('charging-map:${owner.generation}:$vehicle:${widget.id}'),
        scene: placeScene(
          location: MapCoordinate(
            d.location.lat?.toDouble(),
            d.location.lon?.toDouble(),
          ),
          brightness: Theme.of(context).brightness,
          interactive: false,
        ),
        consent: _mapConsent,
        platform: _mapPlatform,
        height: MileafLayout.mapHeight(context, normal: 240),
        borderRadius: BorderRadius.zero,
      ),
    ],
  );

  /// 分组标题 + 分组卡 + 可选脚注。
  Widget _group({
    required String title,
    required List<Widget> rows,
    String? footnote,
    MileafHue? hue,
    EdgeInsetsGeometry padding = const EdgeInsets.only(bottom: MileafSpace.s16),
  }) => _inset(
    Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MileafGroupHeader(title: title),
          const SizedBox(height: MileafSpace.s8),
          MileafGroupCard(
            hue: hue,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...rows,
                if (footnote != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      MileafSpace.cardPad,
                      MileafSpace.s8,
                      MileafSpace.cardPad,
                      MileafSpace.s12,
                    ),
                    child: Text(
                      footnote,
                      style: context.type.footnote.copyWith(
                        color: context.colors.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  /// D-AP07-05 同类处理：大字时行尾值移到第二行，避免 320/360 下溢出。
  Widget _factRow({
    required String title,
    String? value,
    bool bottomLine = false,
    MileafHue? readoutHue,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available =
            constraints.maxWidth - 2 * MileafSpace.cardPad - MileafSpace.s12;
        final stacked =
            MileafLayout.largeText(context) ||
            TextPainter.computeWidth(
                  text: TextSpan(
                    text: '$title${value ?? ''}',
                    style: context.type.body,
                  ),
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                ) >
                available;
        return MileafGroupRow(
          title: title,
          value: stacked ? null : value,
          meta: stacked ? value : null,
          bottomLine: bottomLine,
          readoutHue: readoutHue,
        );
      },
    );
  }

  /// Prism S13.3 明细表：起止时间与币种；时长与状态放在摘要卡的状态行，
  /// 电量与费用在摘要三格里，不再另起一张重复两项电量的分组卡。
  Widget _detailCard(dto.ChargingSessionDetail d) => _group(
    title: _lDetail,
    rows: [
      _factRow(title: _lStart, value: _recordDate(d.startedAt)),
      _factRow(
        title: _lEnd,
        value: d.endedAt == null ? '—' : _recordDate(d.endedAt!),
      ),
      _factRow(
        title: '币种',
        value: widget.currency.code ?? '币种未记录',
        bottomLine: true,
      ),
    ],
    footnote: '时间按站点时区显示；充入电量与电网用电分别计量，不能相加。',
  );

  Widget _costCard(dto.ChargingSessionDetail d) {
    final extra = expandedDetail!;
    final cost = d.cost;
    final added = extra.unitCostAdded?.value;
    final grid = extra.unitCostGrid?.value;
    final hue = MileafDataDomain.cost.hue;
    return _group(
      title: '费用明细',
      hue: cost == null && added == null && grid == null ? null : hue,
      rows: [
        _factRow(
          title: '已记录费用',
          value: widget.currency.amountValue(cost),
          readoutHue: cost == null ? null : hue,
        ),
        _factRow(
          title: '每度充入电',
          value: added == null
              ? '—'
              : '${widget.currency.amountValue(added)}/kWh',
          readoutHue: added == null ? null : hue,
        ),
        _factRow(
          title: '每度电网用电',
          value: grid == null
              ? '—'
              : '${widget.currency.amountValue(grid)}/kWh',
          bottomLine: true,
          readoutHue: grid == null ? null : hue,
        ),
      ],
      footnote: '均价按对应电量计，仅含有费用的充电；费用未知不代表免费。',
    );
  }

  Widget _vehicleCard(dto.ChargingSessionDetail d) {
    final extra = expandedDetail!;
    final fields = extra.capabilities?.fields ?? const <String, bool>{};
    String? range(num? start, num? end, String field) => fields[field] == true
        ? '${number(start, 'km')} → ${number(end, 'km')}'
        : '未受站点支持';
    return _group(
      title: '车辆与环境',
      rows: [
        _factRow(
          title: '室外温度均值',
          value: d.outsideTempCAvg == null
              ? '—'
              : vehicle_copy.temperatureValue(d.outsideTempCAvg!),
          readoutHue: d.outsideTempCAvg == null
              ? null
              : MileafDataDomain.climate.hue,
        ),
        _factRow(
          title: _lRated,
          value: range(
            extra.startRatedRangeKm,
            extra.endRatedRangeKm,
            'start_rated_range_km',
          ),
        ),
        _factRow(
          title: _lIdeal,
          value: range(
            extra.startIdealRangeKm,
            extra.endIdealRangeKm,
            'start_ideal_range_km',
          ),
        ),
        _factRow(title: '充电器品牌', value: extra.charger?.fastChargerBrand ?? '—'),
        _factRow(title: '充电器类型', value: extra.charger?.fastChargerType ?? '—'),
        _factRow(title: '充电线', value: extra.charger?.connChargeCable ?? '—'),
        if (extra.charger?.sourceSampleAt != null)
          _factRow(
            title: '充电器记录时间',
            value: _recordDate(extra.charger!.sourceSampleAt!),
          ),
      ],
      footnote: '温度为室外均值；续航是额定或理想口径，不代表实际可达距离。',
    );
  }

  /// P05 电池加热：图例行写开启、关闭、未知，脚注说明时间重叠。
  Widget _heaterCard(dto.ChargingSessionDetail d) {
    final events = [
      for (final event
          in expandedSeries?.stateEvents?.events ??
              const <expanded.StateEvent>[])
        if (event.field == 'battery_heater' ||
            event.field == 'battery_heater_on')
          event,
    ]..sort((a, b) => a.t.compareTo(b.t));
    final spans = <String, Duration>{};
    if (events.isNotEmpty) {
      for (var index = 0; index < events.length; index++) {
        final from = events[index].t;
        final to = index + 1 < events.length
            ? events[index + 1].t
            : (d.endedAt ?? workspace.session.now());
        if (!to.isAfter(from)) continue;
        final label = switch (events[index].value) {
          true => _lOn,
          false => _lOff,
          null => _lUnknown,
        };
        spans[label] = (spans[label] ?? Duration.zero) + to.difference(from);
      }
    }
    return _group(
      title: '电池加热',
      rows: [
        for (final label in const [_lOn, _lOff, _lUnknown])
          _factRow(
            title: label,
            value: spans[label] == null ? '—' : copy.duration(spans[label]!),
            bottomLine: label == _lUnknown,
          ),
      ],
      footnote: events.isEmpty ? '没有记录到电池加热的状态变化。' : '时间重叠的记录可展开查看。',
    );
  }

  Widget _notes(dto.ChargingSessionDetail d) {
    final process = expandedDetail?.processMetrics;
    final windows = [
      for (final window in process?.socWindows ?? const <expanded.SocWindow>[])
        !d.isActive &&
                window.status == 'available' &&
                window.elapsedSeconds != null
            ? '${window.thresholdPrecision == 'exact' ? '记录达到' : '记录跨越'} ${window.startObservedSoc ?? '—'}% → ${window.endObservedSoc ?? '—'}%，用时 ${decimal(window.elapsedSeconds! / 60)} 分钟'
            : '20% → 80% 用时暂不可用：${windowReason(d.isActive ? 'incomplete_session' : window.status)}',
    ];
    return MileafDataNotes(
      groups: [
        MileafDataNoteGroup(
          category: DataNoteCategory.caliber,
          note: process == null
              ? '原始充电过程指标暂不可用；— 表示缺失，不代表零。'
              : '服务器返回 ${process.powerValidSamples} 个有效功率采样，覆盖 ${decimal(process.observedSeconds)} 秒、未覆盖 ${decimal(process.uncoveredSeconds)} 秒；— 表示缺失，不代表零。',
        ),
        if (windows.isNotEmpty)
          MileafDataNoteGroup(
            category: DataNoteCategory.records,
            note: windows.join('；'),
          ),
        MileafDataNoteGroup(
          category: DataNoteCategory.time,
          note:
              '时间按站点时区（${workspace.calendar?.identifier ?? 'UTC'}）显示；历史数据按站点记录归属。',
        ),
        MileafDataNoteGroup(
          category: DataNoteCategory.source,
          note: '结果来自原始记录；抽样曲线不用于计算峰值或时长。',
        ),
        MileafDataNoteGroup(
          category: DataNoteCategory.technical,
          note: [
            '原始功率峰值 ${number(process?.powerMaxKw, 'kW')}',
            '记录平均功率 ${number(process?.powerTimeWeightedKw, 'kW')}',
            '记录编号 ${d.id}',
            '$_lStart ${precise(d.startedAt)}',
            '$_lEnd ${precise(d.endedAt)}',
            if (d.location.geofence != null) '围栏 ${d.location.geofence}',
            if (d.location.address != null &&
                d.location.address != d.location.displayName)
              '地址 ${d.location.address}',
            '充电相数 ${d.chargerPhasesMode ?? '—'}',
            '序列分辨率 ${series?.resolution ?? '—'}',
          ].join('；'),
          copyable: true,
        ),
      ],
    );
  }

  /// Prism S13.3 底部动作区：只在「显式启用 + 本单确实缺费 + 可补录」时出现，
  /// 冻结在不透明 surface 上；缺费本身不是错误态，措辞只陈述事实（S13.2）。
  Widget _costBar() => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.surface,
      border: Border(
        top: BorderSide(
          color: context.colors.lineStrong,
          width: MileafStroke.painted,
        ),
      ),
    ),
    child: SafeArea(
      top: false,
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: MileafBreakpoints.maxContent,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: MileafLayout.pageInset(context),
              vertical: MileafSpace.s8,
            ),
            child: Builder(
              builder: (context) {
                final large = MileafLayout.largeText(context);
                // 大字：说明与按钮各占一行，按钮拉满；常规：说明在左、按钮自然宽。
                // 按钮自身在 expand 时用 Row(max)+Flexible，必须拿到有界宽度，
                // 因此常规分行时把 expand 关掉，避免无界行内出现非零 flex。
                final action = MileafButton(
                  label: _lCost,
                  icon: MileafActionIcon.addCost,
                  onPressed: fillCost,
                  expand: large,
                );
                final label = Text(
                  '本次充电未记录费用',
                  style: context.type.subheadline.copyWith(
                    color: context.colors.textSecondary,
                  ),
                );
                if (large) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      label,
                      const SizedBox(height: MileafSpace.s8),
                      action,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: label),
                    const SizedBox(width: MileafSpace.s12),
                    action,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.currency,
    builder: (context, _) => Scaffold(
      // 补录键盘由弹层自己避让；背景详情无输入框，不随键盘收缩底部动作区。
      resizeToAvoidBottomInset: false,
      appBar: mileafPageBar(
        context,
        title: const Text('充电详情'),
        actions: [
          MileafIconButton(
            icon: MileafIconName.refresh,
            tooltip: '刷新充电明细',
            fill: MileafIconButtonFill.surface,
            onPressed: detailLoading
                ? null
                : () async {
                    // P05 只留一个刷新：明细与曲线一起更新（AU13）。
                    await loadDetail(force: true, refreshSeries: false);
                    loadSeries(force: true);
                  },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: MileafContent(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    if (detailLoading || seriesLoading)
                      const MileafProgressLine(),
                    if (detailLoading && detail == null) _loadingCard(_lDetail),
                    if (detailError case final message?)
                      _failureCard(
                        message,
                        retryLabel: '重试读取充电明细',
                        retry: () => loadDetail(force: true),
                        snapshot: detailCheckedAt,
                        canReturn: unavailable,
                      ),
                    if (detail case final d?) ...[_identity(d), _socCard(d)],
                    if (seriesLoading && series == null && !ownershipMismatch)
                      _loadingCard(_curve),
                    if (seriesError case final message?)
                      _failureCard(
                        message,
                        retryLabel: '重试读取充电曲线',
                        retry: () => loadSeries(force: true),
                        snapshot: series == null ? null : seriesCheckedAt,
                      ),
                    if (!ownershipMismatch &&
                        (series != null || expandedSeries != null))
                      _processCard(),
                    if (detail case final d?) ...[
                      _mapCard(d),
                      _detailCard(d),
                      if (expandedDetail != null) ...[
                        _costCard(d),
                        _vehicleCard(d),
                      ],
                      _heaterCard(d),
                      _inset(
                        Padding(
                          padding: const EdgeInsets.only(
                            top: MileafSpace.s8,
                            bottom: MileafSpace.s24,
                          ),
                          child: _notes(d),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (detail case final d?)
              if (_fillable(d)) _costBar(),
          ],
        ),
      ),
    ),
  );
}
