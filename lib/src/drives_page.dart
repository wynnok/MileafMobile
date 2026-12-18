import 'number_format.dart';
import 'api.dart';
import 'reading_scope.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'copy/dates.dart' as copy;
import 'copy/messages.dart' as messages;
import 'copy/records.dart' as records;
import 'copy/state_feedback.dart' as feedback;
import 'design/components/components.dart';
import 'design/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'driving_statistics_contract.g.dart' as stats;
import 'drives_contract.g.dart' as dto;
import 'workspace.dart';
import 'statistics_period.dart';

/// A server cursor that never advances would page forever; the list keeps what
/// it already read and says so instead of blaming the contract version.
const _cursorStalled = '没能加载更多行程，已保留当前列表';

class DrivesPage extends StatefulWidget {
  const DrivesPage({
    super.key,
    required this.workspace,
    this.onRecord,
    this.initialWindow,
    this.sourceMetric,
    this.topBar,
  });
  final VehicleWorkspace workspace;
  final StatisticsWindow? initialWindow;
  final String? sourceMetric;
  final void Function(int id)? onRecord;
  final Widget? topBar;
  @override
  State<DrivesPage> createState() => _DrivesPageState();
}

class _DrivesPageState extends State<DrivesPage>
    with WidgetsBindingObserver, ReadingLifecycle<DrivesPage> {
  List<dto.Drive> items = [];
  String? error, pageError, cursor;
  bool loading = false, paging = false, loaded = false;
  int sequence = 0, revision = 0;
  StatisticsSelection selection = const StatisticsSelection.records();
  StatisticsWindow? selectedDay;
  int statsSequence = 0, chartDay = 0;
  bool chartDayTouched = false;
  stats.DrivingStats? driving;
  String? statsError;
  bool statsLoading = false;
  Map<String, String> statsQuery = {}, statsSnapshot = {};
  DateTime? statsCheckedAt;
  Map<String, String> query = const {};

  /// Reading range of the records on screen. The open end (`to`) follows the
  /// clock, so continuity is keyed on the start and page size instead.
  ({String from, String limit})? listRange;
  int loadedPages = 0;
  CachedResult? result;

  /// Set when a revalidation was cut short because the page stopped being
  /// visible. The records already on screen stay untouched, and the whole
  /// range is checked again on the next visible frame instead of being
  /// reported as refreshed.
  bool revalidatePending = false;
  VehicleWorkspace get workspace => widget.workspace;
  ({String from, String limit}) get _range =>
      (from: query['from'] ?? '', limit: query['limit'] ?? '');

  @override
  void initState() {
    super.initState();
    revision = workspace.revision;
    WidgetsBinding.instance.addObserver(this);
    resetQuery();
    load();
    loadStats();
  }

  @override
  void didUpdateWidget(covariant DrivesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A revision the owner cannot see (hidden tab, or a detail route on top)
    // stays unhandled here: the visible frame re-reads it with the current
    // calendar instead of fetching behind the detail.
    if (readingWasVisible && revision != workspace.revision) {
      revision = workspace.revision;
      resetQuery();
      load(clear: true);
      loadStats(clear: true);
    }
  }

  @override
  void dispose() {
    sequence++;
    statsSequence++;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (readingVisible && state == AppLifecycleState.resumed) foreground();
  }

  @override
  Future<void> resumeReading() => foreground();

  Future<void> foreground() async {
    final changed = await workspace.foreground();
    // The owner may have hidden the page or opened a detail while the calendar
    // was read; then this pass must not start reads behind them.
    if (!mounted || !readingPresent) return;
    if (widget.initialWindow != null && revision != workspace.revision) return;
    final stale = changed || revision != workspace.revision;
    revision = workspace.revision;
    if (stale) {
      revalidatePending = false;
      if (selection.period != StatisticsPeriod.custom) selectedDay = null;
      resetQuery();
      await _revalidate();
      return;
    }
    if (revalidatePending) {
      // A read that was cut short by hiding still owes the whole read range;
      // the snapshot on screen was never replaced by a partial one.
      revalidatePending = false;
      await _revalidate();
      return;
    }
    final owner = workspace.session.current;
    final cached = owner == null
        ? null
        : workspace.cache.peek(
            owner,
            'vehicles/${workspace.selectedId}/drives',
            query,
          );
    if (cached?.validUntil.isAfter(workspace.session.now()) ?? false) {
      final statsCached = owner == null
          ? null
          : workspace.cache.peek(
              owner,
              'vehicles/${workspace.selectedId}/stats',
              statsQuery,
            );
      if (!(statsCached?.validUntil.isAfter(workspace.session.now()) ??
          false)) {
        await loadStats();
      }
      return;
    }
    // The snapshot outlived its TTL: recompute the window, then either start a
    // new reading context or revalidate the range the owner already read.
    resetQuery(keepChartPoint: true);
    await _revalidate();
  }

  Future<void> _revalidate() async {
    if (listRange != _range) {
      await Future.wait([load(clear: true), loadStats(clear: true)]);
      return;
    }
    await Future.wait([load(preservePages: true), loadStats()]);
  }

  /// Rebuilds both queries from the current calendar, range and day filter.
  /// A return to the same range keeps the rhythm point the owner picked.
  void resetQuery({bool keepChartPoint = false}) {
    final touched = chartDayTouched;
    final previousRange = query.isEmpty ? null : _range;
    final clock = workspace.calendar!;
    final now = workspace.session.now();
    final window = widget.initialWindow ?? selection.recordsWindow(clock, now);
    final from = window.from, to = window.to;
    if (statsQuery['tz'] != clock.identifier) selectedDay = null;
    statsQuery = window.query('driving', clock);
    if (selectedDay != null &&
        (selectedDay!.from.isBefore(from) || !selectedDay!.from.isBefore(to))) {
      selectedDay = null;
    }
    query = _listQuery(selectedDay ?? window);
    chartDayTouched = keepChartPoint && previousRange == _range
        ? touched
        : false;
  }

  Future<void> loadStats({bool force = false, bool clear = false}) async {
    if (widget.initialWindow != null) return;
    final owner = workspace.session.current, id = workspace.selectedId;
    final calendar = workspace.calendar;
    if (owner == null || id == null || calendar == null) return;
    final requested = Map<String, String>.of(statsQuery);
    final attempt = ++statsSequence;
    bool current() =>
        mounted &&
        attempt == statsSequence &&
        workspace.session.isCurrent(owner) &&
        workspace.selectedId == id &&
        workspace.calendar?.identifier == calendar.identifier &&
        statsQuery['from'] == requested['from'] &&
        statsQuery['to'] == requested['to'];
    final from = DateTime.parse(requested['from']!),
        to = DateTime.parse(requested['to']!);
    setState(() {
      statsLoading = true;
      statsError = null;
      if (clear ||
          (statsSnapshot.isNotEmpty &&
              (statsSnapshot['from'] != requested['from'] ||
                  statsSnapshot['tz'] != requested['tz']))) {
        driving = null;
        statsSnapshot = {};
        chartDay = 0;
      }
    });
    if (!to.isAfter(from) || to.difference(from) > const Duration(days: 730)) {
      if (current()) {
        setState(() {
          driving = null;
          statsLoading = false;
          statsError = !to.isAfter(from) ? null : '统计最长支持 730 天，行程列表不受影响';
        });
      }
      return;
    }
    try {
      final value = await workspace.cache.get(
        owner,
        'vehicles/$id/stats',
        query: requested,
        force: force,
      );
      final decoded = stats.DrivingStats.fromJson(value.body);
      if (current()) {
        setState(() {
          driving = decoded;
          statsSnapshot = StatisticsWindow(
            from,
            to,
            'day',
          ).effective(value.body).query('driving', calendar);
          statsCheckedAt = value.checkedAt;
          chartDay = chartDay.clamp(
            0,
            decoded.buckets.isEmpty ? 0 : decoded.buckets.length - 1,
          );
        });
      }
    } catch (e) {
      if (current()) {
        // MG09 三要素：现状句（原因）留在正文，缓存统计的时间要素走
        // statusLine「数据截至 HH:mm」（state_feedback 共享构造），不再把
        // 时间拼进原因句；动作沿下方状态条的「重试行程统计」。
        setState(
          () => statsError = e is FormatException
              ? messages.versionIncompatibleMessage()
              : e is ApiFailure
              ? e.message
              : messages.readFailedMessage('行程统计'),
        );
      }
    } finally {
      if (current()) setState(() => statsLoading = false);
    }
  }

  /// Loads the first page, appends one more cursor page, or — with
  /// [preservePages] — revalidates the whole range the owner already read.
  /// The swap happens once at the end, so a failed revalidation keeps the
  /// visible snapshot and its range instead of truncating it.
  Future<void> load({
    bool force = false,
    bool more = false,
    bool clear = false,
    bool preservePages = false,
  }) async {
    if (more && (loading || paging || cursor == null)) return;
    if (!DateTime.parse(query['from']!)
        .isBefore(DateTime.parse(query['to']!))) {
      sequence++;
      setState(() {
        items = [];
        loaded = false;
        cursor = null;
        loading = false;
        paging = false;
        loadedPages = 0;
        listRange = null;
        error = '当前日期范围尚无可查询时段，请选择历史日期或稍后刷新';
      });
      return;
    }
    final session = workspace.session.current;
    final id = workspace.selectedId;
    if (session == null || id == null) return;
    final attempt = more ? sequence : ++sequence;
    final range = _range;
    // One fixed query snapshot per read. A page that arrives late must never
    // append its cursor to conditions the owner changed in the meantime.
    final requested = Map<String, String>.of(query);
    final startCursor = more ? cursor : null;
    final targetPages = preservePages ? (loadedPages < 1 ? 1 : loadedPages) : 1;
    setState(() {
      if (more) {
        paging = true;
        pageError = null;
      } else {
        loading = true;
        paging = false;
        error = null;
        pageError = null;
        // A cursor belongs to one range; a same-range refresh may keep it so a
        // failed attempt cannot strand the records already on screen.
        if (clear || listRange != range) cursor = null;
        if (clear) {
          items = [];
          loaded = false;
          loadedPages = 0;
          listRange = null;
          result = null;
        }
      }
    });
    bool current() =>
        mounted &&
        attempt == sequence &&
        workspace.session.isCurrent(session) &&
        workspace.selectedId == id;
    // A read still belongs to this page only while its own query is unchanged.
    bool owned() => current() && mapEquals(query, requested);
    try {
      final page = <dto.Drive>[];
      final visited = <String?>{};
      String? following = startCursor;
      CachedResult? value;
      var fetched = 0;
      var stalled = false;
      var interrupted = false;
      do {
        if (!visited.add(following)) {
          stalled = true;
          break;
        }
        value = await workspace.cache.get(
          session,
          'vehicles/$id/drives',
          query: {...requested, 'cursor': ?following},
          force: force,
        );
        // The request already in flight may finish; the next one may not be
        // started from a page the owner can no longer see.
        if (!owned()) return;
        if (!readingPresent) {
          interrupted = true;
          break;
        }
        final decoded = dto.DrivePage.fromJson(value.body);
        page.addAll(decoded.items);
        following = decoded.nextCursor;
        fetched++;
      } while (fetched < targetPages && following != null);
      if (!current()) return;
      if (interrupted) {
        // Keep the pages, their cursor and their range exactly as they were;
        // the abandoned read is retried when the page is visible again.
        if (!more) revalidatePending = true;
        return;
      }
      if (stalled) {
        // A cursor that stops advancing cannot rebuild the range the owner
        // read. Keep the pages on screen and name the real cause instead of
        // blaming the contract version (Spec #22: 失效旧查询游标，失败保留
        // 当前快照). The ledger reports the same condition the same way.
        setState(
          () => more ? pageError = _cursorStalled : error = _cursorStalled,
        );
        return;
      }
      setState(() {
        final seen = <int>{};
        items = [
          ...(more ? items : <dto.Drive>[]),
          ...page,
        ].where((item) => seen.add(item.id)).toList();
        cursor = following;
        if (more && cursor != null && cursor == startCursor) {
          pageError = _cursorStalled;
        }
        loadedPages = more ? loadedPages + fetched : fetched;
        listRange = range;
        loaded = true;
        result = value;
        if (!more) revalidatePending = false;
      });
    } catch (e) {
      if (!current()) return;
      setState(() {
        // CP07：分页失败与「失败有旧数据」都来自共享构造函数，页面不拼句子。
        final clock = workspace.calendar!.local(workspace.session.now());
        final message = more
            ? messages.paginationFailedMessage('行程')
            : result != null
            ? messages.staleMessage(
                workspace.calendar!.local(result!.checkedAt),
                clock,
              )
            : e is FormatException
            ? messages.versionIncompatibleMessage()
            : e is ApiFailure
            ? e.message
            : messages.readFailedMessage('行程');
        if (more) {
          pageError = message;
        } else {
          error = message;
          revalidatePending = false;
        }
      });
      if (e is BusinessFailure && e.status == 404) {
        await workspace.session.loadVehicles();
      }
    } finally {
      if (current()) {
        setState(() {
          if (more) {
            paging = false;
          } else {
            loading = false;
          }
        });
      }
    }
  }

  /// Manual retry of a failed read. A failed extra page keeps its own cursor;
  /// a failed revalidation keeps the range and pages already read instead of
  /// collapsing the list back to the first page (Spec #22: 失败保留当前快照
  /// 并提供重试). The ledger retries the same way.
  Future<void> retryLoad() async {
    if (pageError != null) {
      await load(more: true, force: true);
      return;
    }
    await load(force: true, preservePages: listRange == _range);
  }

  Future<void> chooseDates(StatisticsSelection value) async {
    selection = value;
    selectedDay = null;
    resetQuery();
    await Future.wait([load(clear: true), loadStats(clear: true)]);
  }

  Map<String, String> _listQuery(StatisticsWindow window) => {
    'from': window.from.toIso8601String(),
    'to': window.to.toIso8601String(),
    'limit': '20',
  };

  void filterDay(StatisticsWindow? day) {
    selectedDay = day;
    query = _listQuery(day ?? _statsWindow!);
    load(clear: true);
  }

  String number(num? value, String unit, {int decimals = 0}) =>
      value == null ? '—' : '${grouped(value, decimals: decimals)} $unit';
  String date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  String timeRange(Map<String, String> range) {
    if (range.isEmpty) return '';
    final calendar = workspace.calendar!;
    return '${calendar.local(DateTime.parse(range['from']!)).toString().split('.').first} 至 ${calendar.local(DateTime.parse(range['to']!)).toString().split('.').first}';
  }

  String compactRange(Map<String, String> range) {
    if (range.isEmpty) return '';
    final calendar = workspace.calendar!;
    String md(DateTime t) {
      final d = calendar.local(t);
      final from = calendar.local(DateTime.parse(range['from']!));
      final to = calendar.local(DateTime.parse(range['to']!));
      final year = from.year != to.year ? '${d.year}/' : '';
      return '$year${d.month}/${d.day}';
    }

    return '${md(DateTime.parse(range['from']!))}—${md(DateTime.parse(range['to']!))}';
  }

  String _recordTime(dto.Drive drive) {
    final calendar = workspace.calendar!;
    final start = calendar.local(drive.startedAt);
    String hm(DateTime t) =>
        '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
    final end = drive.endedAt;
    if (end == null) return hm(start);
    final localEnd = calendar.local(end);
    final endDate = date(start) == date(localEnd) ? '' : '${date(localEnd)} ';
    return '${hm(start)}–$endDate${hm(localEnd)}';
  }

  String? _distance(dto.Drive d) =>
      d.distanceKm == null ? null : grouped(d.distanceKm!, decimals: 1);

  void _refresh() {
    resetQuery();
    load(force: true);
    loadStats(force: true);
  }

  Widget _recordHeader(StatisticsWindow window) {
    final calendar = workspace.calendar!;
    final now = workspace.session.now();
    final label = records.recordPeriod(
      widget.sourceMetric,
      window.range(calendar, now)!.text,
      byEnd: false,
    );
    return Text(label, semanticsLabel: copy.readRangeLabel(label));
  }

  Widget _periodRow() => StatisticsPeriodControls(
    selection: selection,
    calendar: workspace.calendar!,
    now: workspace.session.now(),
    editor: readingEditor,
    records: true,
    showRange: false,
    onChanged: chooseDates,
    trailing: MileafIconButton(
      icon: MileafIconName.refresh,
      tooltip: '刷新行程',
      fill: MileafIconButtonFill.surface,
      onPressed: loading ? null : _refresh,
    ),
  );
  String get _periodName => selection.label;

  StatisticsWindow? get _statsWindow {
    final snapshot = statsSnapshot.isEmpty ? statsQuery : statsSnapshot;
    if (snapshot.isEmpty) return null;
    return StatisticsWindow(
      DateTime.parse(snapshot['from']!),
      DateTime.parse(snapshot['to']!),
      'day',
    );
  }

  PeriodRange? get _periodRange =>
      _statsWindow?.range(workspace.calendar!, workspace.session.now());

  Widget _summarySkeleton() => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SkeletonBlock(width: 220, height: 56),
      SizedBox(height: MileafSpace.s8),
      SkeletonBlock(width: 250, height: 12),
    ],
  );

  /// 电光瓷 V08：期间徽章/区间 → 大号里程 → 发丝线 →
  /// 三列（行程 / 估算耗电 / 电耗）。节奏图按用户裁定 B 移到记录之后。
  Widget _summary(stats.DrivingStats? s, {required bool loadingFirst}) {
    if (s == null && loadingFirst) return _summarySkeleton();
    final totals = s?.totals;
    final distance = totals == null
        ? null
        : grouped(totals.distanceKm, decimals: 1);
    final journey = MileafDataDomain.journey.hue;
    final columns = [
      MetricColumn(
        inlineWhenLarge: true,
        label: '行程',
        value: totals == null ? null : '${totals.drives}',
        unit: totals == null ? null : '趟',
      ),
      MetricColumn(
        inlineWhenLarge: true,
        label: '估算耗电',
        value: totals?.energyKwh == null
            ? null
            : grouped(totals!.energyKwh!, decimals: 2),
        unit: totals == null ? null : 'kWh',
      ),
      MetricColumn(
        inlineWhenLarge: true,
        label: '电耗',
        value: totals?.consumptionWhKmNet == null
            ? null
            : grouped(totals!.consumptionWhKmNet!, decimals: 0),
        unit: totals == null ? null : 'Wh/km',
      ),
    ];
    return MileafModuleCard.focused(
      hue: totals == null ? null : journey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MileafPeriodHeader(
            label: _periodName,
            range: _periodRange,
            leading: const MileafIcon(
              MileafIconName.route,
              size: MileafIconMetrics.cardIcon,
            ),
          ),
          const SizedBox(height: MileafSpace.s12),
          Semantics(
            container: true,
            label:
                '$_periodName ${distance ?? '—'} 公里，'
                '${totals?.drives ?? '—'} 趟，'
                '估算耗电 ${number(totals?.energyKwh, 'kWh', decimals: 2)}，'
                '电耗 ${number(totals?.consumptionWhKmNet, 'Wh/km')}',
            excludeSemantics: true,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: MetricBlock(
                value: distance,
                unit: 'km',
                scale: MetricValueScale.display,
                hue: journey,
              ),
            ),
          ),
          const SizedBox(height: MileafSpace.s12),
          Builder(
            builder: (context) => Container(
              height: MileafStroke.painted,
              color: context.colors.lineStrong,
            ),
          ),
          const SizedBox(height: MileafSpace.s12),
          _metrics(columns),
        ],
      ),
    );
  }

  // 三列按实际数字和单位量宽；空间不足时先退两列，再单列。
  Widget _metrics(List<MetricColumn> columns) => LayoutBuilder(
    builder: (context, box) {
      final type = context.type;
      final large = MileafLayout.largeText(context);
      const gap = MileafSpace.s8;
      final cell = (box.maxWidth - 4 * gap - 2 * MileafStroke.painted) / 3;
      final widths = <double>[];
      for (final column in columns) {
        final width = _width(
          context,
          TextSpan(
            text: column.value ?? '—',
            style: column.value == null ? type.metricMd : type.metricSm,
            children: [
              if (column.unit != null)
                TextSpan(text: ' ${column.unit}', style: type.caption),
            ],
          ),
        );
        final label = _width(
          context,
          TextSpan(text: column.label, style: type.footnote),
        );
        widths.add((width > label ? width : label).ceilToDouble());
      }
      if (widths.any((w) => w > box.maxWidth)) {
        return MetricGrid(
          columns: 1,
          children: [
            for (final (i, column) in columns.indexed)
              if (widths[i] > box.maxWidth)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: widths[i], child: column),
                )
              else
                column,
          ],
        );
      }
      if (large ||
          (MediaQuery.sizeOf(context).width >= MileafBreakpoints.wide &&
              widths.every((w) => w <= cell))) {
        return MetricStrip(spacing: gap, children: columns);
      }
      final available = box.maxWidth - gap;
      if (widths.first + widths[1] > available) {
        return MetricGrid(columns: 1, spacing: gap, children: columns);
      }
      final left = (available / 2).clamp(widths.first, available - widths[1]);
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          SizedBox(width: left, child: columns.first),
          SizedBox(width: available - left, child: columns[1]),
          SizedBox(width: box.maxWidth, child: columns.last),
        ],
      );
    },
  );

  double _width(BuildContext context, TextSpan span) {
    final painter = TextPainter(
      text: span,
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// P02 节奏图：用户裁定 B（交付手册 §6 第 5 步）——节奏图移到记录之后，
  /// 不再挤占首屏的记录空间；它仍是独立模块卡，读数行保持 R29 紧凑形态。
  Widget _rhythmSection(stats.DrivingStats? s) {
    final chart = _rhythm(s);
    if (chart == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: MileafSpace.section),
      child: MileafModuleCard(
        hue: MileafDataDomain.journey.hue,
        padding: const EdgeInsets.all(MileafSpace.cardPad),
        child: chart,
      ),
    );
  }

  Widget? _rhythm(stats.DrivingStats? s) {
    final colors = context.colors;
    final type = context.type;
    if (s == null) {
      if (!statsLoading) return null;
      return const SkeletonBlock(width: double.infinity, height: 132);
    }
    final buckets = s.buckets;
    final active = buckets.any((b) => b.distanceKm > 0 || b.drives > 0);
    if (!active) {
      return Text(
        '这段时间没有行程',
        style: type.body.copyWith(color: colors.textSecondary),
      );
    }
    final lastActive = buckets.lastIndexWhere(
      (b) => b.distanceKm > 0 || b.drives > 0,
    );
    final selected = chartDayTouched
        ? chartDay.clamp(0, buckets.length - 1)
        : (lastActive < 0 ? buckets.length - 1 : lastActive);
    // AP05 的图表以本地墙钟格式化日期；bucket_start 是 UTC 瞬时，先换墙钟，
    // 否则读数头与 X 轴会比站点日历早一天。
    final wall = [
      for (final b in buckets) workspace.calendar!.local(b.bucketStart),
    ];
    final day = buckets[selected].drives > 0
        ? recordWindow(
            _statsWindow,
            workspace.calendar!,
            buckets[selected].bucketStart,
          )
        : null;
    return TimeSeriesChart(
      title: '每日里程',
      unit: 'km',
      // CL12/CL15：图表绘图区与图例取 journey.solid；参照系列仍走中性。
      hue: MileafDataDomain.journey.hue,
      times: wall,
      series: [
        ChartSeries(
          label: '每日里程',
          values: [for (final b in buckets) b.distanceKm],
          style: ChartSeriesStyle.bars,
        ),
      ],
      semanticsLabel: '每日里程图表',
      selectedIndex: selected,
      onSelected: (index) => setState(() {
        chartDay = index;
        chartDayTouched = true;
      }),
      height: MileafLayout.rootChartHeight(context),
      // R29 紧凑读数行：一行内日期、数值（body 600）与行尾下钻。
      compactReadout: true,
      readout: (index) {
        if (index < 0 || index >= buckets.length) return '—';
        final day = copy.formatDay(
          wall[index],
          workspace.calendar!.local(workspace.session.now()),
        );
        return '$day，${number(buckets[index].distanceKm, 'km', decimals: 1)}';
      },
      onActivateSelected: day == null ? null : () => filterDay(day),
      activationLabel: '查看当天',
    );
  }

  /// Prism P04 记录行：32 路线徽章 + 起讫时刻 + 右侧里程/下钻；路线用圆点
  /// 与竖线组织起终点；发丝线后三列（时长 / 电耗 / 估算耗电）。整行可点。
  Widget _routeRow(dto.Drive d) {
    final colors = context.colors;
    final distance = _distance(d);
    final duration = d.durationMin?.toString();
    final net = d.consumptionWhKm == null
        ? null
        : grouped(d.consumptionWhKm!, decimals: 0);
    final energy = d.energyKwh == null
        ? null
        : grouped(d.energyKwh!, decimals: 2);
    return InkWell(
      key: ValueKey('drive-${d.id}'),
      onTap: () => widget.onRecord?.call(d.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: MileafSpace.cardPad,
          vertical: MileafSpace.row14,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _routeHeader(d, distance),
            const SizedBox(height: MileafSpace.s8),
            _routeTimeline(d),
            const SizedBox(height: MileafSpace.s12),
            Container(height: MileafStroke.painted, color: colors.line),
            const SizedBox(height: MileafSpace.s12),
            _metrics([
              MetricColumn(
                label: '时长',
                value: duration,
                unit: duration == null ? null : '分钟',
              ),
              MetricColumn(
                label: '电耗',
                value: net,
                hue: MileafDataDomain.efficiency.hue,
                unit: net == null ? null : 'Wh/km',
              ),
              MetricColumn(
                label: '估算耗电',
                value: energy,
                unit: energy == null ? null : 'kWh',
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _routeHeader(dto.Drive drive, String? distance) => LayoutBuilder(
    builder: (context, box) {
      final colors = context.colors;
      final type = context.type;
      final journey = MileafDataDomain.journey.hue;
      final time = _recordTime(drive);
      final reading = TextSpan(
        text: distance,
        style: type.title2.copyWith(color: journey.strong(colors)),
        children: [
          TextSpan(
            text: ' km',
            style: type.footnote.copyWith(color: colors.textMuted),
          ),
        ],
      );
      final kmWidth = distance == null ? 0.0 : _width(context, reading);
      const fixed =
          MileafSpace.iconBase +
          MileafSpace.s8 +
          MileafSpace.s4 +
          MileafIconMetrics.inline;
      final timeWidth = _width(
        context,
        TextSpan(text: time, style: type.headline),
      );
      final inline =
          distance != null &&
          !MileafLayout.largeText(context) &&
          drive.endedAt != null &&
          fixed + timeWidth + MileafSpace.s8 + kmWidth <= box.maxWidth;
      final reference = inline ? type.title2 : type.headline;
      final km = Text.rich(reading, maxLines: 1);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MileafOptics.onFirstLine(
                context,
                style: reference,
                height: MileafSpace.iconBase,
                child: MileafIconBadge(MileafIconName.route, hue: journey),
              ),
              const SizedBox(width: MileafSpace.s8),
              Expanded(
                child: MileafOptics.down(
                  MileafOptics.baselineShift(
                    context,
                    style: type.headline,
                    reference: reference,
                  ),
                  Wrap(
                    spacing: MileafSpace.s8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(time, style: type.headline),
                      if (drive.endedAt == null)
                        Text(
                          '进行中',
                          style: type.footnote.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (inline) ...[const SizedBox(width: MileafSpace.s8), km],
              const SizedBox(width: MileafSpace.s4),
              MileafOptics.onFirstLine(
                context,
                style: reference,
                height: MileafIconMetrics.inline,
                child: MileafIcon(
                  MileafIconName.chevron,
                  size: MileafIconMetrics.inline,
                  color: colors.textMuted,
                ),
              ),
            ],
          ),
          if (!inline && distance != null) ...[
            const SizedBox(height: MileafSpace.s4),
            if (kmWidth > box.maxWidth)
              SingleChildScrollView(scrollDirection: Axis.horizontal, child: km)
            else
              km,
          ],
        ],
      );
    },
  );

  // 标记对齐地址首行，虚线随起点文字增高，终点不截断。
  Widget _routeTimeline(dto.Drive d) {
    final colors = context.colors;
    final style = context.type.subheadline.copyWith(color: colors.text);
    final center =
        MileafOptics.lineHeight(style, MediaQuery.textScalerOf(context)) / 2;
    final ink = MileafDataDomain.journey.hue.solid(colors);
    const radius = MileafSpace.s4;
    Widget address(String label, {required bool start}) => Stack(
      clipBehavior: Clip.none,
      children: [
        if (start)
          Positioned(
            left: 0,
            width: MileafSpace.s16,
            top: center + radius + MileafSpace.s4,
            bottom: radius + MileafSpace.s4 - center,
            child: CustomPaint(
              painter: _RouteConnectorPainter(color: colors.textMuted),
            ),
          ),
        Positioned(
          left: radius,
          top: center - radius,
          child: Container(
            width: MileafSpace.s8,
            height: MileafSpace.s8,
            decoration: BoxDecoration(
              shape: start ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: start
                  ? null
                  : BorderRadius.circular(MileafSpace.inline2),
              color: start ? null : ink,
              border: start
                  ? Border.all(
                      color: ink,
                      width: MileafSpace.inline2,
                      strokeAlign: BorderSide.strokeAlignCenter,
                    )
                  : null,
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(
            left: MileafSpace.s24,
            bottom: start ? MileafSpace.s4 : 0,
          ),
          child: Text(label, style: style),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        address(place(d.start.displayName), start: true),
        address(place(d.end.displayName), start: false),
      ],
    );
  }

  String get _emptyListLabel =>
      selectedDay != null ? '所选日期没有行程' : messages.emptyMessage('行程');

  /// 按起始日期分组，同日的每趟行程保留独立触控面。
  Widget _recentSection() {
    if (!loaded && items.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;
    final type = context.type;
    if (items.isEmpty) {
      // MG09 空态分档：无筛选即 noData 档，现状句走 state_feedback 共享构造，
      // 下一步动作给 compact 文字动作槽；带日期筛选时空态的动作就是上方
      // 已有的「返回完整区间」，不另造第二个入口。
      if (selectedDay == null) {
        final empty = feedback.emptyStateCopy(
          feedback.EmptyStateTier.noData,
          object: '行程',
        );
        return StateView(
          kind: StateViewKind.empty,
          compact: true,
          title: empty.status,
          textActionLabel: empty.action,
          onTextAction: _refresh,
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: MileafSpace.s16),
        child: Text(
          _emptyListLabel,
          style: type.body.copyWith(color: colors.textSecondary),
        ),
      );
    }
    final today = workspace.calendar!.local(workspace.session.now());
    final groups = <String, List<dto.Drive>>{};
    for (final drive in items) {
      groups
          .putIfAbsent(
            copy.formatDayGroup(
              workspace.calendar!.local(drive.startedAt),
              today,
            ),
            () => [],
          )
          .add(drive);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.section),
            child: Semantics(
              header: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: MileafSpace.s4),
                child: Text(
                  entry.key,
                  style: type.headline.copyWith(color: colors.text),
                ),
              ),
            ),
          ),
          const SizedBox(height: MileafSpace.s8),
          for (final (index, drive) in entry.value.indexed) ...[
            if (index > 0) const SizedBox(height: MileafSpace.s12),
            MileafGroupCard(child: _routeRow(drive)),
          ],
        ],
      ],
    );
  }

  /// R30.2 页尾「关于这些数据」：时间与时区、记录与缺失、来源与生成时间。
  Widget _notes() => Padding(
    padding: const EdgeInsets.only(top: MileafSpace.section),
    child: MileafDataNotes(
      groups: [
        MileafDataNoteGroup(
          category: DataNoteCategory.time,
          note: '统计时区 ${workspace.calendar!.identifier}。',
        ),
        if (statsSnapshot.isNotEmpty)
          MileafDataNoteGroup(
            category: DataNoteCategory.records,
            note: '统计范围 ${timeRange(statsSnapshot)}。',
          ),
        if (result != null)
          MileafDataNoteGroup(
            category: DataNoteCategory.source,
            copyable: true,
            note:
                '数据生成时间 '
                '${copy.formatPrecise(workspace.calendar!.local(result!.checkedAt))}',
          ),
      ],
    ),
  );

  String place(String? value) =>
      value == null || value.trim().isEmpty ? '未知地点' : value;

  @override
  Widget build(BuildContext context) {
    final inset = MileafLayout.pageInset(context);
    final colors = context.colors;
    final type = context.type;
    final content = RefreshIndicator(
      onRefresh: () {
        resetQuery();
        return Future.wait([load(force: true), loadStats(force: true)]);
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification is ScrollUpdateNotification &&
              notification.metrics.axis == Axis.vertical &&
              notification.dragDetails != null &&
              (notification.scrollDelta ?? 0) > 0 &&
              notification.metrics.extentAfter < 120 &&
              cursor != null &&
              pageError == null &&
              !paging) {
            load(more: true);
          }
          return false;
        },
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (widget.topBar == null && widget.initialWindow == null)
              SizedBox(height: MileafLayout.rootTopClearance(context)),
            MileafContent(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  inset,
                  MileafSpace.s8,
                  inset,
                  MileafLayout.rootNavigationClearance(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.initialWindow case final window?)
                      _recordHeader(window)
                    else
                      _periodRow(),
                    if (workspace.calendar!.fallback)
                      Padding(
                        padding: const EdgeInsets.only(top: MileafSpace.s8),
                        child: Text(
                          messages.timezoneUnreadableMessage(),
                          style: type.footnote.copyWith(color: colors.text),
                        ),
                      ),
                    if (loading || statsLoading) ...[
                      const MileafProgressLine(),
                      Text(
                        loaded ? '正在更新' : messages.loadingMessage('行程'),
                        style: type.footnote.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                    if (error != null)
                      InlineBanner(
                        message: error!,
                        tone: BannerTone.error,
                        actionLabel: '重试行程',
                        onAction: retryLoad,
                      ),
                    if (statsError != null)
                      InlineBanner(
                        message: statsError!,
                        tone: BannerTone.error,
                        // MG09 时间要素：显示的仍是截至该时刻的缓存统计
                        //（state_feedback 共享构造，页面不写时间字面量）。
                        statusLine: driving == null || statsCheckedAt == null
                            ? null
                            : feedback.dataAsOfLine(statsCheckedAt!),
                        actionLabel: '重试行程统计',
                        onAction: () => loadStats(force: true),
                      ),
                    const SizedBox(height: MileafSpace.s12),
                    if (widget.initialWindow == null)
                      _summary(driving, loadingFirst: statsLoading),
                    if (selectedDay != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => filterDay(null),
                          child: const Text('返回完整区间'),
                        ),
                      ),
                    _recentSection(),
                    if (paging)
                      const Padding(
                        padding: EdgeInsets.only(top: MileafSpace.s12),
                        child: MileafProgressLine(),
                      ),
                    if (pageError != null)
                      InlineBanner(
                        message: pageError!,
                        tone: BannerTone.error,
                        actionLabel: '重试加载更多',
                        onAction: retryLoad,
                      ),
                    if (cursor != null &&
                        !loading &&
                        !paging &&
                        pageError == null)
                      Align(
                        alignment: Alignment.center,
                        child: TextButton(
                          onPressed: () => load(more: true),
                          child: const Text('加载更多行程'),
                        ),
                      ),
                    if (loaded && cursor == null && items.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: MileafSpace.s12),
                        child: Text(
                          '已显示全部 ${items.length} 趟',
                          textAlign: TextAlign.center,
                          style: type.footnote.copyWith(
                            color: colors.textFaint,
                          ),
                        ),
                      ),
                    _rhythmSection(driving),
                    _notes(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final bar = widget.topBar;
    if (bar == null) return content;
    return Column(
      children: [
        bar,
        Expanded(child: content),
      ],
    );
  }
}

/// 行程记录起终点之间的竖向虚线（Prism §5.9：起终点用圆点与竖线组织）。
class _RouteConnectorPainter extends CustomPainter {
  const _RouteConnectorPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    const dash = 2.0;
    const gap = 2.0;
    final x = size.width / 2;
    var y = 0.0;
    while (y < size.height) {
      final end = (y + dash).clamp(0.0, size.height).toDouble();
      canvas.drawLine(Offset(x, y), Offset(x, end), paint);
      y += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_RouteConnectorPainter oldDelegate) =>
      oldDelegate.color != color;
}
