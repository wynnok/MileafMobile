import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import 'currency.dart';
import 'number_format.dart';

import 'copy/dates.dart' as copy;
import 'copy/durations.dart' as copy;
import 'copy/messages.dart' as messages;
import 'copy/terms.dart' as terms;
import 'design/components/components.dart';
import 'design/components/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'session.dart';
import 'driving_statistics_contract.g.dart' as legacy;
import 'statistics_insights_contract.g.dart' as insights;

import 'package:flutter/foundation.dart';

import 'statistics_period.dart';
import 'workspace.dart';
import 'reading_scope.dart';
import 'record_drill.dart';
import 'copy/records.dart' as labels;

/// A topic receives the same vehicle/calendar selection, never a derived total.
/// 补能专题读取失败：宿主在多处复用同一句，避免同串重复出现在页面。
const String _chargingReadFailed = '充电统计读取失败';

const _overviewTopics = {
  'usage': '节奏',
  'energy': '能耗',
  'charging': '补能',
  'long': '长期',
};

class StatisticsInsightsContext {
  StatisticsInsightsContext(
    this.workspace,
    this.currency,
    this.selection,
    this.features, {
    this.compact = false,
    StatisticsWindow? window,
    this.revalidate,
  }) : window =
           window ??
           selection.resolve(workspace.calendar!, workspace.session.now());
  final VehicleWorkspace workspace;
  final CurrencySettings currency;
  final StatisticsSelection selection;
  final Map<String, bool> features;
  final bool compact;
  final StatisticsWindow window;
  final Future<void> Function()? revalidate;
}

typedef StatisticsTopicBuilder = Widget Function(
  StatisticsInsightsContext context,
);

/// 合并长期专题时，宿主统一安排滚动、焦点与页尾说明。
typedef ObservationSectionBuilder = Widget Function(
  Widget body,
  List<MileafDataNoteGroup> notes,
  bool hasFocus,
);

class StatisticsInsightsPage extends StatefulWidget {
  const StatisticsInsightsPage({
    super.key,
    required this.workspace,
    required this.currency,
    required this.legacyBuilder,
    required this.initialSelection,
    this.onDrive,
    this.topics = const {},
    this.initialTopic = 'overview',
    this.topBar,
    this.onEmbeddedTopicChanged,
  });

  /// A15「根页共用上下文与统计嵌入顶栏互斥」：嵌入专题（topic != 'overview'）
  /// 自带导航行作为顶栏，宿主外壳需要隐藏共用根顶栏；回到总览时恢复。
  final ValueChanged<bool>? onEmbeddedTopicChanged;
  final ValueChanged<int>? onDrive;
  final Widget? topBar;
  final VehicleWorkspace workspace;
  final CurrencySettings currency;
  final Widget Function(StatisticsSelection selection) legacyBuilder;
  final StatisticsSelection initialSelection;
  final Map<String, StatisticsTopicBuilder> topics;
  final String initialTopic;
  @override
  State<StatisticsInsightsPage> createState() => _StatisticsInsightsPageState();
}

