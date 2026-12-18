import 'package:flutter/material.dart';

import 'appearance.dart';
import 'reading_scope.dart';
import 'design/components/button.dart';
import 'design/components/icon_badge.dart';
import 'design/components/sheet.dart';
import 'design/components/module.dart';
import 'design/components/nav_bar.dart';
import 'design/components/top_bar.dart';
import 'design/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'session.dart';
import 'charging_page.dart';
import 'charging_detail.dart';
import 'currency.dart';
import 'session_pages.dart';
import 'overview_page.dart';
import 'settings_page.dart';
import 'workspace.dart';
import 'map/map_consent.dart';
import 'map/map_platform.dart';
import 'drives_page.dart';
import 'drive_detail_page.dart';
import 'performance_trace.dart';
import 'statistics_page.dart';
import 'statistics_period.dart';

class WorkspacePage extends StatefulWidget {
  const WorkspacePage({
    super.key,
    required this.session,
    this.preferences,
    this.mapConsent,
    this.mapPlatform,
    this.calendar,
    this.currencyPreferences,
    this.appearance,
  });
  final SessionController session;
  final MapConsentController? mapConsent;
  final MapPlatform? mapPlatform;
  final CurrencyPreferenceStore? currencyPreferences;
  final VehiclePreferenceStore? preferences;
  final Future<CalendarContext> Function()? calendar;
  final AppearanceController? appearance;
  @override
  State<WorkspacePage> createState() => _WorkspacePageState();
}

class _WorkspacePageState extends State<WorkspacePage> {
  late final workspace = VehicleWorkspace(
    widget.session,
    widget.preferences ?? PreferenceVehicleStore(),
    calendar: widget.calendar,
  );
  late final currency = CurrencySettings(
    widget.session.current!.site.uri.toString(),
    widget.currencyPreferences ?? PreferenceCurrencyStore(),
  );
  var chargingFilter = ChargingFilter();
  final pages = <int, Widget>{};
  int? readingVehicle;
  int tab = 0;
  int statisticsKind = 0;
  int statisticsEntry = 0;

  /// A15「根页共用上下文与统计嵌入顶栏互斥」：统计 Tab 以嵌入专题呈现时，
  /// 页面自带导航行顶栏，共用根顶栏在此隐藏；回到统计总览时恢复。
  bool statisticsEmbeddedTopic = false;
  String? statisticsTopic;
  StatisticsSelection statisticsSelection = const StatisticsSelection();
  bool started = false;

  /// 根页滚动位置（每目的地一个，保留各自的阅读位置与外壳状态）。外壳自己
  /// 监听这个值并只重建自己（R26）。
  final chromeScrollByTab = <int, ValueNotifier<double>>{};
  @override
  void initState() {
    super.initState();
    currency.restore().catchError((_) {});
    widget.session.addListener(changed);
    changed();
  }

