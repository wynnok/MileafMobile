import 'dart:async';

import 'package:flutter/material.dart';

import 'api.dart';
import 'copy/dates.dart' as copy_dates;
import 'copy/durations.dart' as copy_durations;
import 'copy/messages.dart' as copy_msg;
import 'copy/state_feedback.dart';
import 'copy/terms.dart' as terms;
import 'charging_page.dart';
import 'charging_detail.dart';
import 'charging_experience_contract.g.dart' as expanded;
import 'charging_statistics_contract.g.dart' as legacy;
import 'design/components/components.dart';
import 'design/components/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'reading_scope.dart';
import 'workspace.dart';
import 'statistics_insights_page.dart';
import 'statistics_period.dart';
import 'record_drill.dart';
import 'copy/records.dart' as records_copy;
import 'statistics_usage_page.dart';

class StatisticsChargingPage extends StatefulWidget {
  const StatisticsChargingPage({super.key, required this.context});
  final StatisticsInsightsContext context;
  @override
  State<StatisticsChargingPage> createState() => _StatisticsChargingPageState();
}

class _StatisticsChargingPageState extends State<StatisticsChargingPage>
    with
        WidgetsBindingObserver,
        ReadingLifecycle<StatisticsChargingPage>,
        CostAwareReading<StatisticsChargingPage> {
  legacy.ChargingStats? data;
  expanded.ChargingStats? richer;
  String? error, capabilityError;
  String? locationsError, locationCursor, queryIdentity;
  Object? queryOwner;
  final locations = <expanded.ChargingLocation>[];
  bool locationsLoading = false, expandedAvailable = false;
  int locationSequence = 0;
  bool loading = false;
  bool childRouteOpen = false;
  bool resuming = false;
  int sequence = 0, metric = 0, selectedBucket = 0;

  /// Calendar instant of the bucket the owner picked. A refresh, TTL check or
  /// fee invalidation re-resolves it against the buckets it is given, so the
  /// reading survives a same-context reload; an explicit new period or target
  /// clears it.
  DateTime? bucketAt;
  DateTime? checkedAt;
  String? readingIdentity;
  String readingKey(StatisticsInsightsContext c) =>
      '${c.workspace.session.current?.generation}/${c.workspace.selectedId}/${c.workspace.calendar?.identifier}/${c.selection.identity}';
  StatisticsInsightsContext get scope => widget.context;
  StatisticsWindow? actualWindow;
  StatisticsWindow get displayWindow => actualWindow ?? scope.window;
  String get chartTitle =>
      records_copy.chargingTitle(displayWindow.bucket, metric);
  bool recordsMatch = false;
  @override
  VehicleWorkspace get workspace => scope.workspace;
  String identity(StatisticsInsightsContext c) =>
      '${c.workspace.revision}/${c.workspace.selectedId}/${c.workspace.calendar!.identifier}/${c.window.from}/${c.window.to}/${c.window.bucket}';
  @override
  void initState() {
    super.initState();
    initCostReading();
    scope.workspace.addCostReader(refreshCost);
    WidgetsBinding.instance.addObserver(this);
    readingIdentity = readingKey(scope);
    if (scope.revalidate == null) {
      load();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && readingVisible) resumeReading();
      });
    }
  }

  @override
  void didUpdateWidget(covariant StatisticsChargingPage old) {
    super.didUpdateWidget(old);
    if (readingIdentity != readingKey(scope) ||
        queryIdentity != identity(scope) ||
        !identical(queryOwner, scope.workspace.session.current)) {
      data = null;
      actualWindow = null;
      richer = null;
      checkedAt = null;
      if (readingIdentity != readingKey(scope)) {
        bucketAt = null;
        selectedBucket = 0;
      }
      readingIdentity = readingKey(scope);
      locations.clear();
      locationCursor = null;
      locationSequence++;
      if (readingWasVisible && !resuming) load();
    }
  }

  @override
  void dispose() {
    scope.workspace.removeCostReader(refreshCost);
    WidgetsBinding.instance.removeObserver(this);
    sequence++;
    locationSequence++;
    super.dispose();
  }

  Future<bool> refreshCost() async {
    // An embedded topic can be hidden with the statistics tab; it keeps its
    // snapshot and consumes the revision when visible again. A modal fee sheet
    // over the topic is still the owner's active context, so it refreshes.
    if (!readingActive || childRouteOpen) {
      deferCost();
      return false;
    }
    final refreshed = await _refreshCostNow();
    if (refreshed) consumeCost();
    return refreshed;
  }

  Future<bool> _refreshCostNow() async {
    await load(force: true, waitForLocations: true);
    return readingPresent &&
        !childRouteOpen &&
        error == null &&
        locationsError == null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (readingVisible && state == AppLifecycleState.resumed) resumeReading();
  }

  /// A visible topic follows its own cache TTL even when the parent overview
  /// topic's driving snapshot is still fresh.
  @override
  Future<void> resumeReading() async {
    if (resuming) return;
    resuming = true;
    try {
      if (scope.revalidate != null) {
        await scope.revalidate!();
        await WidgetsBinding.instance.endOfFrame;
      }
      if (!mounted || !readingVisible) return;
      if (!costPending) {
        await load();
        return;
      }
      final refreshed = await _refreshCostNow();
      if (refreshed) consumeCost();
    } finally {
      resuming = false;
    }
  }

  Future<void> load({bool force = false, bool waitForLocations = false}) async {
    final workspace = scope.workspace, owner = scope.workspace.session.current;
    final vehicle = workspace.selectedId, key = identity(scope);
    if (owner == null || vehicle == null) return;
    queryIdentity = key;
    queryOwner = owner;
    final request = ++sequence;
    setState(() {
      loading = true;
      error = null;
      capabilityError = null;
    });
    bool valid() =>
        mounted &&
        request == sequence &&
        workspace.session.isCurrent(owner) &&
        identity(scope) == key;
    var available = expandedAvailable;
    try {
      final result = await workspace.cache.get(owner, 'meta', force: force);
      available = supportsChargingRecords(result.body);
    } catch (_) {
      if (valid()) setState(() => capabilityError = '补能能力暂不可用，保留基础统计');
    }
    if (!valid()) return;
    if (!readingPresent) {
      setState(() => loading = false);
      return;
    }
    expandedAvailable = available;
    final locationsRead = available ? loadLocations(force: force) : null;
    if (!waitForLocations && locationsRead != null) unawaited(locationsRead);
    try {
      final query = scope.window.query('charging', workspace.calendar!);
      if (available) query['time_basis'] = 'ended_at';
      final result = await workspace.cache.get(
        owner,
        'vehicles/$vehicle/stats',
        query: query,
        force: force,
      );
      final basic = legacy.ChargingStats.fromJson(result.body);
      final detail = available
          ? expanded.ChargingStats.fromJson(result.body)
          : null;
      if (valid()) {
        setState(() {
          data = basic;
          actualWindow = scope.window.effective(result.body);
          recordsMatch =
              recordBasis(result.body, workspace, charging: true) == 'ended_at';
          richer = detail;
          checkedAt = result.checkedAt;
          // Keep the chosen bucket by its calendar instant; a bucket that is
          // gone falls back to the nearest earlier one that still exists.
          final times = [for (final b in basic.buckets) b.bucketStart];
          selectedBucket = bucketIndexAt(times, bucketAt) ?? 0;
          bucketAt = times.isEmpty ? null : times[selectedBucket];
        });
      }
    } catch (failure) {
      if (valid()) {
        setState(
          () => error =
              '${failure is ApiFailure ? failure.message : '补能统计暂不可用'}${data != null ? '；保留上次快照' : ''}',
        );
      }
    } finally {
      if (waitForLocations && locationsRead != null) await locationsRead;
      if (valid()) setState(() => loading = false);
    }
  }

  Map<String, String> get sharedQuery => {
    'from': scope.window.from.toIso8601String(),
    'to': scope.window.to.toIso8601String(),
    'tz': scope.workspace.calendar!.identifier,
    'time_basis': 'ended_at',
  };

  Future<void> loadLocations({bool force = false, bool more = false}) async {
    final workspace = scope.workspace, owner = scope.workspace.session.current;
    final vehicle = workspace.selectedId, key = identity(scope);
    if (owner == null || vehicle == null) return;
    final attempt = ++locationSequence;
    final cursor = more ? locationCursor : null;
    setState(() {
      locationsLoading = true;
      locationsError = null;
    });
    bool valid() =>
        mounted &&
        attempt == locationSequence &&
        workspace.session.isCurrent(owner) &&
        identity(scope) == key;
    try {
      final response = await workspace.cache.get(
        owner,
        'vehicles/$vehicle/charging-locations',
        query: {...sharedQuery, 'limit': '20', 'cursor': ?cursor},
        force: force,
      );
      final page = expanded.ChargingLocationPage.fromJson(response.body);
      if (valid()) {
        setState(() {
          if (!more) locations.clear();
          final ids = locations.map((p) => p.locationId).toSet();
          locations.addAll(page.items.where((p) => ids.add(p.locationId)));
          locationCursor = page.nextCursor;
        });
      }
    } catch (_) {
      if (valid()) {
        setState(
          () => locationsError =
              '地点账目暂不可用${locations.isNotEmpty ? '；保留上次快照' : ''}',
        );
      }
    } finally {
      if (valid()) setState(() => locationsLoading = false);
    }
  }

  Future<void> openRecords({
    String? type,
    expanded.ChargingLocation? place,
  }) async {
    final window = displayWindow, calendar = scope.workspace.calendar!;
    final start = window.from, end = window.to;
    final first = calendar.local(start);
    final last = calendar.local(end.subtract(const Duration(microseconds: 1)));
    final filter = ChargingFilter()
      ..selection = StatisticsSelection.custom(first, last);
    childRouteOpen = true;
    try {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (context) => Scaffold(
            appBar: mileafPageBar(
              context,
              title: const Text(records_copy.chargeRecords),
            ),
            body: ChargingPage(
              workspace: scope.workspace,
              currency: scope.currency,
              filter: filter,
              initialEntry: ChargingEntry(
                from: start,
                to: end,
                chargingType: type,
                locationId: place?.locationId,
                locationName: place?.location.displayName,
              ),
              onRecord: (_, id) => openChargingDetail(
                context,
                scope.workspace,
                scope.currency,
                id,
              ),
            ),
          ),
        ),
      );
    } finally {
      // A thrown route must not leave the topic permanently "covered", or the
      // deferred fee refresh would never run.
      childRouteOpen = false;
    }
  }

  StatisticsWindow? get selectedRecords {
    final stats = richer;
    if (!expandedAvailable || stats == null || !recordsMatch) {
      return null;
    }
    final b = stats.buckets.elementAtOrNull(selectedBucket);
    if (b == null || b.sessions <= 0) return null;
    final known = switch (metric) {
      0 => b.energyKnownSessions > 0,
      1 => b.costKnownSessions > 0 && b.cost != null,
      2 => b.unitCostAdded.value != null,
      _ => true,
    };
    return known
        ? recordWindow(displayWindow, scope.workspace.calendar!, b.bucketStart)
        : null;
  }

  Future<void> openBucket(StatisticsWindow window) async {
    childRouteOpen = true;
    try {
      await openChargeRecords(
        context,
        scope.workspace,
        scope.currency,
        window,
        'ended_at',
        metric: chartTitle,
      );
    } finally {
      childRouteOpen = false;
    }
  }

  String _cost(num? value) => scope.currency.amountValue(value);

  /// P09/R03/R05：四个指标选项共用中性轨道；320宽或大字用 2×2，
  /// 普通宽度单行（200% 下 2×2 仍可容纳短词，无需单列）。
  /// 可见短词沿 P09，完整口径由图标题、系列名与读屏保留。
  Widget _metricControls() {
    const short = ['电量', '费用', '均价', '次数'];
    StatusChip chip(int i) => StatusChip(
      label: short[i],
      selected: metric == i,
      onTap: () => setState(() => metric = i),
    );
    return ChipRow(
      equalWidth: true,
      children: [for (var i = 0; i < short.length; i++) chip(i)],
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: scope.currency,
    builder: (context, _) {
      final stats = data, detail = richer;
      final totals = stats?.totals, rich = detail?.totals;
      final children = <Widget>[
        _identity(),
        const SizedBox(height: MileafSpace.s12),
        if (capabilityError != null)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s8),
            child: InlineBanner(
              message: capabilityError!,
              tone: BannerTone.warning,
              actionLabel: '重试',
              onAction: () => load(force: true),
            ),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s8),
            child: InlineBanner(
              message: error!,
              tone: BannerTone.error,
              actionLabel: '重试',
              onAction: () => load(force: true),
            ),
          ),
        if (loading && totals != null)
          const Padding(
            padding: EdgeInsets.only(top: MileafSpace.s8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [MileafProgressLine(), Text('正在更新')],
            ),
          ),
        // 0 条记录不是「费用 0 元、0 次 0 kWh」：直接走空态，不画空账目。
        if (totals != null && totals.sessions > 0) ...[
          _conclusion(totals, rich),
          _trend(stats!, detail),
          if (selectedRecords case final records?)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: MileafSpace.s8),
                // CL14/CL06：下钻行补行尾箭头（与「查看对比明细」同一语法）。
                child: TextButton.icon(
                  onPressed: () => openBucket(records),
                  icon: MileafIcon(
                    MileafIconName.chevron,
                    size: MileafIconMetrics.inline,
                    color: context.colors.accentStrong,
                  ),
                  label: Text(
                    recordLabel(scope.workspace, records, charging: true),
                    semanticsLabel: copy_dates.readRangeLabel(
                      recordLabel(scope.workspace, records, charging: true),
                    ),
                  ),
                ),
              ),
            ),
          _facts(totals, rich),
          _composition(totals, rich),
          if (expandedAvailable) _locationSection(),
          const SizedBox(height: MileafSpace.section),
          _dataNotes(detail),
        ] else if (!loading && error == null)
          // MG09 空态分档：无数据档现状句与建议动作走共享构造。
          StateView(
            kind: StateViewKind.empty,
            title: emptyStateCopy(EmptyStateTier.noData, object: '充电记录').status,
            message: '换一个期间或继续记录。',
            actionLabel: '刷新',
            actionSemanticLabel: '重试读取补能统计',
            onAction: () => load(force: true),
          ),
      ];
      final column = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
      // R01：专题主体沿共享内容限宽，与其他专题页一致。
      return scope.compact
          ? ListView(
              padding: MileafLayout.pagePadding(context, top: MileafSpace.s8),
              children: children,
            )
          : MileafContent(
              child: SingleChildScrollView(
                padding: MileafLayout.pagePadding(context, top: MileafSpace.s8),
                child: column,
              ),
            );
    },
  );

  /// R25 专题骨架身份块：问题式标题 + 区间与归期口径；专题刷新圆钮在行尾。
  Widget _identity() {
    final colors = context.colors;
    final type = context.type;
    final calendar = scope.workspace.calendar!;
    final range = displayWindow.range(calendar, workspace.session.now())!;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('充电费用', style: type.title2.copyWith(color: colors.text)),
              const SizedBox(height: MileafSpace.s4),
              Text(
                '${range.text}，按结束日期统计，仅含已完成的充电',
                style: type.subheadline.copyWith(color: colors.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(width: MileafSpace.s8),
        MileafIconButton(
          icon: MileafIconName.refresh,
          tooltip: '刷新补能统计',
          fill: MileafIconButtonFill.surface,
          onPressed: loading ? null : () => load(force: true),
        ),
      ],
    );
  }

  /// P09 结论卡：已记录费用 display +「N 次中 M 次有费用」+ 充入均价。
  /// S05：legacy 契约呈现服务端费用总计；expanded 且 0 条已知费用是缺失。
  Widget _conclusion(
    legacy.ChargingMetrics totals,
    expanded.ChargingMetrics? rich,
  ) {
    final known = rich?.costKnownSessions ?? 0;
    final legacyStats = rich == null;
    final cost = totals.cost == null || (!legacyStats && known == 0)
        ? null
        : scope.currency.amountValue(totals.cost);
    final note = scope.currency.amountNote;
    final costEnergy = rich == null
        ? null
        : '${rich.costKnownEnergyKwh.toStringAsFixed(1)} kWh';
    final calendar = workspace.calendar!;
    final range = displayWindow.range(calendar, workspace.session.now());
    final hue = MileafDataDomain.cost.hue;
    final energyMissing = rich != null && rich.energyKnownSessions == 0;
    return MileafModuleCard.focused(
      hue: cost == null ? null : hue,
      child: Builder(
        builder: (context) {
          final colors = context.colors;
          final type = context.type;
          final unitCostColor = MileafModuleCard.onSolid(context)
              ? colors.text
              : MileafDataDomain.cost.strong(colors);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // S05.4 焦点卡头：图标 + 主读数名 + 右端区间。
              MileafPeriodHeader(
                label: '已记录费用',
                range: range,
                leading: MileafIcon(
                  MileafIconName.wallet,
                  size: MileafIconMetrics.cardIcon,
                  color: colors.textMuted,
                ),
              ),
              const SizedBox(height: MileafSpace.s12),
              MileafNumber(value: cost, scale: MetricValueScale.display),
              // R02：缺失主值「—」配明确口径，不用巨大符号充当主视觉。
              if (!legacyStats && known == 0)
                Text(
                  '暂无已知费用',
                  style: type.footnote.copyWith(color: colors.textSecondary),
                ),
              // CP03/CP09：币种未设置时数值不带符号，口径写在旁注。
              if (note != null)
                Padding(
                  padding: const EdgeInsets.only(top: MileafSpace.s4),
                  child: Text(
                    note,
                    style: type.footnote.copyWith(color: colors.textSecondary),
                  ),
                ),
              if (!legacyStats) ...[
                const SizedBox(height: MileafSpace.s8),
                Text(
                  '${totals.sessions} 次中 $known 次有费用',
                  style: type.body.copyWith(
                    color: colors.text,
                    fontWeight: MileafType.weightSemiBold,
                  ),
                ),
                const SizedBox(height: MileafSpace.s12),
                // S16：辅助读数走发丝线 + MetricStrip（大字自动转纵向）。
                Container(
                  height: MileafStroke.painted,
                  color: colors.lineStrong,
                ),
                const SizedBox(height: MileafSpace.s12),
                MetricStrip(
                  children: [
                    MetricColumn(
                      label: terms.chargedEnergy,
                      value: energyMissing
                          ? null
                          : totals.energyAddedKwh.toStringAsFixed(1),
                      unit: 'kWh',
                      hue: MileafDataDomain.energy.hue,
                    ),
                    MetricColumn(
                      label: terms.charging,
                      value: '${totals.sessions}',
                      unit: terms.chargeCount,
                      hue: MileafDataDomain.energy.hue,
                    ),
                  ],
                ),
                const SizedBox(height: MileafSpace.s12),
                Text.rich(
                  TextSpan(
                    text: '充入均价 ',
                    children: [
                      TextSpan(
                        text:
                            '${scope.currency.amountValue(rich.unitCostAdded.value)}/kWh',
                        style: rich.unitCostAdded.value == null
                            ? null
                            : TextStyle(color: unitCostColor),
                      ),
                    ],
                  ),
                  style: type.body.copyWith(color: colors.textSecondary),
                ),
                if (costEnergy != null)
                  Padding(
                    padding: const EdgeInsets.only(top: MileafSpace.s4),
                    child: Text(
                      '有费用的 $known 次共入电 $costEnergy',
                      style: type.footnote.copyWith(color: colors.textMuted),
                    ),
                  ),
              ] else
                Padding(
                  padding: const EdgeInsets.only(top: MileafSpace.s8),
                  child: Text(
                    '旧版统计不含费用覆盖与配对均价口径。',
                    style: type.footnote.copyWith(color: colors.textSecondary),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// P09 主图卡：每日充电量（分段：电量/费用/均价/次数）；完整口径在图题与读屏，
  /// 「点按读值」类提示删除（R29/CP11）；读数头数值角色用专题档 metricSm。
  Widget _trend(legacy.ChargingStats stats, expanded.ChargingStats? detail) {
    final buckets = stats.buckets;

    final title = chartTitle;
    final units = [
      'kWh',
      scope.currency.symbol,
      '${scope.currency.symbol}/kWh',
      '次',
    ];
    final values = [
      for (var i = 0; i < buckets.length; i++)
        switch (metric) {
          0 =>
            detail != null &&
                    detail.buckets[i].sessions > 0 &&
                    detail.buckets[i].energyKnownSessions == 0
                ? null
                : buckets[i].energyAddedKwh,
          1 =>
            // R06.8/S05：没有一条已知费用的桶是缺失，不是真实的 0 元。
            detail != null &&
                    buckets[i].sessions > 0 &&
                    detail.buckets[i].costKnownSessions == 0
                ? null
                : buckets[i].cost,
          2 =>
            detail?.buckets[i].unitCostAdded.value ??
                (detail == null ? buckets[i].costPerKwh : null),
          _ => buckets[i].sessions,
        },
    ];
    final selected = selectedBucket.clamp(0, buckets.length - 1);
    final calendar = workspace.calendar!;
    final now = workspace.session.now();
    final times = [for (final bucket in buckets) bucket.bucketStart];
    String readDate(DateTime t) =>
        bucketReadout(displayWindow, calendar, now, t);

    // R24：同一区块内相邻卡片之间 cardInset（12）——结论卡是焦点卡，趋势图
    // 是它的下一张卡，与 P10 续航、P08 能耗同构；区块之间才用 section。
    // CL01/CL12：电量与次数属 energy，费用与均价属 cost。
    final hue = metric >= 1 && metric <= 2
        ? MileafDataDomain.cost.hue
        : MileafDataDomain.energy.hue;
    return Padding(
      padding: const EdgeInsets.only(top: MileafSpace.cardInset),
      // S14.2：图表卡 = 普通模块卡 + 卡头 + showHeading:false 的图。
      child: MileafModuleCard(
        key: const ValueKey('charging-trend-card'),
        hue: hue,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MileafPeriodHeader(
              label: title,
              leading: MileafIconBadge(
                hue == MileafHue.coral
                    ? MileafIconName.wallet
                    : MileafIconName.bolt,
                hue: hue,
              ),
            ),
            const SizedBox(height: MileafSpace.s8),
            TimeSeriesChart(
              showHeading: false,
              showYAxis: true,
              title: title,
              unit: units[metric],
              hue: hue,
              subtitle: '按结束日期统计',
              times: times,
              series: [
                ChartSeries(
                  label: title,
                  values: values,
                  style: metric == 2
                      ? ChartSeriesStyle.line
                      : ChartSeriesStyle.bars,
                ),
              ],
              semanticsLabel: '$title图表，单位${units[metric]}，按结束日。',
              controls: _metricControls(),
              plotKey: const ValueKey('charging-topic-plot'),
              selectedIndex: selected,
              onSelected: (value) => setState(() {
                selectedBucket = value;
                bucketAt = value < buckets.length
                    ? buckets[value].bucketStart
                    : null;
              }),
              readoutScale: ChartReadoutScale.detail,
              // R06.3：专题主图绘图区 200；R06.4 大字扩大所需高度。
              height: MileafLayout.largeText(context)
                  ? 240
                  : MileafSpace.detailChartHeight,
              tickLabel: bucketTicks(displayWindow, calendar, now, times),
              readoutDate: readDate,
              readout: (index) {
                if (index < 0 || index >= buckets.length) return '—';
                final value = values[index];
                final date = readDate(buckets[index].bucketStart);
                return switch (metric) {
                  0 =>
                    '$date ${value == null ? '—' : '${value.toStringAsFixed(1)} kWh'}',
                  1 => '$date ${_cost(value)}',
                  2 => '$date ${value == null ? '—' : '${_cost(value)}/kWh'}',
                  _ => '$date ${value == null ? '—' : '${value.toInt()} 次'}',
                };
              },
            ),
          ],
        ),
      ),
    );
  }

  /// P09 样本明细卡（充入电量、次数、时长、费用覆盖、DC 份额）。
  Widget _facts(legacy.ChargingMetrics totals, expanded.ChargingMetrics? rich) {
    final energyMissing =
        rich != null && rich.sessions > 0 && rich.energyKnownSessions == 0;
    final durationMissing =
        rich != null && rich.sessions > 0 && rich.durationKnownSessions == 0;
    final energy = energyMissing
        ? '—'
        : totals.energyAddedKwh.toStringAsFixed(1);
    final duration = rich == null || durationMissing
        ? '—'
        : '${rich.durationMinTotal}';
    return Padding(
      padding: const EdgeInsets.only(top: MileafSpace.section),
      child: StatisticsTopicFacts(
        facts: [
          StatisticsTopicFact(
            label: '充入电量',
            // CL01：充入电量属 energy 域。
            hue: MileafDataDomain.energy.hue,
            value: energy,
            unit: 'kWh',
            note: rich == null
                ? null
                : '${rich.energyKnownSessions} / ${rich.sessions} 次有记录',
          ),
          StatisticsTopicFact(
            label: '充电次数',
            // CL01：充电次数按 CL01 归 energy。
            hue: MileafDataDomain.energy.hue,
            value: '${totals.sessions}',
            unit: '次',
            note: '已完成',
          ),
          StatisticsTopicFact(
            label: '记录时长',
            // CL01：时长属 dwell 域（与停放/充电时长同一色相）。
            hue: MileafDataDomain.dwell.hue,
            value: duration,
            unit: '分钟',
            note: rich == null
                ? null
                : '${rich.durationKnownSessions} / ${rich.sessions} 次有记录，非等待时间',
          ),
          StatisticsTopicFact(
            label: '费用有记录',
            // CL01：费用覆盖次数属 cost 域。
            hue: MileafDataDomain.cost.hue,
            value: rich == null
                ? '—'
                : '${rich.costKnownSessions} / ${rich.sessions}',
            unit: '次',
          ),
          StatisticsTopicFact(
            label: 'DC 占已知分类',
            // CL01：分类能量占比属 energy 域。
            hue: MileafDataDomain.energy.hue,
            // 已知分类能量为 0 时分母为空：比例未知，不是 0%。
            value: energyMissing || totals.dcEnergyShare == null
                ? '—'
                : (totals.dcEnergyShare! * 100).toStringAsFixed(1),
            unit: '%',
          ),
        ],
      ),
    );
  }

  /// P09 充电方式卡：构成条 + 分类时长三行（CP03 分级写法）。
  Widget _composition(
    legacy.ChargingMetrics totals,
    expanded.ChargingMetrics? rich,
  ) {
    final colors = context.colors;
    final type = context.type;
    final energyMissing =
        rich != null && rich.sessions > 0 && rich.energyKnownSessions == 0;
    final rows = <(String, num?)>[
      ('AC', energyMissing ? null : totals.acEnergyKwh),
      ('DC', energyMissing ? null : totals.dcEnergyKwh),
      if (rich != null) ('未知', energyMissing ? null : rich.unknownEnergyKwh),
    ];
    final durationMissing =
        rich != null && rich.sessions > 0 && rich.durationKnownSessions == 0;
    final large = MileafLayout.largeText(context);
    String durationLine(int? minutes) => durationMissing || minutes == null
        ? '—'
        : copy_durations.duration(Duration(minutes: minutes));
    return Padding(
      padding: const EdgeInsets.only(top: MileafSpace.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: '充电方式'),
          const SizedBox(height: MileafSpace.s8),
          MileafModuleCard(
            hue: MileafDataDomain.energy.hue,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // CL01/CL02：AC / DC / 未知同属 energy，两段取同色相两档。
                MileafCompositionBar(
                  segments: rows,
                  hue: MileafDataDomain.energy.hue,
                ),
                const SizedBox(height: MileafSpace.s12),
                Wrap(
                  spacing: MileafSpace.s16,
                  runSpacing: MileafSpace.s4,
                  children: [
                    for (final (index, (label, value)) in rows.indexed)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (value != null) ...[
                            ColoredBox(
                              color: colors.seriesColor(
                                index,
                                hue: MileafHue.mint,
                              ),
                              child: const SizedBox.square(
                                dimension: MileafSpace.s8,
                              ),
                            ),
                            const SizedBox(width: MileafSpace.s4),
                          ],
                          Flexible(
                            child: Text(
                              value == null
                                  ? '$label —'
                                  : '$label ${value.toStringAsFixed(2)} kWh',
                              style: type.footnote.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: MileafSpace.s8),
                Text(
                  'DC 占已知分类 ${energyMissing || totals.dcEnergyShare == null ? '—' : '${(totals.dcEnergyShare! * 100).toStringAsFixed(1)}%'}',
                  style: type.body.copyWith(color: colors.text),
                ),
              ],
            ),
          ),
          if (rich != null) ...[
            const SizedBox(height: MileafSpace.s8),
            MileafGroupCard(
              hue: MileafDataDomain.dwell.hue,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, row) in [
                    ('AC', durationLine(rich.acDurationMin.round())),
                    ('DC', durationLine(rich.dcDurationMin.round())),
                    ('未知', durationLine(rich.unknownDurationMin.round())),
                  ].indexed) ...[
                    if (index > 0) _hairline(),
                    // D-AP07-05 同款页面级处理：大字时数值走第二行，
                    // 分组行的行尾值不支持换行（组件冻结，不改）。
                    MileafGroupRow(
                      title: row.$1,
                      meta: large ? row.$2 : null,
                      value: large ? null : row.$2,
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: MileafSpace.s4),
              child: Text(
                durationMissing ? '分类记录时长缺失' : '记录时长不是等待时间。',
                style: type.footnote.copyWith(color: colors.textMuted),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// R24：发丝线只画在行与行之间，从卡内文字起始处到卡片右缘。
  Widget _hairline() => Container(
    height: 0,
    margin: const EdgeInsets.only(left: MileafSpace.cardPad),
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(
          color: context.colors.line,
          width: MileafStroke.hairline,
        ),
      ),
    ),
  );

  /// P09 充电地点：地点行 + 分类下钻行（对照表：查看 AC 充电等）。
  Widget _locationSection() {
    final colors = context.colors;
    final type = context.type;
    return Padding(
      padding: const EdgeInsets.only(top: MileafSpace.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: '充电地点'),
          if (locationsLoading)
            const Padding(
              padding: EdgeInsets.only(top: MileafSpace.s8),
              child: MileafProgressLine(),
            ),
          if (locationsError != null)
            Padding(
              padding: const EdgeInsets.only(top: MileafSpace.s8),
              child: InlineBanner(
                message: locationsError!,
                tone: BannerTone.error,
                actionLabel: '重试',
                onAction: () => loadLocations(force: true),
              ),
            ),
          const SizedBox(height: MileafSpace.s8),
          if (locations.isEmpty && !locationsLoading && locationsError == null)
            Text(
              copy_msg.emptyMessage('地点账目'),
              style: type.body.copyWith(color: colors.textSecondary),
            ),
          if (locations.isNotEmpty)
            MileafGroupCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, place) in locations.indexed) ...[
                    if (index > 0) _hairline(),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: MileafSpace.cardPad,
                      ),
                      child: MileafDataRow(
                        title: place.location.displayName ?? '未知地点',
                        meta:
                            '${place.sessions} 次，'
                            '${place.energyKnownSessions == 0 && place.sessions > 0 ? '—' : '${place.energyAddedKwh.toStringAsFixed(1)} kWh'}，'
                            '其中 ${place.costKnownSessions} 次有费用',
                        showChevron: true,
                        onTap: () => openRecords(place: place),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (locationCursor != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: MileafSpace.s8),
                child: TextButton(
                  onPressed: locationsLoading
                      ? null
                      : () => loadLocations(more: true),
                  child: const Text('加载更多地点'),
                ),
              ),
            ),
          const SizedBox(height: MileafSpace.s8),
          Wrap(
            spacing: MileafSpace.s8,
            runSpacing: MileafSpace.s8,
            children: [
              for (final entry in const {
                'ac': '查看 AC 充电',
                'dc': '查看 DC 充电',
                'unknown': '查看未知类型',
              }.entries)
                StatusChip(
                  label: entry.value,
                  onTap: () => openRecords(type: entry.key),
                ),
              StatusChip(label: '查看这段时间的充电', onTap: () => openRecords()),
            ],
          ),
        ],
      ),
    );
  }

  /// R30.2 页尾「关于这些数据」：口径、记录与缺失、时间、技术详情。
  Widget _dataNotes(expanded.ChargingStats? rich) {
    final calendar = scope.workspace.calendar!;
    final records = StringBuffer();
    if (rich != null) {
      records.write(
        '入电配对费用 ${scope.currency.amountValue(rich.totals.unitCostAdded.numeratorCost)} / '
        '${rich.totals.unitCostAdded.denominatorKwh} kWh；'
        '网侧配对费用 ${scope.currency.amountValue(rich.totals.unitCostGrid.numeratorCost)} / '
        '${rich.totals.unitCostGrid.denominatorKwh} kWh。'
        '均价和总计直接来自服务端，不平均桶比率'
        '${scope.currency.amountNote == null ? '' : '；${scope.currency.amountNote}'}。',
      );
    }
    final checked = checkedAt == null
        ? null
        : copy_dates.formatPrecise(calendar.local(checkedAt!));
    return MileafDataNotes(
      groups: [
        const MileafDataNoteGroup(
          category: DataNoteCategory.caliber,
          note:
              '仅已结束的充电按结束时间归期；充电列表按开始日，'
              '跨夜记录的日期可能不同。',
        ),
        MileafDataNoteGroup(
          category: DataNoteCategory.records,
          note: records.isEmpty ? '账本快照暂缺。' : records.toString(),
        ),
        if (checked != null)
          MileafDataNoteGroup(
            category: DataNoteCategory.time,
            note: '查询校验时间 $checked，不是车辆采样时间。',
          ),
        MileafDataNoteGroup(
          category: DataNoteCategory.technical,
          copyable: true,
          note:
              'time_basis ended_at，from ${displayWindow.from.toIso8601String()}，'
              'to ${displayWindow.to.toIso8601String()}，tz ${calendar.identifier}。',
        ),
      ],
    );
  }
}