class _StatisticsInsightsPageState extends State<StatisticsInsightsPage>
    with
        WidgetsBindingObserver,
        ReadingLifecycle<StatisticsInsightsPage>,
        CostAwareReading<StatisticsInsightsPage> {
  late StatisticsSelection selection = widget.initialSelection;
  Map<String, bool>? features;
  Map<String, dynamic>? current, reference;
  ({Map<String, dynamic> body, StatisticsWindow window})? charging;
  String? chargingError;
  String? error, referenceError;
  String topic = 'overview';
  DateTime? pointAt;
  int point = 0;
  bool pointTouched = false;
  String? pointZone;
  void resetZone() {
    final zone = workspace.calendar?.identifier;
    if (zone != pointZone) {
      pointZone = zone;
      pointTouched = false;
      pointAt = null;
      point = 0;
    }
  }

  int sequence = 0, revision = 0;
  bool busy = false;
  bool foregrounding = false;
  StatisticsWindow? loadedWindow;
  @override
  VehicleWorkspace get workspace => widget.workspace;
  @override
  void initState() {
    super.initState();
    revision = workspace.revision;
    pointZone = workspace.calendar?.identifier;
    initCostReading();
    workspace.addCostReader(refreshCost);
    topic = widget.initialTopic;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reportEmbeddedMode();
    });
    load();
  }

  /// A15 顶栏互斥：嵌入专题呈现时通知宿主隐藏共用根顶栏。
  void _reportEmbeddedMode() {
    widget.onEmbeddedTopicChanged?.call(topic != 'overview');
  }

  /// R15：顶部始终只有一组有效导航。topic 的就地变更统一走这里，
  /// 保证宿主收到的互斥状态与 [topic] 一致（回退分支不得绕过）。
  void _setTopicLocally(String key) {
    setState(() => topic = key);
    _reportEmbeddedMode();
  }

  @override
  void dispose() {
    workspace.removeCostReader(refreshCost);
    sequence++;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<bool> refreshCost() async {
    // A covered or hidden page keeps its snapshot and consumes the revision
    // once visible; a deferred refresh is never reported as updated.
    if (!readingVisible) {
      deferCost();
      return false;
    }
    final owner = workspace.session.current,
        vehicle = workspace.selectedId,
        cal = workspace.calendar;
    if (topic != 'overview' ||
        owner == null ||
        vehicle == null ||
        cal == null) {
      consumeCost();
      return true;
    }
    await loadCharging(owner, vehicle, cal, true);
    final refreshed = chargingError == null;
    if (refreshed) consumeCost();
    return refreshed;
  }

  @override
  void didUpdateWidget(covariant StatisticsInsightsPage old) {
    super.didUpdateWidget(old);
    // A foreground pass drives its own reload; the notification it causes must
    // not add a second read through this path. A page hidden or covered by a
    // route records the new revision and reads it on its next visible frame.
    if (!readingWasVisible || foregrounding) return;
    if (revision != workspace.revision ||
        old.initialTopic != widget.initialTopic) {
      revision = workspace.revision;
      resetZone();
      if (old.initialTopic != widget.initialTopic) {
        topic = widget.initialTopic;
        selection = widget.initialSelection;
        point = 0;
        pointAt = null;
        // A15：宿主经 initialTopic 换专题时同样要保持顶栏互斥一致；
        // didUpdateWidget 处于构建期，上报延后一帧。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _reportEmbeddedMode();
        });
      }
      loadedWindow = null;
      current = null;
      reference = null;
      charging = null;
      load();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (readingVisible &&
        state == AppLifecycleState.resumed &&
        (features == null || features!['driving_coverage'] == true)) {
      foreground();
    }
  }

  @override
  Future<void> resumeReading() async {
    if (features == null || features!['driving_coverage'] == true) {
      await foreground();
    }
  }

  Future<void>? foregroundRead;
  Future<void> foreground() => foregroundRead ??= runForeground().whenComplete(
    () => foregroundRead = null,
  );

  Future<void> runForeground() async {
    foregrounding = true;
    try {
      await _foreground();
    } finally {
      foregrounding = false;
    }
  }

  Future<void> _foreground() async {
    final changed = await workspace.foreground();
    if (!mounted || !readingPresent) return;
    final staleCalendar = changed || revision != workspace.revision;
    revision = workspace.revision;
    final costChanged = costPending;
    if (staleCalendar) {
      resetZone();
      loadedWindow = null;
      current = null;
      reference = null;
      charging = null;
    }
    if (costChanged) {
      if (topic != 'overview') {
        // This view shows no fee aggregate; consume the revision without a read.
        consumeCost();
        return;
      }
      await load(force: true);
      if (mounted && error == null && chargingError == null) consumeCost();
      return;
    }
    final previous = loadedWindow, owner = workspace.session.current;
    if (!staleCalendar &&
        previous != null &&
        owner != null &&
        workspace.calendar!.day(previous.to) ==
            workspace.calendar!.day(workspace.session.now())) {
      final cached = workspace.cache.peek(
        owner,
        'vehicles/${workspace.selectedId}/stats',
        previous.query('driving', workspace.calendar!),
      );
      if (cached != null &&
          cached.validUntil.isAfter(workspace.session.now())) {
        return;
      }
    }
    await load();
  }

  void selectTopic(String key) {
    if (key == 'overview') {
      _setTopicLocally('overview');
      if (current == null && !busy) load();
      return;
    }
    final captured = StatisticsInsightsContext(
      workspace,
      widget.currency,
      selection,
      features ?? const {},
      window: key == 'charging'
          ? charging?.window ?? loadedWindow
          : loadedWindow,
    );
    final capturedRevision = workspace.revision;
    final capturedOwner = workspace.session.current;
    final capturedZone = workspace.calendar?.identifier;
    final zone = workspace.calendar!;
    // R30.3：折叠一律用 MileafDisclosure；区间进 meta（CP04 DF3），
    // 精确窗口与时区留在展开内容里。
    final body = Column(
      children: [
        // 专题自带页尾说明，旧版由宿主提供区间。
        if (!widget.topics.containsKey(key))
          MileafContent(
            child: Padding(
              padding: MileafLayout.pageHorizontal(context),
              child: MileafDisclosure(
                label: '数据说明',
                meta: key == 'range'
                    ? '独立6/12个本地月窗口'
                    : copy.formatRange(
                        zone.local(captured.window.from),
                        zone.local(
                          captured.window.to.subtract(
                            const Duration(microseconds: 1),
                          ),
                        ),
                      ),
                child: Text(
                  '${captured.window.from} — ${captured.window.to} · ${zone.identifier}',
                ),
              ),
            ),
          ),
        Expanded(
          child:
              widget.topics[key]?.call(captured) ??
              widget.legacyBuilder(selection),
        ),
      ],
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => AnimatedBuilder(
          animation: workspace,
          builder: (_, child) {
            if (workspace.revision != capturedRevision ||
                !identical(workspace.session.current, capturedOwner) ||
                workspace.calendar?.identifier != capturedZone) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (routeContext.mounted) Navigator.of(routeContext).pop();
              });
              return const SizedBox.shrink();
            }
            return child!;
          },
          child: Scaffold(
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  MileafContent(
                    child: MileafNavigationRow(
                      title: Text(
                        const {
                              ..._overviewTopics,
                              'range': '长期续航',
                              'parking': '停放观察',
                              'legacy': '原始统计指标',
                            }[key] ??
                            '用车专题',
                      ),
                      onBack: () => Navigator.of(routeContext).pop(),
                    ),
                  ),
                  Expanded(
                    child: key == 'long' || key == 'legacy'
                        ? MileafContent(child: body)
                        : body,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> load({bool force = false}) async {
    final owner = workspace.session.current,
        id = workspace.selectedId,
        cal = workspace.calendar;
    if (owner == null || id == null || cal == null) return;
    final request = ++sequence;
    final StatisticsWindow window;
    try {
      window = selection.resolve(cal, workspace.session.now());
    } on FormatException catch (e) {
      setState(() {
        current = null;
        reference = null;
        charging = null;
        loadedWindow = null;
        error = e.message;
        busy = false;
      });
      return;
    }
    if (current == null) loadedWindow = window;
    setState(() {
      busy = true;
      error = null;
      referenceError = null;
    });
    bool valid() =>
        mounted &&
        request == sequence &&
        workspace.session.isCurrent(owner) &&
        workspace.selectedId == id &&
        workspace.calendar?.identifier == cal.identifier;
    try {
      final meta = await workspace.cache.get(owner, 'meta', force: force);
      final capability = meta.body['statistics_insights'];
      final supported =
          capability is Map &&
          capability['contract_version'] == 'statistics-insights-v1' &&
          capability['minimum_server_version'] == '0.3.0' &&
          capability['features'] is Map;
      final flags = <String, bool>{
        if (supported)
          for (final e in (capability['features'] as Map).entries)
            if (e.value is bool) e.key.toString(): e.value as bool,
      };
      if (!valid()) return;
      setState(() => features = flags);
      if (flags['driving_coverage'] != true || topic != 'overview') return;
      loadCharging(owner, id, cal, force, requested: window);
      final data = await workspace.cache.get(
        owner,
        'vehicles/$id/stats',
        query: window.query('driving', cal),
        force: force,
      );
      // Decode the published base contract before rendering extension fields.
      insights.DrivingStats.fromJson(data.body);
      if (!valid()) return;
      final actual = window.effective(data.body);
      setState(() {
        current = data.body;
        reference = null;
        loadedWindow = actual;
      });
      if (topic != 'overview') return;
      final previous = referenceWindow(actual, cal, selection.period);
      if (previous == null) {
        if (window.bucket != 'day') return;
        setState(() => referenceError = '日历进度无法对齐，仅展示本期原值');
        return;
      }
      try {
        final other = await workspace.cache.get(
          owner,
          'vehicles/$id/stats',
          query: previous.query('driving', cal),
          force: force,
        );
        insights.DrivingStats.fromJson(other.body);
        if (valid()) setState(() => reference = other.body);
      } catch (_) {
        if (valid()) setState(() => referenceError = '参照读取失败，本期结果保留');
      }
    } catch (_) {
      if (valid()) {
        if (features == null) {
          setState(() => features = <String, bool>{});
        }
        setState(() => error = '统计读取失败，请重试${current != null ? '；保留上次快照' : ''}');
      }
    } finally {
      if (valid()) setState(() => busy = false);
    }
  }

  Future<void> loadCharging(
    SiteSession owner,
    int id,
    CalendarContext cal,
    bool force, {
    StatisticsWindow? requested,
  }) async {
    final ticket = sequence;
    final window = requested ?? loadedWindow;
    if (window == null) return;
    try {
      final result = await workspace.cache.get(
        owner,
        'vehicles/$id/stats',
        query: window.query('charging', cal),
        force: force,
      );
      if (mounted &&
          ticket == sequence &&
          workspace.session.isCurrent(owner) &&
          workspace.selectedId == id) {
        setState(() {
          charging = (body: result.body, window: window.effective(result.body));
          chargingError = null;
        });
      }
    } catch (_) {
      if (mounted && ticket == sequence) {
        setState(() => chargingError = _chargingReadFailed);
      }
    }
  }

  Future<void> retryReference() async {
    final owner = workspace.session.current,
        id = workspace.selectedId,
        cal = workspace.calendar,
        window = loadedWindow;
    if (owner == null || id == null || cal == null || window == null) return;
    final request = sequence;
    final previous = referenceWindow(window, cal, selection.period);
    if (previous == null) {
      setState(() => referenceError = '日历进度无法对齐，仅展示本期原值');
      return;
    }
    try {
      final result = await workspace.cache.get(
        owner,
        'vehicles/$id/stats',
        query: previous.query('driving', cal),
        force: true,
      );
      insights.DrivingStats.fromJson(result.body);
      if (mounted &&
          request == sequence &&
          workspace.session.isCurrent(owner) &&
          workspace.selectedId == id &&
          workspace.calendar?.identifier == cal.identifier &&
          identical(window, loadedWindow)) {
        setState(() {
          reference = result.body;
          referenceError = null;
        });
      }
    } catch (_) {
      if (mounted && request == sequence) {
        setState(() => referenceError = '参照读取失败，本期结果保留');
      }
    }
  }

  StatisticsInsightsContext topicContext({bool compact = false}) =>
      StatisticsInsightsContext(
        workspace,
        widget.currency,
        selection,
        features ?? const {},
        compact: compact,
        window: loadedWindow,
        revalidate: foreground,
      );

  Widget _allMetricsAction() => TextButton.icon(
    // CL14：图标复述按钮词义——「全部指标」是一份指标清单。
    icon: MileafIcon(
      MileafActionIcon.compare,
      size: MileafIconMetrics.inline,
      color: context.colors.accentStrong,
    ),
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _AllMetricsPage(
          timezone: workspace.calendar!.identifier,
          onTopic: (key) {
            Navigator.of(context).pop();
            selectTopic(key);
          },
        ),
      ),
    ),
    label: const Text('全部指标'),
  );

  Widget insightHeader() {
    final actions = <Widget>[if (loadedWindow != null) _allMetricsAction()];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (topic != 'overview')
          MileafNavigationRow(
            title: Text(
              {
                    ..._overviewTopics,
                    'usage': '用车节奏',
                    'long': '长期观察',
                    'range': '长期续航',
                    'parking': '停放观察',
                    'legacy': '原始统计指标',
                  }[topic] ??
                  '用车专题',
            ),
            onBack: () => selectTopic('overview'),
            actions: actions,
          ),
        Padding(
          padding: MileafLayout.pageHorizontal(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (workspace.calendar!.fallback)
                Text(messages.timezoneUnreadableMessage()),
              if (topic != 'overview' && topic != 'range' && topic != 'long')
                Text(
                  _periodLabel(),
                  style: context.type.subheadline.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: StatisticsPeriodControls(
                      showRange:
                          topic == 'overview' ||
                          topic == 'long' ||
                          topic == 'range',
                      selection: selection,
                      calendar: workspace.calendar!,
                      now: workspace.session.now(),
                      editor: readingEditor,
                      onChanged: (s) {
                        setState(() {
                          selection = s;
                          current = null;
                          reference = null;
                          charging = null;
                          loadedWindow = null;
                          point = 0;
                          pointAt = null;
                          pointTouched = false;
                        });
                        load();
                      },
                    ),
                  ),
                  // R27/PD10：四个根页的期间行尾部各有且只有一个刷新圆钮。
                  Padding(
                    padding: const EdgeInsets.only(left: MileafSpace.s8),
                    child: MileafIconButton(
                      icon: MileafIconName.refresh,
                      tooltip: '刷新统计',
                      fill: MileafIconButtonFill.surface,
                      onPressed: busy ? null : () => load(force: true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _periodLabel() {
    final w = loadedWindow;
    final cal = workspace.calendar;
    if (w == null || cal == null) return '';
    return '${selection.label} ${_currentRange()}';
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (topic == 'overview' && widget.topBar != null) widget.topBar!,
      Expanded(
        child: SafeArea(
          top: topic != 'overview',
          bottom: false,
          child: MileafContent(child: buildContent(context)),
        ),
      ),
    ],
  );

  Widget buildContent(BuildContext context) {
    // No topic can resolve an empty period. Keep the date editor and back
    // action available without constructing a context for the invalid range.
    if (loadedWindow == null && error != null) {
      return ListView(
        children: [
          insightHeader(),
          InlineBanner(message: error!, tone: BannerTone.error),
        ],
      );
    }
    if (features != null && features!['driving_coverage'] != true) {
      return Column(
        children: [
          if (topic == 'overview' && widget.topBar == null)
            SizedBox(height: MileafLayout.rootTopClearance(context)),
          if (topic != 'overview') insightHeader(),
          if (error != null)
            // MG09 三要素：现状句（含原因）+ 重试动作统一走 InlineBanner。
            InlineBanner(
              message: error!,
              tone: BannerTone.error,
              actionLabel: '重试能力',
              actionSemanticLabel: '重试读取统计能力',
              onAction: () => load(force: true),
            ),
          if (features!.values.any((v) => v))
            Wrap(
              spacing: MileafSpace.s8,
              children: [
                TextButton(
                  onPressed: () => _setTopicLocally('overview'),
                  child: const Text('总览'),
                ),
                if (features!['driving_analysis'] == true)
                  TextButton(
                    onPressed: () => selectTopic('usage'),
                    child: const Text('用车节奏'),
                  ),
                if (features!['driving_analysis'] == true)
                  TextButton(
                    onPressed: () => selectTopic('energy'),
                    child: const Text('能耗'),
                  ),
                if (features!['range_observations'] == true ||
                    features!['parking_observations'] == true)
                  TextButton(
                    onPressed: () => _setTopicLocally('long'),
                    child: const Text('长期'),
                  ),
              ],
            ),
          Expanded(
            child:
                topic != 'overview' &&
                    topic != 'charging' &&
                    widget.topics.containsKey(topic)
                ? widget.topics[topic]!(topicContext())
                : widget.legacyBuilder(selection),
          ),
        ],
      );
    }
    final data = current;
    if (data == null) {
      final content = topic == 'long' && features == null
          ? const Align(
              alignment: Alignment.topCenter,
              child: MileafProgressLine(),
            )
          : topic != 'overview' &&
                features != null &&
                widget.topics.containsKey(topic)
          ? widget.topics[topic]!(topicContext())
          : topic != 'overview'
          ? widget.legacyBuilder(selection)
          : Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy) ...[
                    const MileafProgressLine(),
                    const Text('正在读取统计'),
                  ],
                  if (error != null)
                    // MG09 三要素：现状句（含原因）+ 下方「重试统计」动作。
                    SizedBox(
                      width: double.infinity,
                      child: InlineBanner(
                        message: error!,
                        tone: BannerTone.error,
                      ),
                    ),
                  // CL14：动作按钮补图标，图标复述词义（重试 = refresh）。
                  TextButton.icon(
                    onPressed: () => load(force: true),
                    icon: MileafIcon(
                      MileafActionIcon.retry,
                      size: MileafIconMetrics.inline,
                      color: context.colors.accentStrong,
                    ),
                    label: const Text('重试统计'),
                  ),
                  if (error != null && loadedWindow != null)
                    Wrap(
                      spacing: MileafSpace.s8,
                      runSpacing: MileafSpace.s4,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final entry in _overviewTopics.entries)
                          TextButton(
                            onPressed: () => selectTopic(entry.key),
                            child: Text(entry.value),
                          ),
                      ],
                    ),
                ],
              ),
            );
      if (topic == 'overview') {
        return ListView(
          scrollCacheExtent: const ScrollCacheExtent.pixels(10000),
          children: [
            if (widget.topBar == null)
              SizedBox(height: MileafLayout.rootTopClearance(context)),
            insightHeader(),
            content,
          ],
        );
      }
      return Column(
        children: [
          insightHeader(),
          Expanded(child: content),
        ],
      );
    }
    final cal = workspace.calendar!,
        stats = legacy.DrivingStats.fromJson(data),
        totals = Map<String, dynamic>.from(data['totals'] as Map);
    final paired = totals['net_consumption_paired'] as Map?;
    final other = reference;
    final enhanced = insights.DrivingStats.fromJson(data);
    final comparable =
        other != null && canCompare(data, other, cal, selection.period);
    final prior = other == null ? null : insights.DrivingStats.fromJson(other);
    final reason = comparable ? null : _comparisonReason(enhanced, prior);
    final contextData = StatisticsInsightsContext(
      workspace,
      widget.currency,
      selection,
      features!,
      window: loadedWindow,
      revalidate: foreground,
    );
    return Column(
      children: [
        if (topic != 'overview') insightHeader(),
        Expanded(
          child: topic != 'overview' && widget.topics.containsKey(topic)
              ? widget.topics[topic]!(contextData)
              : topic != 'overview'
              ? widget.legacyBuilder(selection)
              : ListView(
                  scrollCacheExtent: const ScrollCacheExtent.pixels(10000),
                  padding: EdgeInsets.zero,
                  children: [
                    if (widget.topBar == null)
                      SizedBox(height: MileafLayout.rootTopClearance(context)),
                    insightHeader(),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        MileafLayout.pageInset(context),
                        // Prism S05.4：期间行到焦点卡 12（与概览、行程、
                        // 充电同一节奏），不再因为要省首屏高度而不留间距。
                        MileafSpace.s12,
                        MileafLayout.pageInset(context),
                        0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (error != null)
                            InlineBanner(
                              message: error!,
                              tone: BannerTone.error,
                              actionLabel: '重试',
                              onAction: () => load(force: true),
                            ),
                          if (referenceError != null)
                            InlineBanner(
                              message: referenceError!,
                              tone: BannerTone.warning,
                              actionLabel: '重试',
                              onAction: retryReference,
                            ),
                          MileafModuleCard.focused(
                            hue: stats.totals.drives > 0
                                ? MileafDataDomain.journey.hue
                                : null,
                            padding: const EdgeInsets.fromLTRB(
                              MileafSpace.cardPad,
                              MileafSpace.cardPad,
                              MileafSpace.cardPad,
                              MileafSpace.s12,
                            ),
                            footer: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                MileafSpace.cardPad,
                                0,
                                MileafSpace.cardPad,
                                MileafSpace.cardPad,
                              ),
                              child: _mileageChartTile(
                                enhanced,
                                prior,
                                comparable,
                                cal,
                              ),
                            ),
                            child: Builder(
                              builder: (context) => _conclusionTile(
                                context,
                                stats,
                                reason,
                                prior?.totals.distanceKm,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _questionTiles(
                      enhanced,
                      prior?.totals.netConsumptionPaired.valueWhKm,
                      reason,
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        MileafLayout.pageInset(context),
                        MileafSpace.section,
                        MileafLayout.pageInset(context),
                        MileafLayout.rootNavigationClearance(context),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: _allMetricsAction(),
                          ),
                          _moreSection(cal, stats, enhanced, paired, other),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  /// 电耗按 Spec mobile-v1 §11 取整（速度与电耗整数）。
  ///
  /// 旧口径（C 的图板）在 API 值带小数时保留 1 位，与概览页的 0 位、能耗专题的
  /// 0 位分叉；同一指标在两处显示不同精度会让人以为读数不同，故统一取整。
  String _whKm(num value) => grouped(value);

  static const _missingComparison = '缺少可比数据，暂不比较';

  String _comparisonReason(
    insights.DrivingStats stats,
    insights.DrivingStats? prior,
  ) {
    if (prior == null) return '暂无参照，暂不比较';
    for (final data in [stats, prior]) {
      if (data.totals.comparisonQuality.sampleStatus == 'insufficient_data') {
        return '样本不足，暂不比较';
      }
    }
    final a = stats.totals, b = prior.totals;
    if (stats.rangeKind != null &&
            prior.rangeKind != null &&
            stats.rangeKind != prior.rangeKind ||
        a.comparisonQuality.method != b.comparisonQuality.method ||
        a.comparisonQuality.version != b.comparisonQuality.version ||
        a.netConsumptionPaired.method != b.netConsumptionPaired.method ||
        a.netConsumptionPaired.version != b.netConsumptionPaired.version) {
      return '统计方式不同，暂不比较';
    }
    return _missingComparison;
  }

  /// CP03：比较结果写成句子（多/少/持平），不用箭头；CP02：比较对象用真实名称。
  String _mileageDeltaText(num current, num? reference, String? reason) {
    final name = _compareName;
    if (reason != null || reference == null) {
      return reason ?? _missingComparison;
    }
    if (reference == 0) return '$name为 0，无法比较';
    final delta = current - reference;
    final range = _referenceRange();
    if (delta.abs() < .05) return '与$name持平';
    // 数字与单位之间用不换行空格：窄机位（360）行尾时整段「91.3 km」一起换行，
    // 单位不单独成行（R22）。
    final amount = '${grouped(delta.abs(), decimals: 1)}\u00A0km';
    return delta > 0 ? '比 $range 多 $amount' : '比 $range 少 $amount';
  }

  String get _compareName => selection.offset == 0
      ? terms.compareNameFor(selection.period.name) ?? _referenceRange()
      : _referenceRange();

  /// DF3 本期区间（本地日历）。
  /// 已加载窗口的真实区间（卡头用；文本与读法都来自同一处格式化）。
  PeriodRange? get _windowRange {
    final window = loadedWindow;
    final cal = workspace.calendar;
    if (window == null || cal == null) return null;
    return window.range(cal, workspace.session.now());
  }

  String _currentRange() {
    final window = loadedWindow;
    final cal = workspace.calendar;
    if (window == null || cal == null) return '';
    return window.range(cal, workspace.session.now())?.text ?? '';
  }

  String get _periodName => selection.label;
  String _referenceRange() {
    final query = reference?['query'] as Map?;
    if (query == null) return '参照同期';
    final cal = workspace.calendar!;
    final from = cal.local(DateTime.parse(query['from'] as String));
    final to = cal.local(
      DateTime.parse(query['to'] as String)
          .subtract(const Duration(microseconds: 1)),
    );
    return copy.formatRange(
      from,
      to,
      today: cal.local(workspace.session.now()),
    );
  }

  /// 仅在 Sky 卡头内解析反白前景，图表使用页面主题。
  Widget _conclusionTile(
    BuildContext context,
    legacy.DrivingStats stats,
    String? reason,
    num? referenceKm,
  ) {
    final colors = context.colors;
    final type = context.type;
    final drill = MileafFocusPill.action(
      icon: MileafActionIcon.compare,
      label: '查看对比明细',
      onPressed: () => selectTopic('energy'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MileafPeriodHeader(
          label: '$_periodName里程',
          range: _windowRange,
          trailing: MileafFocusPill.badge(label: '${stats.totals.drives} 趟'),
        ),
        const SizedBox(height: MileafSpace.s8),
        MetricBlock(
          value: grouped(stats.totals.distanceKm, decimals: 1),
          unit: 'km',
          scale: MetricValueScale.display,
          semanticLabel:
              '$_periodName ${grouped(stats.totals.distanceKm, decimals: 1)} 公里',
        ),
        // 大字（200%）时句子与下钻分两行：句子占满宽，按钮在下一行左对齐，
        // 否则右下的按钮会把比较句挤成一字一行。
        if (referenceKm == null && loadedWindow!.bucket != 'day')
          const SizedBox.shrink()
        else if (MileafLayout.largeText(context)) ...[
          const SizedBox(height: MileafSpace.s8),
          Text(
            _mileageDeltaText(stats.totals.distanceKm, referenceKm, reason),
            style: type.footnote.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: MileafSpace.s4),
          Align(alignment: AlignmentDirectional.centerStart, child: drill),
        ] else
          Row(
            children: [
              Expanded(
                child: Text(
                  _mileageDeltaText(
                    stats.totals.distanceKm,
                    referenceKm,
                    reason,
                  ),
                  style: type.footnote.copyWith(color: colors.textSecondary),
                ),
              ),
              drill,
            ],
          ),
      ],
    );
  }

  /// Same-surface mileage bars with a comparable dashed reference.
  Widget _mileageChartTile(
    insights.DrivingStats enhanced,
    insights.DrivingStats? prior,
    bool comparable,
    CalendarContext cal,
  ) {
    final window = loadedWindow!;
    final title = window.labels.mileageTitle;
    if (enhanced.buckets.isEmpty) {
      return StateView(
        kind: StateViewKind.empty,
        compact: true,
        icon: MileafIconName.route,
        title: enhanced.totals.drives == 0
            ? messages.emptyMessage(terms.trip)
            : messages.emptyMessage(title),
        message: '切换期间或刷新后再查看',
        textActionLabel: '刷新',
        onTextAction: () => load(force: true),
      );
    }
    final times = enhanced.buckets.map((b) => b.bucketStart).toList();
    final values = enhanced.buckets
        .map<num?>((b) => b.distanceKm.toDouble())
        .toList();
    final referenceBuckets = prior == null
        ? const <num?>[]
        : prior.buckets.map<num?>((b) => b.distanceKm.toDouble()).toList();
    final now = workspace.session.now();
    final tick = bucketTicks(window, cal, now, times);
    String bucketLabel(DateTime time) => bucketReadout(window, cal, now, time);

    var selected = times.length - 1;
    for (var i = times.length - 1; i >= 0; i--) {
      if (i < values.length && (values[i] ?? 0) > 0) {
        selected = i;
        break;
      }
    }
    if (pointTouched) selected = _selectedPoint(times);
    final records =
        recordBasis(current, workspace, charging: false) != null &&
            (enhanced.buckets.elementAtOrNull(selected)?.drives ?? 0) > 0
        ? recordWindow(window, cal, times[selected])
        : null;
    final colors = context.colors;
    final type = context.type;
    final VoidCallback? open = records == null
        ? null
        : () {
            openDriveRecords(
              context,
              workspace,
              records,
              widget.onDrive,
              title,
            );
          };
    final actionLabel = records == null
        ? null
        : window.bucket == 'day'
        ? labels.allDrives
        : recordLabel(workspace, records);
    // Prism §5.5：图表卡自带卡头（名称 + 单位 + 右侧下钻），图内不再重复标题行。
    // Prism S05.5：卡头在默认字号下是「名称 单位 …… 下钻」一行；大字时
    // 下钻文字自然折到第二行，而不是把标题挤到溢出。
    final header = Wrap(
      runAlignment: WrapAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: MileafSpace.s8,
      runSpacing: MileafSpace.s4,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: type.headline.copyWith(color: colors.text)),
            const SizedBox(width: MileafSpace.s8),
            Text(
              'km',
              style: type.footnote.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
        if (open != null)
          TextButton.icon(
            onPressed: open,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size(0, MileafLayout.touchTarget(context)),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: MileafIcon(
              MileafIconName.route,
              size: MileafIconMetrics.inline,
              color: colors.accentStrong,
            ),
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    actionLabel!,
                    style: type.control.copyWith(color: colors.accentStrong),
                    semanticsLabel: copy.readRangeLabel(actionLabel),
                  ),
                ),
                MileafIcon(
                  MileafIconName.chevron,
                  size: MileafIconMetrics.inline,
                  color: colors.accentStrong,
                ),
              ],
            ),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MileafLayout.touchTarget(context),
          ),
          child: header,
        ),
        Semantics(
          label: comparable ? '$title，本期与参照' : title,
          child: TimeSeriesChart(
            key: const ValueKey('statistics-insights-chart-frame'),
            showHeading: false,
            title: title,
            // CL12：根页主图跟着结论句的指标域（里程 = journey）；参照系列
            // 仍走中性 reference，不计入色相数（CL07）。
            hue: MileafDataDomain.journey.hue,
            unit: 'km',
            times: times,
            series: [
              ChartSeries(
                label: '本期',
                values: values,
                style: ChartSeriesStyle.bars,
              ),
              if (comparable)
                ChartSeries(
                  label: _compareName == _referenceRange()
                      ? _compareName
                      : '$_compareName ${_referenceRange()}',
                  values: referenceBuckets,
                  style: ChartSeriesStyle.reference,
                ),
            ],
            semanticsLabel: '$title图表',
            showYAxis: true,
            height: MileafLayout.rootChartHeight(context),
            // §6 退让阶梯第 3 步：根页焦点卡改用紧凑读数行，为专题首行腾出高度。
            compactReadout: true,
            tickLabel: tick,
            // R29/CP04：读数句由图表语法生成（日期 → 数值 → 参照与差值一句，
            // 仍是唯一朗读来源）；本页只注入 DF1 的日期读法。
            readoutDate: bucketLabel,
            plotKey: const ValueKey('statistics-insights-chart'),
            selectedIndex: selected,
            onSelected: (index) => setState(() {
              point = index;
              pointAt = index < times.length ? times[index] : null;
              pointTouched = true;
            }),
          ),
        ),
      ],
    );
  }

  /// Keeps a deliberate point by its bucket date across revalidations, then
  /// falls back to the nearest earlier bucket that still exists.
  int _selectedPoint(List<DateTime> times) =>
      bucketIndexAt(times, pointAt) ?? point.clamp(0, times.length - 1);

  // 同行等高依赖固有尺寸测量，用富文本保留读数与单位的共同基线。
  Widget _topicValue(String value, String? unit, MileafHue hue) {
    final colors = context.colors;
    final type = context.type;
    return Text.rich(
      TextSpan(
        text: value,
        style: type.metricMd.copyWith(
          color: value == '—' ? colors.textMuted : hue.strong(colors),
        ),
        children: [
          if (unit != null)
            TextSpan(
              text: unit == 'kWh' ? '\u00A0$unit' : ' $unit',
              style: type.footnote.copyWith(color: colors.textMuted),
            ),
        ],
      ),
    );
  }

  Widget _chapter(
    String title,
    MileafIconName icon,
    String value,
    String? unit,
    String note,
    VoidCallback onTap, {
    required MileafHue hue,
    PeriodRange? dates,
    String? amount,
  }) {
    final colors = context.colors;
    final type = context.type;
    final secondary = colors.textSecondary;
    return MileafModuleCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        key: ValueKey('statistics-topic-$title'),
        onTap: onTap,
        borderRadius: MileafRadius.cardAll,
        child: Padding(
          padding: const EdgeInsets.all(MileafSpace.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Prism §5.6/S05.7：分类入口 = 32 图标底座 + 名称 + 行尾箭头。
              Row(
                children: [
                  MileafIconBadge(icon, hue: hue),
                  const SizedBox(width: MileafSpace.s12),
                  Expanded(
                    child: Text(
                      title,
                      style: type.headline.copyWith(color: colors.text),
                    ),
                  ),
                  const SizedBox(width: MileafSpace.s4),
                  MileafIcon(
                    MileafIconName.chevron,
                    size: MileafIconMetrics.inline,
                    color: colors.textMuted,
                  ),
                ],
              ),
              const SizedBox(height: MileafSpace.s8),
              _topicValue(value, unit, hue),
              const SizedBox(height: MileafSpace.s4),
              if (dates != null)
                Text(
                  dates.text,
                  semanticsLabel: dates.reading,
                  style: type.footnote.copyWith(color: secondary),
                ),
              if (amount != null)
                Wrap(
                  spacing: MileafSpace.s4,
                  children: [
                    Text(
                      terms.recordedCost,
                      style: type.footnote.copyWith(color: secondary),
                    ),
                    Text(
                      amount,
                      style: type.footnote.copyWith(color: secondary),
                    ),
                  ],
                ),
              Text(note, style: type.footnote.copyWith(color: secondary)),
            ],
          ),
        ),
      ),
    );
  }

  /// 2×2 专题入口使用共用内容色阶。
  Widget _questionTiles(
    insights.DrivingStats enhanced,
    num? prior,
    String? reason,
  ) {
    final active = enhanced.buckets.where((b) => b.distanceKm > 0).length;
    final minutes = enhanced.totals.drivingCoverage.durationKnownMin;
    final net = enhanced.totals.netConsumptionPaired.valueWhKm;
    final totals = charging?.body['totals'] as Map?;
    final chargeDates = charging?.window.range(
      workspace.calendar!,
      workspace.session.now(),
    );
    final cost = chargingError == null ? (totals?['cost'] as num?) : null;
    final energy = chargingError == null
        ? (totals?['energy_added_kwh'] as num?)
        : null;
    final known = totals?['cost_known_sessions'];
    final sessions = totals?['sessions'];
    final currencyNote = widget.currency.amountNote;
    final items = <Widget>[
      _chapter(
        '节奏',
        MileafIconName.clock,
        '$active',
        loadedWindow!.labels.unit,
        // CP03：时长用共享分级（「驾驶 13 小时 18 分钟」，不再 13h18）。
        minutes == null
            ? '驾驶时长缺失'
            : '驾驶 ${copy.duration(Duration(minutes: minutes.round()))}',
        () => selectTopic('usage'),
        // Prism §5.2：用车节奏＝柔和紫（Rhythm），与「长期」的中性灰蓝区分。
        hue: MileafHue.plum,
      ),
      _chapter(
        '能耗',
        // CL11：efficiency 域的区块头用 leaf 字形（chart 留给「明细」动作）。
        MileafIconName.leaf,
        net == null ? '—' : _whKm(net),
        net == null ? null : 'Wh/km',
        '有效行程估算\n${_netDeltaNote(net, prior, reason)}',
        () => selectTopic('energy'),
        // CL01：Wh/km 属 efficiency 域；缺失值由 _topicValue 保中性。
        hue: MileafDataDomain.efficiency.hue,
      ),
      _chapter(
        '补能',
        MileafIconName.bolt,
        energy == null ? '—' : grouped(energy, decimals: 1),
        energy == null ? null : 'kWh',
        chargingError ??
            (energy == null
                ? _chargingReadFailed
                : '${sessions ?? '—'} 次中 ${known ?? '—'} 次有费用'
                      '${currencyNote == null ? '' : '，$currencyNote'}'),
        () => selectTopic('charging'),
        dates: chargeDates?.text == _currentRange() ? null : chargeDates,
        amount: chargingError == null
            ? widget.currency.amountValue(cost)
            : null,
        hue: MileafDataDomain.energy.hue,
      ),
      _chapter(
        '长期',
        MileafIconName.battery,
        // P06：长期无值时只写「续航与停放」状态，不造假数值。
        '续航与停放',
        null,
        '查看专题',
        () => selectTopic('long'),
        // Prism §5.2：长期观察＝中性灰蓝（Neutral），不抢业务语义色。
        hue: MileafHue.mutedPlum,
      ),
    ];
    final inset = MileafLayout.pageInset(context);
    // R24：卡片网格同一行等高，格与格之间只有 12；行级拉伸由 IntrinsicHeight
    // 取两卡较高者，避免「元素高低不一样」。
    Widget pair(int left, int right) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: items[left]),
          const SizedBox(width: MileafSpace.s12),
          Expanded(child: items[right]),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(inset, MileafSpace.s12, inset, 0),
      child: MileafLayout.largeText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: MileafSpace.s12),
                  items[i],
                ],
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                pair(0, 1),
                const SizedBox(height: MileafSpace.s12),
                pair(2, 3),
              ],
            ),
    );
  }

  /// CP02/CP03：能耗专题卡的比较句与结论卡同词（比上月同期低/高 …）。
  String _netDeltaNote(num? value, num? prior, String? reason) {
    if (reason != null || value == null || prior == null) {
      return reason ?? _missingComparison;
    }
    if (prior == 0) return '$_compareName为 0，无法比较';
    final delta = value - prior;
    final name = _compareName;
    if (delta.abs() < .5) return '与$name持平';
    return '比$name${delta < 0 ? '低' : '高'} ${grouped(delta.abs())} Wh/km';
  }

  /// R30.2 页尾「关于这些数据」：口径与估算、记录与缺失、时间与时区、
  /// 来源与生成时间、技术详情（可复制）。
  Widget _moreSection(
    CalendarContext cal,
    legacy.DrivingStats stats,
    insights.DrivingStats enhanced,
    Map? paired,
    Map<String, dynamic>? other,
  ) {
    final active = enhanced.buckets.where((b) => b.distanceKm > 0).length;
    final coverage = enhanced.totals.comparisonQuality.distanceCoverage;
    final durationMin = enhanced.totals.drivingCoverage.durationKnownMin;
    final totals = charging?.body['totals'] as Map?;
    final known = totals?['cost_known_sessions'];
    final sessions = totals?['sessions'];
    return MileafDataNotes(
      groups: [
        MileafDataNoteGroup(
          category: DataNoteCategory.caliber,
          note: [
            '电耗按续航差和车辆效率估算。',
            if (paired?['value_wh_km'] != null)
              '有效行程电耗 ${paired!['value_wh_km']} Wh/km。',
            '耗时与抽样由服务器汇总，非车辆原始采样。',
          ].join(''),
        ),
        MileafDataNoteGroup(
          category: DataNoteCategory.records,
          note: [
            '用车 $active ${loadedWindow!.labels.unit}。',
            '已完成行程 ${enhanced.totals.drivingCoverage.completedDrives} 趟，'
                '${enhanced.totals.drivingCoverage.ongoingDrives} 趟进行中，未计入结果。',
            if (durationMin != null)
              '有记录的驾驶时长 ${copy.duration(Duration(minutes: durationMin.round()))}，'
                  '${enhanced.totals.drivingCoverage.durationKnownDrives} 趟有记录。',
            if (coverage != null)
              '里程覆盖 ${(coverage * 100).toStringAsFixed(0)}%。',
            if (sessions != null)
              '$sessions 次充电中 $known 次有费用。'
                  '${widget.currency.amountNote ?? ''}',
            '估算行驶能量 ${stats.totals.energyKwh?.toStringAsFixed(2) ?? '—'} kWh，'
                '能量有效里程 ${enhanced.totals.drivingCoverage.netEnergyKnownDistanceKm?.toStringAsFixed(1) ?? '—'} km。',
          ].join(''),
        ),
        MileafDataNoteGroup(
          category: DataNoteCategory.time,
          note:
              '统计时区 ${cal.identifier}。本期 ${_currentRange()}，'
              '行程按开始日期统计。',
        ),
        MileafDataNoteGroup(
          category: DataNoteCategory.source,
          note:
              '数据生成时间 ${copy.formatPrecise(cal.local(enhanced.asOf))}，'
              '不是车辆采样时间。',
        ),
        if (other != null)
          MileafDataNoteGroup(
            category: DataNoteCategory.technical,
            copyable: true,
            note: [
              '对比时间 ${_referenceRange()}',
              '对比里程 ${legacy.DrivingStats.fromJson(other).totals.distanceKm} km',
              '对比有效行程电耗 '
                  '${other['totals']['net_consumption_paired']['value_wh_km'] ?? '—'} Wh/km',
              '样本 ${other['totals']['comparison_quality']['sample_status']}，'
                  '${other['range_kind']}',
              '区间 ${other['query']['from']} — ${other['query']['to']}，'
                  '时区 ${other['query']['tz']}',
              '对比生成 ${cal.local(insights.DrivingStats.fromJson(other).asOf)}；'
                  '本期与对比分别生成，不是同一快照',
            ].join('\n'),
          ),
      ],
    );
  }
}