  void changed() {
    if (!started &&
        !widget.session.loading &&
        widget.session.vehicles.isNotEmpty) {
      started = true;
      workspace.initialize();
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(changed);
    for (final notifier in chromeScrollByTab.values) {
      notifier.dispose();
    }
    workspace.dispose();
    currency.dispose();
    super.dispose();
  }

  ValueNotifier<double> chromeScroll(int tab) =>
      chromeScrollByTab.putIfAbsent(tab, () => ValueNotifier<double>(0));

  Future<void> openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(
          session: widget.session,
          appearance: widget.appearance,
          currency: currency,
          mapConsent: widget.mapConsent,
          mapPlatform: widget.mapPlatform,
          onServiceInformation: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => MetaPage(workspace: workspace),
            ),
          ),
        ),
      ),
    );
    if (mounted) await workspace.foreground();
  }

  /// Vehicle switching lives here; the only refresh for the vehicle list is
  /// inside this sheet, so no second refresh competes with the page action.
  Future<void> openVehicleSheet() async {
    final id = await showMileafSheet<int>(
      context: context,
      title: '选择车辆',
      style: MileafSheetStyle.floating,
      builder: (_) => _VehicleSheet(
        session: widget.session,
        selectedId: workspace.selectedId,
      ),
    );
    if (id != null && mounted && id != workspace.selectedId) {
      workspace.select(id);
    }
  }

  /// An explicit drill-down from the overview. The entry's target and period
  /// win over whatever the statistics entry retained; no other main entry's
  /// period follows this jump.
  void openStatistics({
    int kind = 0,
    String? topic,
    StatisticsSelection selection = const StatisticsSelection(),
  }) {
    setState(() {
      statisticsEntry++;
      statisticsKind = kind;
      statisticsTopic = topic;
      statisticsSelection = selection;
      // kind=1 与显式 topic 都以嵌入专题打开统计 Tab；与根顶栏互斥（A15）。
      // 初始嵌入判定与页面 initialTopic 解析共用同一谓词，避免两份真值。
      statisticsEmbeddedTopic =
          statisticsInitialTopic(topic, kind) != 'overview';
      chromeScroll(3).value = 0;
      tab = 3;
    });
  }

  void record(String kind, int id) {
    if (kind == 'drive') {
      final fromWorkspace = ModalRoute.of(context)?.isCurrent ?? false;
      final performanceTrial = PerformanceTrace.start(
        PerformancePoint.driveClick,
      );
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => DriveDetailPage(
            workspace: workspace,
            performanceTrial: performanceTrial,
            id: id,
            mapConsent: widget.mapConsent,
            mapPlatform: widget.mapPlatform,
            onReturnToList: fromWorkspace
                ? () => setState(() => tab = 1)
                : null,
          ),
        ),
      );
      return;
    }
    openChargingDetail(
      context,
      workspace,
      currency,
      id,
      mapConsent: widget.mapConsent,
      mapPlatform: widget.mapPlatform,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: workspace,
    builder: (context, _) {
      if (widget.session.vehicles.isEmpty) {
        return VehiclePage(session: widget.session, onSettings: openSettings);
      }
      final selected = workspace.selectedId;
      if (selected == null) {
        return Scaffold(
          body: Center(
            child: MediaQuery.disableAnimationsOf(context)
                ? const Text('正在加载车辆…')
                : const CircularProgressIndicator(),
          ),
        );
      }
      final vehicle = widget.session.vehicles
          .where((v) => v.id == selected)
          .firstOrNull;
      if (vehicle == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            workspace.select(
              widget.session.vehicles.first.id,
              notice: '所选车辆已不可用，已重新选择',
            );
          }
        });
        return const Scaffold(body: Center(child: Text('正在恢复车辆选择')));
      }
      final modalCovered = !(ModalRoute.of(context)?.isCurrent ?? true);
      Widget topBar(String title) => MileafTopBar(
        title: title,
        vehicleName: vehicleName(vehicle),
        onVehicle: openVehicleSheet,
        onSettings: openSettings,
        forceSolid: modalCovered,
        scrollListenable: chromeScroll(tab),
      );
      if (readingVehicle != selected) {
        readingVehicle = selected;
        pages.clear();
        chargingFilter = ChargingFilter();
        statisticsKind = 0;
        statisticsTopic = null;
        statisticsSelection = const StatisticsSelection();
        statisticsEmbeddedTopic = false;
        for (final notifier in chromeScrollByTab.values) {
          notifier.dispose();
        }
        chromeScrollByTab.clear();
      }
      final page = switch (tab) {
        0 => OverviewPage(
          key: ValueKey('overview:$selected'),
          workspace: workspace,
          currency: currency,
          onStatistics: (kind, selection) => openStatistics(
            kind: kind == 'charging' ? 1 : 0,
            selection: selection,
          ),
          onInsight: (topic, selection) =>
              openStatistics(topic: topic, selection: selection),
          onRecord: record,
        ),
        1 => DrivesPage(
          key: ValueKey('drives:$selected'),
          workspace: workspace,
          onRecord: (id) => record('drive', id),
        ),
        2 => ChargingPage(
          key: ValueKey('charge:$selected'),
          workspace: workspace,
          currency: currency,
          filter: chargingFilter,
          onRecord: record,
        ),
        3 => StatisticsPage(
          onDrive: (id) => record('drive', id),
          initialKind: statisticsKind,
          initialTopic: statisticsTopic,
          initialSelection: statisticsSelection,
          currency: currency,
          key: ValueKey('statistics:$selected:$statisticsEntry'),
          workspace: workspace,
          onEmbeddedTopicChanged: (embedded) {
            if (statisticsEmbeddedTopic != embedded) {
              setState(() => statisticsEmbeddedTopic = embedded);
            }
          },
        ),
        _ => Center(child: Text('${['概览', '行程', '充电', '统计'][tab]}功能尚未交付')),
      };
      pages[tab] = page;
      final title = const ['概览', '行程', '充电', '统计'][tab];
      final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
      return Scaffold(
        extendBody: true,
        body: RootNavigationScope(
          child: Stack(
            fit: StackFit.expand,
            children: [
              NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification.depth != 0) return false;
                  // 只更新外壳的滚动值：外壳自己重建，页面与工作区不重建。
                  final notifier = chromeScroll(tab);
                  if (notifier.value != notification.metrics.pixels) {
                    notifier.value = notification.metrics.pixels;
                  }
                  return false;
                },
                child: IndexedStack(
                  index: tab,
                  children: [
                    for (var index = 0; index < 4; index++)
                      ReadingScope(
                        key: ValueKey('$selected:$index'),
                        active: index == tab,
                        child: TickerMode(
                          enabled: index == tab,
                          child: pages[index] ?? const SizedBox.shrink(),
                        ),
                      ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.topCenter,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // A15：统计嵌入专题自带顶栏，共用根顶栏互斥隐藏。
                    if (tab != 3 || !statisticsEmbeddedTopic) topBar(title),
                    MileafNoticeBanner(text: workspace.notice),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: keyboardOpen
            ? null
            : TickerMode(
                enabled: !modalCovered,
                child: MileafNavBar(
                  index: tab,
                  forceSolid: modalCovered,
                  onSelected: (index) {
                    if (index != tab) setState(() => tab = index);
                  },
                ),
              ),
      );
    },
  );
}

class _VehicleSheet extends StatelessWidget {
  const _VehicleSheet({required this.session, required this.selectedId});
  final SessionController session;
  final int? selectedId;

  /// P16：车辆行显示完整名称与「Model Y，尾号 0002」类区分信息（CP09.1 用逗号，
  /// 不用「·」拼接）；当前车辆尾部勾选；刷新车辆列表是弹层底部文字按钮。
  /// 刷新入口的 tooltip 与可见文字共用同一条文案（读屏不再朗读另一个短词）。
  static const _refreshLabel = '刷新车辆列表';

  static String _label(Vehicle vehicle) =>
      vehicle.name?.trim().isNotEmpty ?? false
      ? vehicle.name!.trim()
      : vehicleDistinction(vehicle) ?? '车辆 ${vehicle.id}';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (session.loading) const MileafProgressLine(),
          MileafGroupCard(
            clip: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, vehicle) in session.vehicles.indexed)
                  _VehicleRow(
                    label: _label(vehicle),
                    // 无名称时区分信息就是名称，不再重复第二行。
                    meta: vehicle.name?.trim().isNotEmpty ?? false
                        ? vehicleDistinction(vehicle)
                        : null,
                    selected: vehicle.id == selectedId,
                    bottomLine: index != session.vehicles.length - 1,
                    onTap: () => Navigator.pop(context, vehicle.id),
                  ),
              ],
            ),
          ),
          const SizedBox(height: MileafSpace.s8),
          Align(
            alignment: Alignment.centerLeft,
            // 既有的「刷新车辆」入口：仍是车辆列表唯一的刷新，改为 P16 的
            // 弹层底部文字按钮；D-AP07-10：语义（tooltip）与可见文字统一为
            // 「刷新车辆列表」，读屏不再朗读另一个短词。
            child: Tooltip(
              message: _refreshLabel,
              child: MileafButton(
                label: _refreshLabel,
                // CL14/MileafActionIcon：刷新配 refresh（图标只复述词义）。
                icon: MileafActionIcon.refresh,
                kind: MileafButtonKind.ghost,
                onPressed: session.loading
                    ? null
                    : () {
                        Navigator.pop(context);
                        session.loadVehicles();
                      },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// P11（Prism S15.6）：车辆弹层行 = 72 高 + 中性 mutedPlum 车辆底座
/// + 17 名称 + 13 区分信息；当前车辆整行用 accentSoft 面并在行尾给 check。
class _VehicleRow extends StatelessWidget {
  const _VehicleRow({
    required this.label,
    required this.meta,
    required this.selected,
    required this.bottomLine,
    required this.onTap,
  });

  final String label;
  final String? meta;
  final bool selected;
  final bool bottomLine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final detail = meta;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: detail == null
          ? (selected ? '$label，已选择' : label)
          : (selected ? '$label，$detail，已选择' : '$label，$detail'),
      excludeSemantics: true,
      child: Material(
        color: selected ? colors.accentSoft : colors.surface,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: MileafSpace.cardPad,
                  end: MileafSpace.s8,
                  top: MileafSpace.s12,
                  bottom: MileafSpace.s12,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: MileafSpace.rowMin - 2 * MileafSpace.s12,
                  ),
                  child: Row(
                    children: [
                      const MileafIconBadge(
                        MileafIconName.car,
                        hue: MileafHue.mutedPlum,
                      ),
                      const SizedBox(width: MileafSpace.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(label, style: type.body),
                            if (detail != null) ...[
                              const SizedBox(height: MileafSpace.inline2),
                              Text(
                                detail,
                                style: type.footnote.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (selected) ...[
                        const SizedBox(width: MileafSpace.s8),
                        MileafIcon(
                          MileafIconName.check,
                          size: MileafIconMetrics.nav,
                          color: colors.accentStrong,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (bottomLine)
                PositionedDirectional(
                  start:
                      MileafSpace.cardPad +
                      MileafSpace.iconBase +
                      MileafSpace.s12,
                  end: 0,
                  bottom: 0,
                  child: Container(
                    height: MileafStroke.painted,
                    color: colors.line,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