bool canCompare(
  Map<String, dynamic> a,
  Map<String, dynamic> b,
  CalendarContext cal,
  StatisticsPeriod period,
) {
  final x = insights.DrivingStats.fromJson(a),
      y = insights.DrivingStats.fromJson(b);
  final p = x.totals.netConsumptionPaired,
      q = y.totals.netConsumptionPaired,
      c = x.totals.comparisonQuality,
      d = y.totals.comparisonQuality;
  final expected = referenceWindow(
    StatisticsWindow(x.query.from, x.query.to, x.query.bucket),
    cal,
    period,
  );
  return expected != null &&
      expected.from.isAtSameMomentAs(y.query.from) &&
      expected.to.isAtSameMomentAs(y.query.to) &&
      x.query.vehicleId == y.query.vehicleId &&
      x.query.tz == y.query.tz &&
      x.query.bucket == y.query.bucket &&
      x.query.timeBasis == y.query.timeBasis &&
      mapEquals(x.query.filters, y.query.filters) &&
      x.buckets.length == y.buckets.length &&
      c.status == 'available' &&
      d.status == 'available' &&
      c.sampleStatus == 'adequate' &&
      d.sampleStatus == 'adequate' &&
      c.method == d.method &&
      c.version == d.version &&
      x.rangeKind != null &&
      x.rangeKind == y.rangeKind &&
      p.method == q.method &&
      p.version == q.version &&
      p.status == 'available' &&
      q.status == 'available' &&
      p.valueWhKm != null &&
      q.valueWhKm != null;
}

/// C03: every metric entry is a topic, not a second equal-weight tab bar.
class _AllMetricsPage extends StatelessWidget {
  const _AllMetricsPage({required this.timezone, required this.onTopic});
  final String timezone;
  final ValueChanged<String> onTopic;
  @override
  Widget build(BuildContext context) => Scaffold(
    // CP05：页面标题改「全部指标」。
    appBar: mileafPageBar(context, title: const Text('全部指标')),
    body: MileafContent(
      child: ListView(
        // R24 的间距表没有 0 这一档。表里也没有「导航栏 → 首张卡」这一行，
        // 8 是沿同类二级页的既有取值（P07/P08/P09/P10/P11 为 s8，设置与概览
        // 为 s12）与 R26「安全区上沿 + 8 + 44 + 8」的节奏推出的，不是条文。
        padding: MileafLayout.pagePadding(context, top: MileafSpace.s8),
        children: [
          // P15：分组卡列表，保留全部字段与旧版能力入口。
          MileafGroupCard(
            child: Column(
              children: [
                for (final entry in const {
                  'usage': (
                    '节奏',
                    '驾驶时间、单程与星期分布',
                    MileafIconName.clock,
                    MileafHue.plum,
                  ),
                  'energy': (
                    '能耗',
                    '温度与距离条件',
                    MileafIconName.leaf,
                    MileafHue.teal,
                  ),
                  'charging': (
                    '补能',
                    '费用、均价与 AC/DC',
                    MileafIconName.bolt,
                    MileafHue.mint,
                  ),
                  'long': (
                    '长期',
                    '额定续航与停放观察',
                    MileafIconName.battery,
                    MileafHue.mutedPlum,
                  ),
                  // 文案长度：14 字落在 360 宽的单行预算（228）内；原 16 字会断出
                  // 孤字「细」。这是排版取舍而非条款要求（R30.1 允许限定占两行），
                  // 改写经用户 2026-11-20 授权。代价是丢掉「明细」——目的地页的
                  // 分组标题仍是「时间桶明细」，CP02 的短/长形式待登记。
                  'legacy': (
                    '原始统计指标',
                    '驾驶与充电的区间指标与时间桶',
                    MileafIconName.chart,
                    null,
                  ),
                }.entries)
                  MileafGroupRow(
                    title: entry.value.$1,
                    meta: entry.value.$2,
                    // CL12/D4：索引行与根页章节卡同一套身份图标与色相。
                    leading: entry.value.$3,
                    hue: entry.value.$4,
                    trailing: MileafIcon(
                      MileafIconName.chevron,
                      size: MileafIconMetrics.inline,
                      color: context.colors.textFaint,
                    ),
                    onTap: () => onTopic(entry.key),
                    bottomLine: entry.key != 'legacy',
                  ),
              ],
            ),
          ),
          // R30.2/PD08：页尾统一的「关于这些数据」= 分组标题 + 一张分组卡，
          // 卡内为默认折叠的说明行。裸 MileafDisclosure 会落在画布层（行首对齐
          // 页面边距、行尾箭头比卡内行右移 16），且与上一张卡间距为 0。
          // MileafDataNotes 不自带上边距，区块间距由调用方给（R24：区块与区块 32）。
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.section),
            child: MileafDataNotes(
              groups: [
                const MileafDataNoteGroup(
                  category: DataNoteCategory.caliber,
                  note: '各专题只回答一个问题，指标口径与统计首页一致。',
                ),
                MileafDataNoteGroup(
                  category: DataNoteCategory.time,
                  note: '沿用当前车辆与期间；统计时区 $timezone。',
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
