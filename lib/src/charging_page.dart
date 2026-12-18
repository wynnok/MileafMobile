import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'charging_cost.dart';
import 'copy/dates.dart' as copy;
import 'copy/durations.dart' as copy;
import 'copy/page_actions.dart' as copy_actions;
import 'copy/records.dart' as records;
import 'copy/missing_costs.dart' as cost_copy;
import 'copy/messages.dart' as messages;
import 'copy/state_feedback.dart' as state_feedback;
import 'copy/terms.dart' as terms;

import 'design/components/components.dart';
import 'design/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';

import 'charging_contract.g.dart' as dto;
import 'charging_experience_contract.g.dart' as expanded;
import 'charging_method.dart';
import 'charging_statistics_contract.g.dart' as legacy;
import 'overview_contract.g.dart' as overview;
import 'reading_scope.dart';
import 'session.dart';
import 'statistics_period.dart';
import 'workspace.dart';
import 'currency.dart';

/// A server cursor that never advances would page forever; the ledger keeps
/// what it already read and reports it with the shared CP07 pagination message
/// instead of blaming the contract version.

/// 充电地点行的稳定 key：页面与测试共用同一拼装，避免字符串四处漂移。
Key chargingLocationKey(Object locationId) =>
    ValueKey('charging-location-$locationId');

class ChargingFilter {
  StatisticsSelection selection = const StatisticsSelection.records();
}

bool supportsChargingRecords(Map<String, dynamic> meta) {
  final version = meta['version'];
  final parts = version is String
      ? RegExp(r'^(\d+)\.(\d+)\.(\d+)$').firstMatch(version)
      : null;
  final capability = meta['charging_experience'];
  return parts != null &&
      (int.parse(parts[1]!) > 0 || int.parse(parts[2]!) >= 2) &&
      capability is Map &&
      capability['contract_version'] == 'charging-experience-v1' &&
      capability['fields'] is Map;
}

/// A frozen statistics query opening the existing charging ledger.
class ChargingEntry {
  const ChargingEntry({
    required this.from,
    required this.to,
    this.sourceMetric,
    this.chartBasis,
    this.chargingType,
    this.locationId,
    this.locationName,
  });
  final DateTime from, to;
  final String? sourceMetric, chartBasis;
  final String? chargingType, locationId, locationName;
}

class ChargingPage extends StatefulWidget {
  const ChargingPage({
    super.key,
    required this.workspace,
    required this.currency,
    this.onRecord,
    this.initialEntry,
    this.topBar,
    required this.filter,
  });
  final VehicleWorkspace workspace;
  final CurrencySettings currency;
  final ChargingFilter filter;
  final ChargingEntry? initialEntry;
  final void Function(String kind, int id)? onRecord;
  final Widget? topBar;
  @override
  State<ChargingPage> createState() => _ChargingPageState();
}

class _ChargingPageState extends State<ChargingPage>
    with
        WidgetsBindingObserver,
        ReadingLifecycle<ChargingPage>,
        CostAwareReading<ChargingPage> {
  final items = <dto.ChargingSession>[];
  String? next, error;
  bool loading = false, loaded = false, failedMore = false;

  /// 当最近一次成功读取的 `checkedAt`：失败且有已读页时，CP07 的「失败有旧
  /// 数据」用它说明当前显示的是什么时候的数据。
  DateTime? listCheckedAt;

  /// Set when a revalidation was cut short because the ledger stopped being
  /// visible. The records already on screen keep their range and cursor, and
  /// the whole read range is checked again on the next visible frame.
  bool revalidatePending = false;
  int revision = 0;
  int loadedPages = 0;
  int sequence = 0;
  int statsSequence = 0, capabilitySequence = 0;
  int locationSequence = 0, activeSequence = 0;
  int vehicleStateSequence = 0;
  bool expandedAvailable = false, statsLoading = false;
  bool costSupported = false, costSheetOpen = false;
  bool recordsOnly = false;
  bool capabilityChecked = false;
  bool locationsLoading = false;
  bool locationFailedMore = false;
  String? statsError, capabilityError;
  String? locationError, locationCursor, locationName;
  final locations = <expanded.ChargingLocation>[];
  final activeItems = <dto.ChargingSession>[];
  String? activeError;

  /// Latest `state.value` from `/vehicles/{id}/summary`; null means unknown.
  String? vehicleState;
  final search = TextEditingController();
  final scroll = ScrollController();
  String searchTerm = '', chargeType = 'all', costStatus = 'all';
  String sort = 'ended_desc';
  String? locationId;

  /// 账目卡缺费入口派生的列表视图：只改列表条件（费用未知），统计口径、
  /// 期间、地点、类型与归期都沿用当前窗口，返回时账目无需重取。
  bool missingOnly = false;
  StatisticsWindow? _missingWindow;
  double? _ledgerOffset;
  // Keep the query bound to the tapped bucket, including a partial last day.
  StatisticsWindow? selectedDay;
  int chartMetric = 0;

  /// Calendar date of the bucket the owner picked. The chart re-resolves it
  /// against the buckets it is given, so a refresh keeps the point by date and
  /// only an explicit condition change drops it.
  DateTime? chartDayAt;
  StatisticsSelection get selection => widget.filter.selection;
  int? matchedSessions;
  String? statsKey, locationsKey;
  DateTime? statsCheckedAt, locationsCheckedAt;
  expanded.ChargingStats? expandedStats;
  legacy.ChargingStats? legacyStats;
  late DateTime from, to;

  /// Identity of the records on screen: the range start and page size. The
  /// open end of a relative window follows the clock, so it is freshness, not
  /// reading identity — a revalidation keeps the pages already read.
  ({String from, String limit})? listRange;
  ({String from, String limit}) get _range {
    final query = listQuery();
    return (from: query['from']!, limit: query['limit']!);
  }

  @override
  VehicleWorkspace get workspace => widget.workspace;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    workspace.addListener(contextChanged);
    workspace.addCostReader(refreshCost);
    initCostReading();
    revision = workspace.revision;
    _owner = workspace.session.current;
    _vehicle = workspace.selectedId;
    _zone = workspace.calendar?.identifier;
    interval();
    final entry = widget.initialEntry;
    if (entry != null) {
      from = entry.from;
      to = entry.to;
      chargeType = entry.chargingType ?? 'all';
      locationId = entry.locationId;
      locationName = entry.locationName;
      recordsOnly = true;
    } else {
      load();
    }
    loadCapability();
  }

  /// Set when the vehicle/session/calendar context changed while this tab was
  /// hidden or covered by a record detail: the stale reading state is dropped
  /// at once, the reads wait until the ledger is visible again.
  bool deferredContext = false;

  @override
  bool get readingDeferred => super.readingDeferred || deferredContext;

  SiteSession? _owner;
  int? _vehicle;
  String? _zone;

  String? get chartBasis => widget.initialEntry?.chartBasis;
  void contextChanged() {
    if (chartBasis != null) return;
    if (!mounted ||
        revision == workspace.revision ||
        workspace.calendar == null) {
      return;
    }
    revision = workspace.revision;
    // A rebuilt context reads from scratch; a note from an interrupted read on
    // the old context must not force a second pass.
    revalidatePending = false;
    final owner = workspace.session.current, vehicle = workspace.selectedId;
    // A vehicle, site or session change has no reading context to keep. A
    // calendar change only invalidates the window-bound queries and cursors;
    // the owner's legal conditions and chosen dates stay as they were.
    final reset = owner != _owner || vehicle != _vehicle;
    _owner = owner;
    _vehicle = vehicle;
    _missingWindow = null;
    _ledgerOffset = null;
    if (_zone != workspace.calendar?.identifier) {
      _zone = workspace.calendar?.identifier;
      chartDayAt = null;
      if (selectedDay != null) {
        selectedDay = null;
        recordsOnly = false;
      }
    }
    interval();
    items.clear();
    next = null;
    loaded = false;
    loadedPages = 0;
    listRange = null;
    expandedStats = null;
    legacyStats = null;
    statsKey = null;
    locationsKey = null;
    statsSequence++;
    locationSequence++;
    activeSequence++;
    vehicleStateSequence++;
    activeItems.clear();
    vehicleState = null;
    locations.clear();
    locationCursor = null;
    matchedSessions = null;
    if (!reset &&
        selectedDay != null &&
        (selectedDay!.from.isBefore(from) || !selectedDay!.from.isBefore(to))) {
      selectedDay = null;
    }
    if (reset) {
      expandedAvailable = false;
      costSupported = false;
      recordsOnly = false;
      missingOnly = false;
      capabilityChecked = false;
      locationId = null;
      locationName = null;
      selectedDay = null;
      search.clear();
      searchTerm = '';
      chargeType = 'all';
      costStatus = 'all';
      sort = 'ended_desc';
      chartDayAt = null;
    }
    if (!readingVisible) {
      deferredContext = true;
      // The rebuild below refetches every charge-derived resource, so the fee
      // revision is settled here rather than forcing a second pass.
      consumeCost();
      return;
    }
    deferredContext = false;
    consumeCost();
    load();
    loadCapability();
  }

  void interval() {
    if (missingOnly && _missingWindow != null) return;
    if (chartBasis != null) {
      from = widget.initialEntry!.from;
      to = widget.initialEntry!.to;
      return;
    }
    final window = selection.recordsWindow(
      workspace.calendar!,
      workspace.session.now(),
    );
    from = window.from;
    to = window.to;
  }

  @override
  void dispose() {
    sequence++;
    statsSequence++;
    capabilitySequence++;
    locationSequence++;
    activeSequence++;
    vehicleStateSequence++;
    search.dispose();
    scroll.dispose();
    workspace.removeListener(contextChanged);
    workspace.removeCostReader(refreshCost);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> loadCapability({
    bool force = false,
    bool refreshData = true,
  }) async {
    final owner = workspace.session.current;
    final vehicle = workspace.selectedId;
    if (owner == null || vehicle == null) return;
    final attempt = ++capabilitySequence;
    var available = expandedAvailable;
    var costAvailable = costSupported;
    var recognized = capabilityChecked;
    String? failure;
    try {
      final meta = await workspace.cache.get(owner, 'meta', force: force);
      final version = meta.body['version'];
      costAvailable = supportsChargingCost(version);
      recognized =
          version is String && RegExp(r'^\d+\.\d+\.\d+$').hasMatch(version);
      available = supportsChargingRecords(meta.body);
    } catch (_) {
      failure = '无法更新站点能力；已有记录仍可查看';
    }
    if (!mounted ||
        attempt != capabilitySequence ||
        !workspace.session.isCurrent(owner) ||
        workspace.selectedId != vehicle) {
      return;
    }
    if (!readingPresent && !costSheetOpen) {
      return;
    }
    final changed = available != expandedAvailable;
    setState(() {
      expandedAvailable = available;
      costSupported = costAvailable;
      capabilityChecked = recognized;
      capabilityError = failure;
    });
    if (widget.initialEntry != null && !available) {
      setState(() {
        items.clear();
        next = null;
        loaded = false;
        error = '${messages.unsupportedMessage('按结束日筛选')}，请更新能力后重试';
      });
      return;
    }
    if (changed) {
      next = null;
      items.clear();
      loaded = false;
      // The old page range belonged to the previous contract; re-read from the
      // first page rather than replaying it with the new one.
      loadedPages = 0;
      listRange = null;
      activeSequence++;
      locationSequence++;
      activeItems.clear();
      vehicleState = null;
      vehicleStateSequence++;
      locations.clear();
      locationCursor = null;
      matchedSessions = null;
      selectedDay = null;
      if (!available) {
        recordsOnly = false;
        missingOnly = false;
        _missingWindow = null;
        _ledgerOffset = null;
        locationId = null;
        locationName = null;
        search.clear();
        searchTerm = '';
        chargeType = 'all';
        costStatus = 'all';
        sort = 'ended_desc';
      }
      if (refreshData) load(force: true);
    }
    if (refreshData && mounted && attempt == capabilitySequence && recognized) {
      await Future.wait([
        loadStats(),
        if (available) loadLocations(),
        if (available && widget.initialEntry == null) loadActive(),
      ]);
    }
  }

  /// 列表条件里的费用口径。缺费视图由账目卡的覆盖数派生，只改写列表条件；
  /// [queryFilters]（统计、地点、进行中）仍按用户选定的口径。
  String get _listCostStatus => missingOnly ? 'unknown' : costStatus;

  /// 列表与统计只差费用条件这一个字段；两者共用一条拼装，避免口径漂移。
  Map<String, String> get listFilters => _filters(cost: _listCostStatus);

  Map<String, String> get queryFilters => _filters(cost: costStatus);

  Map<String, String> _filters({required String cost}) => {
    if (expandedAvailable && searchTerm.isNotEmpty) 'query': searchTerm,
    if (expandedAvailable && chargeType != 'all') 'charging_type': chargeType,
    if (expandedAvailable && cost != 'all') 'cost_status': cost,
    if (expandedAvailable && locationId != null) 'location_id': locationId!,
  };

  bool get hasFilters =>
      searchTerm.isNotEmpty ||
      chargeType != 'all' ||
      costStatus != 'all' ||
      locationId != null ||
      missingOnly;

  void clearFilters() {
    search.clear();
    chargeType = 'all';
    costStatus = 'all';
    missingOnly = false;
    locationId = null;
    locationName = null;
    sort = 'ended_desc';
    applyFilters();
  }

  Map<String, String> get sharedQuery => {
    'from': from.toIso8601String(),
    'to': to.toIso8601String(),
    'tz': workspace.calendar!.identifier,
    'time_basis': 'ended_at',
    ...queryFilters,
  };

  Map<String, String> listQuery({String? cursor}) {
    final window = missingOnly ? _missingWindow : selectedDay;
    return {
      'from': (window?.from ?? from).toIso8601String(),
      'to': (window?.to ?? to).toIso8601String(),
      'limit': '20',
      if (expandedAvailable) ...{
        'tz': workspace.calendar!.identifier,
        'time_basis': chartBasis ?? 'ended_at',
        'sort': chartBasis == 'started_at' ? 'started_desc' : sort,
        ...listFilters,
      },
      'cursor': ?cursor,
    };
  }

  void applyFilters({StatisticsSelection? dates}) {
    _ledgerOffset = null;
    if (dates != null || !missingOnly) _missingWindow = null;
    final force = dates?.period == StatisticsPeriod.custom;
    setState(() {
      if (dates == null) {
        searchTerm = search.text.trim();
      } else {
        widget.filter.selection = dates;
        interval();
      }
      activeError = null;
      listRange = null;
      loadedPages = 0;
      selectedDay = null;
      next = null;
      locationCursor = null;
      locations.clear();
      expandedStats = null;
      legacyStats = null;
      statsKey = null;
      locationsKey = null;
      items.clear();
      activeItems.clear();
      matchedSessions = null;
      loaded = false;
      chartDayAt = null;
    });
    load(force: force);
    loadStats(force: force);
    loadLocations(force: force);
    loadActive(force: force);
  }

  /// `is_active` only means the upstream charging process has no end time yet
  /// (an offline mid-charge session keeps it open). Only the vehicle's own
  /// state may claim "正在充电"; anything else keeps the row hidden.
  bool get activeConfirmed => vehicleState == 'charging';

  /// Reads the vehicle state shared with the overview page. Failure keeps
  /// [vehicleState] null: without proof the row stays hidden.
  Future<void> loadVehicleState({bool force = false}) async {
    final owner = workspace.session.current;
    final vehicle = workspace.selectedId;
    final calendar = workspace.calendar;
    if (owner == null || vehicle == null || calendar == null) return;
    final attempt = ++vehicleStateSequence;
    String? value;
    try {
      final result = await workspace.cache.get(
        owner,
        'vehicles/$vehicle/summary',
        query: {'tz': calendar.identifier},
        force: force,
      );
      final decoded = overview.Summary.fromJson(result.body);
      if (decoded.vehicle.id != vehicle) throw const FormatException();
      value = decoded.state?.value;
    } catch (_) {
      value = null;
    }
    if (!mounted ||
        attempt != vehicleStateSequence ||
        !workspace.session.isCurrent(owner) ||
        workspace.selectedId != vehicle) {
      return;
    }
    if (value != vehicleState) setState(() => vehicleState = value);
  }

  Future<void> loadActive({bool force = false}) async {
    if (chartBasis != null) return;
    final owner = workspace.session.current;
    final vehicle = workspace.selectedId;
    if (!expandedAvailable || owner == null || vehicle == null) return;
    final attempt = ++activeSequence;
    if (!from.isBefore(to)) {
      setState(activeItems.clear);
      return;
    }
    await loadVehicleState(force: force);
    if (!mounted ||
        !readingPresent ||
        attempt != activeSequence ||
        !workspace.session.isCurrent(owner) ||
        workspace.selectedId != vehicle) {
      return;
    }
    try {
      final result = await workspace.cache.get(
        owner,
        'vehicles/$vehicle/charging-sessions',
        query: {
          ...sharedQuery,
          'time_basis': 'started_at',
          'sort': 'started_desc',
          'limit': '20',
        },
        force: force,
      );
      final page = expanded.ChargingSessionPage.fromJson(result.body);
      final legacyPage = dto.ChargingSessionPage.fromJson(result.body);
      if (!mounted ||
          attempt != activeSequence ||
          !workspace.session.isCurrent(owner) ||
          workspace.selectedId != vehicle) {
        return;
      }
      final activeIds = page.items
          .where((item) => item.isActive)
          .map((item) => item.id)
          .toSet();
      setState(() {
        activeItems
          ..clear()
          ..addAll(
            legacyPage.items.where((item) => activeIds.contains(item.id)),
          );
        activeError = null;
      });
    } catch (_) {
      if (mounted &&
          attempt == activeSequence &&
          workspace.session.isCurrent(owner) &&
          workspace.selectedId == vehicle) {
        setState(() => activeError = messages.readFailedMessage('进行中的充电'));
      }
    }
  }

  Future<void> loadLocations({bool more = false, bool force = false}) async {
    if (chartBasis != null) return;
    final owner = workspace.session.current;
    final vehicle = workspace.selectedId;
    if (!expandedAvailable || owner == null || vehicle == null) return;
    if (more && (locationsLoading || locationCursor == null)) return;
    final attempt = ++locationSequence;
    if (!from.isBefore(to) || to.difference(from) > const Duration(days: 730)) {
      setState(() {
        locations.clear();
        locationCursor = null;
        locationsLoading = false;
        locationError = !from.isBefore(to) ? null : '充电地点最长支持 730 天的区间';
      });
      return;
    }
    final cursor = more ? locationCursor : null;
    final key = Uri(queryParameters: sharedQuery).query;
    setState(() {
      if (!more && locationsKey != key) {
        locations.clear();
        locationCursor = null;
      }
      locationsLoading = true;
      locationError = null;
      locationFailedMore = more;
    });
    try {
      final result = await workspace.cache.get(
        owner,
        'vehicles/$vehicle/charging-locations',
        query: {...sharedQuery, 'limit': '20', 'cursor': ?cursor},
        force: force,
      );
      final page = expanded.ChargingLocationPage.fromJson(result.body);
      if (!mounted ||
          attempt != locationSequence ||
          !workspace.session.isCurrent(owner) ||
          workspace.selectedId != vehicle) {
        return;
      }
      setState(() {
        if (!more) locations.clear();
        final ids = locations.map((location) => location.locationId).toSet();
        locations.addAll(page.items.where((item) => ids.add(item.locationId)));
        locationCursor = page.nextCursor;
        locationsKey = key;
        locationsCheckedAt = result.checkedAt;
        if (more && page.nextCursor != null && page.nextCursor == cursor) {
          locationError = messages.paginationFailedMessage('地点');
        }
      });
    } catch (_) {
      if (mounted &&
          attempt == locationSequence &&
          workspace.session.isCurrent(owner) &&
          workspace.selectedId == vehicle) {
        final hadSnapshot = locationsKey == key && locationsCheckedAt != null;
        setState(
          () => locationError = hadSnapshot
              ? messages.staleMessage(
                  workspace.calendar!.local(locationsCheckedAt!),
                  workspace.calendar!.local(workspace.session.now()),
                )
              : messages.readFailedMessage('充电地点'),
        );
      }
    } finally {
      if (mounted && attempt == locationSequence) {
        setState(() => locationsLoading = false);
      }
    }
  }

  Future<void> loadStats({bool force = false}) async {
    if (chartBasis != null) return;
    final owner = workspace.session.current;
    final vehicle = workspace.selectedId;
    if (owner == null || vehicle == null) return;
    final attempt = ++statsSequence;
    final useExpanded = expandedAvailable;
    final statsQuery = {
      'kind': 'charging',
      'bucket': 'day',
      'from': from.toIso8601String(),
      'to': (missingOnly ? _missingWindow?.to ?? to : to).toIso8601String(),
      'tz': workspace.calendar!.identifier,
      if (useExpanded) 'time_basis': 'ended_at',
      ...queryFilters,
    };
    final key = Uri(queryParameters: statsQuery).query;
    if (!from.isBefore(to) || to.difference(from) > const Duration(days: 730)) {
      setState(() {
        expandedStats = null;
        legacyStats = null;
        statsLoading = false;
        statsError = !from.isBefore(to) ? null : '统计最长支持 730 天，请缩短时间段';
      });
      return;
    }
    setState(() {
      if (statsKey != key) {
        expandedStats = null;
        legacyStats = null;
      }
      statsLoading = true;
      statsError = null;
    });
    try {
      final result = await workspace.cache.get(
        owner,
        'vehicles/$vehicle/stats',
        query: statsQuery,
        force: force,
      );
      final value = useExpanded
          ? expanded.ChargingStats.fromJson(result.body)
          : legacy.ChargingStats.fromJson(result.body);
      if (!mounted ||
          attempt != statsSequence ||
          !workspace.session.isCurrent(owner) ||
          workspace.selectedId != vehicle) {
        return;
      }
      setState(() {
        expandedStats = value is expanded.ChargingStats ? value : null;
        legacyStats = value is legacy.ChargingStats ? value : null;
        statsKey = key;
        statsCheckedAt = result.checkedAt;
      });
    } catch (_) {
      if (mounted &&
          attempt == statsSequence &&
          workspace.session.isCurrent(owner) &&
          workspace.selectedId == vehicle) {
        final hadSnapshot = statsKey == key && statsCheckedAt != null;
        setState(
          () => statsError = hadSnapshot
              ? messages.staleMessage(
                  workspace.calendar!.local(statsCheckedAt!),
                  workspace.calendar!.local(workspace.session.now()),
                )
              : messages.readFailedMessage('充电统计'),
        );
      }
    } finally {
      if (mounted && attempt == statsSequence) {
        setState(() => statsLoading = false);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (readingVisible && state == AppLifecycleState.resumed) foreground();
  }

  @override
  Future<void> resumeReading() => foreground();

  Future<void> foreground() async {
    final changed = await workspace.foreground();

    // The owner may have hidden the ledger or opened a detail while the
    // calendar was read; then this pass must not start reads behind them.
    if (!mounted || !readingPresent) return;
    if (chartBasis != null && revision != workspace.revision) return;
    // Work deferred while hidden runs first: a dropped context is rebuilt from
    // scratch, a deferred fee refresh revalidates the pages already read.
    if (deferredContext) {
      deferredContext = false;
      revalidatePending = false;
      consumeCost();
      await Future.wait([load(), loadCapability()]);
      return;
    }
    if (costPending) {
      final owner = workspace.session.current;
      final vehicle = workspace.selectedId;
      final range = _range;
      // The fee is pending while the site may also have changed capability;
      // check that first so the revalidation never speaks for an old contract.
      await loadCapability(refreshData: false);
      if (!mounted ||
          (!readingPresent && !costSheetOpen) ||
          !identical(workspace.session.current, owner) ||
          workspace.selectedId != vehicle ||
          _range != range) {
        return;
      }
      final refreshed = await _refreshCostData();
      if (mounted && refreshed) consumeCost();
      return;
    }
    if (revalidatePending) {
      // A read cut short by hiding still owes the whole range the owner read.
      revalidatePending = false;
      interval();
      final previous = listRange;
      final same = previous != null && previous == _range;
      await Future.wait([
        load(preservePages: same),
        loadStats(),
        if (expandedAvailable) loadLocations(),
        if (expandedAvailable) loadActive(),
      ]);
      return;
    }
    if (changed) return;
    final session = workspace.session.current;
    final vehicle = workspace.selectedId;
    if (session == null || vehicle == null) return;
    final range = _range;
    await loadCapability(refreshData: false);
    if (!mounted ||
        _range != range ||
        (!readingPresent && !costSheetOpen) ||
        !workspace.session.isCurrent(session) ||
        workspace.selectedId != vehicle) {
      return;
    }
    final owner = workspace.session.current;
    final cached = owner == null
        ? null
        : workspace.cache.peek(
            owner,
            'vehicles/${workspace.selectedId}/charging-sessions',
            listQuery(),
          );
    if (cached?.validUntil.isAfter(workspace.session.now()) ?? false) {
      await Future.wait([
        if (!loaded) load(),
        loadStats(),
        if (expandedAvailable) loadLocations(),
        if (expandedAvailable) loadActive(),
      ]);
      return;
    }
    interval();
    final previous = listRange;
    final same = previous != null && previous == _range;
    await Future.wait([
      load(preservePages: same),
      loadStats(),
      if (expandedAvailable) loadLocations(),
      if (expandedAvailable) loadActive(),
    ]);
  }

  Future<void> refreshAll() async {
    final owner = workspace.session.current;
    final vehicle = workspace.selectedId;
    if (owner == null || vehicle == null) return;
    interval();
    await loadCapability(force: true, refreshData: false);
    if (!mounted ||
        (!readingPresent && !costSheetOpen) ||
        !workspace.session.isCurrent(owner) ||
        workspace.selectedId != vehicle) {
      return;
    }
    await Future.wait([
      load(force: true),
      loadStats(force: true),
      if (expandedAvailable) loadLocations(force: true),
      if (expandedAvailable) loadActive(force: true),
    ]);
  }

  Future<bool> refreshCost() async {
    // A hidden ledger, or one covered by a record detail, keeps its snapshot
    // and revalidates the pages already read on its next visible frame. The
    // fee sheet is this page's own reading context, so that one refreshes
    // inline and can report its real result instead of a deferral.
    if (!readingVisible && !costSheetOpen) {
      deferCost();
      return false;
    }
    final refreshed = await _refreshCostData();
    if (refreshed) consumeCost();
    return refreshed;
  }

  Future<bool> _refreshCostData() async {
    await Future.wait([
      load(force: true, preservePages: true),
      loadStats(force: true),
      if (expandedAvailable) loadLocations(force: true),
    ]);
    return error == null && statsError == null && locationError == null;
  }

  Future<void> load({
    bool more = false,
    bool force = false,
    bool preservePages = false,
  }) async {
    if (widget.initialEntry != null && !expandedAvailable) {
      await loadCapability(force: force);
      return;
    }
    if (more && (loading || next == null)) return;
    if (!more && force && !preservePages) {
      next = null;
    }
    if (!from.isBefore(to)) {
      sequence++;
      setState(() {
        error = '日期区间尚无已发生时间，请调整日期';
        loading = false;
      });
      return;
    }
    final session = workspace.session.current;
    final id = workspace.selectedId;
    if (session == null || id == null) return;
    final attempt = ++sequence;
    final cursor = more ? next : null;
    final range = _range;
    // One fixed query snapshot per read: a page that arrives late must never
    // append its cursor to conditions the owner changed in the meantime.
    final requested = listQuery();
    setState(() {
      loading = true;
      error = null;
      failedMore = more;
    });
    bool current() =>
        mounted &&
        attempt == sequence &&
        workspace.session.isCurrent(session) &&
        workspace.selectedId == id;
    bool owned() => current() && mapEquals(listQuery(), requested);
    try {
      final page = <dto.ChargingSession>[];
      String? following = cursor;
      int? matched;
      var pages = 0;
      final targetPages = preservePages
          ? (loadedPages < 1 ? 1 : loadedPages)
          : 1;
      final visited = <String?>{};
      var stalled = false;
      var interrupted = false;
      do {
        if (!visited.add(following)) {
          stalled = true;
          break;
        }
        final value = await workspace.cache.get(
          session,
          'vehicles/$id/charging-sessions',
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
        final decoded = dto.ChargingSessionPage.fromJson(value.body);
        listCheckedAt = value.checkedAt;
        matched = expandedAvailable
            ? expanded.ChargingSessionPage.fromJson(value.body).matchedSessions
            : null;
        page.addAll(decoded.items);
        following = decoded.nextCursor;
        pages++;
      } while (preservePages && pages < targetPages && following != null);
      if (!current()) return;
      if (interrupted) {
        // Keep the pages, their cursor and their range exactly as they were;
        // the abandoned read is retried when the ledger is visible again. An
        // interrupted "load more" leaves no failure for the retry action.
        if (more) {
          failedMore = false;
        } else {
          revalidatePending = true;
        }
        return;
      }
      if (stalled) {
        // A cursor that stops advancing cannot rebuild the range the owner
        // read, so the visible pages and their cursor stay exactly as they
        // were instead of being replaced by a truncated list.
        setState(() {
          error = messages.paginationFailedMessage('充电');
          failedMore = false;
        });
        return;
      }
      setState(() {
        if (!more) items.clear();
        final ids = items.map((v) => v.id).toSet();
        for (final v in page) {
          if (ids.add(v.id)) items.add(v);
        }
        next = following;
        loadedPages = more ? loadedPages + pages : pages;
        listRange = range;
        matchedSessions = matched;
        if (more && following != null && following == cursor) {
          error = messages.paginationFailedMessage('充电');
          failedMore = false;
        }
        loaded = true;
        if (!more) revalidatePending = false;
      });
    } catch (e) {
      if (e is BusinessFailure &&
          e.status == 404 &&
          mounted &&
          workspace.session.isCurrent(session) &&
          workspace.selectedId == id) {
        await workspace.session.loadVehicles();
      }
      if (mounted &&
          attempt == sequence &&
          workspace.session.isCurrent(session) &&
          workspace.selectedId == id) {
        final clock = workspace.calendar!.local(workspace.session.now());
        final snapshot = items.isNotEmpty && listCheckedAt != null;
        setState(() {
          error = e is FormatException
              ? messages.versionIncompatibleMessage()
              : e is ApiFailure
              ? e.message
              : messages.readFailedMessage('充电记录');
          if (snapshot) {
            error = messages.staleMessage(
              workspace.calendar!.local(listCheckedAt!),
              clock,
            );
          }
          if (!more) revalidatePending = false;
        });
      }
    } finally {
      if (mounted && attempt == sequence) setState(() => loading = false);
    }
  }

  /// Manual retry of a failed read. A failed extra page keeps its own cursor;
  /// a failed revalidation keeps the range and pages already read instead of
  /// collapsing the ledger back to the first page.
  Future<void> retryLoad() async {
    if (failedMore) {
      await load(more: true, force: true);
      return;
    }
    await load(force: true, preservePages: listRange == _range);
  }

  String number(num? v, String unit) => v == null ? '—' : '${decimal(v)} $unit';
  DateTime get _today => workspace.calendar!.local(workspace.session.now());
  String recordDay(DateTime value) =>
      // CP04 DF1：记录日走共享格式化器，页面不自拼。
      copy.formatDay(workspace.calendar!.local(value), _today);

  DateTime recordTime(dto.ChargingSession value) =>
      expandedAvailable && chartBasis != 'started_at'
      ? value.endedAt ?? value.startedAt
      : value.startedAt;

  void showDay(StatisticsWindow? day) {
    setState(() {
      selectedDay = day;
      if (day != null) recordsOnly = true;
      next = null;
      matchedSessions = null;
      items.clear();
      loaded = false;
    });
    if (day != null) scrollToTop();
    load();
  }

  /// 回到顶部：先同步跳到 0，再等这一帧结束后兜底一次。内容模式切换会让
  /// 页面骤然变短，若等到下一帧才收敛位置，视口会在布局阶段因夹紧而发出滚动
  /// 通知，外层外壳的滚动监听因此会在布局中被唤醒（「Build scheduled during
  /// frame」）。先跳再换内容就不会走到那条路径。
  void scrollToTop() {
    if (scroll.hasClients && scroll.offset > 0) scroll.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients && scroll.offset > 0) scroll.jumpTo(0);
    });
  }

  /// 同一完整统计下的未记录费用次数：已完成的充电次数减去有费用记录的次数。
  /// 0 元是真实的已记录费用，进行中的充电不在已完成次数里；没有可靠统计时
  /// 返回 null，绝不猜数量。
  int? get _missingCosts {
    if (!expandedAvailable || chartBasis != null) return null;
    // 只有「全部费用」口径的账目卡拥有该期间的完整覆盖数。
    if (costStatus != 'all') return null;
    final stats = expandedStats;
    if (stats == null) return null;
    final echo = stats.query;
    final filters = echo.filters;
    final applied = queryFilters;
    final end = echo.to;
    if (echo.timeBasis != 'ended_at' ||
        echo.tz != workspace.calendar?.identifier ||
        echo.from != from ||
        end == null ||
        !end.isAfter(from) ||
        end.isAfter(to) ||
        filters.costStatus != null ||
        filters.chargingType != applied['charging_type'] ||
        filters.locationId != applied['location_id'] ||
        (filters.query ?? '') !=
            searchTerm.trim().replaceAll(RegExp(r'\s+'), ' ') ||
        stats.totals.costKnownSessions < 0) {
      return null;
    }
    final count = stats.totals.sessions - stats.totals.costKnownSessions;
    return count > 0 ? count : null;
  }

  /// 账目卡缺费入口：只换列表条件，期间、地点、类型与归期沿用当前窗口；
  /// 统计不重取，返回时账目卡与「最近充电」原样恢复。
  void _openMissingCosts() {
    final stats = expandedStats;
    if (missingOnly || stats == null || _missingCosts == null) return;
    _ledgerOffset = scroll.hasClients ? scroll.offset : 0;
    _missingWindow = StatisticsWindow(
      from,
      to,
      'day',
    ).capped(stats.query.from, stats.query.to);
    setState(() {
      missingOnly = true;
      recordsOnly = true;
      next = null;
      matchedSessions = null;
      items.clear();
      loaded = false;
      loadedPages = 0;
      listRange = null;
    });
    scrollToTop();
    load();
  }

  /// 查找缺费是只读操作，与单笔补录资格分开。
  Widget _missingAction(int count, {required bool solid}) {
    final label = cost_copy.missingCostsCount(count);
    return Semantics(
      key: const ValueKey('charging-missing-costs'),
      container: true,
      button: true,
      label: cost_copy.missingCostsAction(count),
      excludeSemantics: true,
      onTap: _openMissingCosts,
      child: solid
          ? MileafFocusPill.action(
              label: label,
              icon: MileafIconName.wallet,
              onPressed: _openMissingCosts,
            )
          : TextButton.icon(
              onPressed: _openMissingCosts,
              icon: MileafIcon(
                MileafIconName.wallet,
                size: MileafIconMetrics.inline,
                color: context.colors.accentStrong,
              ),
              label: Text(label),
            ),
    );
  }

  Widget _accountCard(expanded.ChargingStats stats) {
    final total = stats.totals;
    final range = StatisticsWindow(from, to, 'day')
        .capped(stats.query.from, stats.query.to)
        .range(workspace.calendar!, workspace.session.now());
    final missing = total.cost == null || total.costKnownSessions == 0;
    final costHue = MileafDataDomain.cost.hue;
    final count = _missingCosts;
    final energy = total.energyKnownSessions == 0
        ? '—'
        : '${decimal(total.energyAddedKwh)} kWh';
    return Padding(
      padding: EdgeInsets.fromLTRB(
        MileafLayout.pageInset(context),
        MileafSpace.s4,
        MileafLayout.pageInset(context),
        0,
      ),
      child: MileafModuleCard.focused(
        hue: missing ? null : costHue,
        padding: const EdgeInsets.all(MileafSpace.cardPad),
        child: Builder(
          builder: (context) {
            final colors = context.colors;
            final type = context.type;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MileafPeriodHeader(
                  label: terms.recordedCost,
                  range: range,
                  leading: MileafIcon(
                    MileafIconName.wallet,
                    size: MileafIconMetrics.cardIcon,
                    color: colors.textMuted,
                  ),
                ),
                const SizedBox(height: MileafSpace.s12),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: MileafSpace.s8,
                  runSpacing: MileafSpace.s4,
                  children: [
                    MetricBlock(
                      value: missing
                          ? null
                          : widget.currency.amountValue(total.cost),
                      note: widget.currency.amountNote,
                      scale: MetricValueScale.display,
                      semanticLabel: missing
                          ? cost_copy.missingCostsTitle
                          : '${terms.recordedCost} ${widget.currency.amountValue(total.cost)} ${widget.currency.amountNote ?? ''}'
                                .trim(),
                    ),
                    Text(
                      '${total.sessions} 次中 ${total.costKnownSessions} 次有费用',
                      style: type.footnote.copyWith(color: colors.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: MileafSpace.s12),
                Container(height: MileafStroke.painted, color: colors.line),
                SizedBox(
                  height: count == null ? MileafSpace.s12 : MileafSpace.s4,
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: MileafSpace.s8,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '已充入 ',
                            style: type.footnote.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                          TextSpan(
                            text: energy,
                            style: type.subheadline.copyWith(
                              color: colors.text,
                              fontWeight: MileafType.weightSemiBold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (count != null) _missingAction(count, solid: !missing),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 账目三格保留在最近充电之后，覆盖与均价说明使用整行宽度。
  Widget _accountCellsCard(expanded.ChargingStats stats) {
    final total = stats.totals;
    final energyMissing = total.energyKnownSessions == 0;
    final durationMissing = total.durationKnownSessions == 0;
    final unitCost = total.unitCostAdded.value;
    final energy = energyMissing ? null : decimal(total.energyAddedKwh);
    final energyNote =
        total.sessions > 0 && total.energyKnownSessions < total.sessions
        ? '${total.sessions} 次中 ${total.energyKnownSessions} 次有记录'
        : null;
    final cells = [
      MetricColumn(
        label: terms.chargedEnergy,
        value: energy,
        unit: energyMissing ? null : 'kWh',
        hue: MileafDataDomain.energy.hue,
        semanticLabel: energyMissing
            ? '${terms.chargedEnergy}未知'
            : '${terms.chargedEnergy} ${decimal(total.energyAddedKwh)} 千瓦时',
      ),
      MetricColumn(
        label: terms.averagePrice,
        value: unitCost == null ? null : decimal(unitCost),
        unit: unitCost == null || widget.currency.code == null
            ? null
            : '${widget.currency.symbol}/kWh',
        note: unitCost == null ? null : widget.currency.amountNote,
        // CL01：充入均价属 cost 域（单价/均价），与账目卡的费用读数同色。
        hue: MileafDataDomain.cost.hue,
        semanticLabel: unitCost == null
            ? '${terms.averagePrice}未知'
            : '${terms.averagePrice} ${decimal(unitCost)} ${widget.currency.symbol}/kWh',
      ),
      MetricColumn(
        label: '充电时长',
        // CL01：时长属 dwell 域（与停放/记录时长同一色相）。
        hue: MileafDataDomain.dwell.hue,
        value: durationMissing
            ? null
            : copy.duration(Duration(minutes: total.durationMinTotal.round())),
        semanticLabel: durationMissing
            ? '充电时长未知'
            : '充电时长 ${copy.duration(Duration(minutes: total.durationMinTotal.round()))}',
      ),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        MileafLayout.pageInset(context),
        MileafSpace.s12,
        MileafLayout.pageInset(context),
        0,
      ),
      child: MileafModuleCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _chargingMetrics(cells),
            const SizedBox(height: MileafSpace.s8),
            for (final note in [
              if (energyNote != null) '${terms.chargedEnergy} $energyNote',
              '${terms.averagePrice}按充入电池的电量计，仅含有费用的充电',
            ])
              Text(
                note,
                style: context.type.footnote.copyWith(
                  color: context.colors.textMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 每日充电卡沿用根页自适应图高。
  Widget _trendCard(expanded.ChargingStats stats) {
    final active = stats.buckets.any((bucket) => bucket.sessions > 0);
    final values = stats.buckets.map(_trendValue).toList(growable: false);
    final hue = active && values.any((value) => value != null)
        ? _trendHue
        : null;
    final range = StatisticsWindow(
      from,
      to,
      'day',
    ).range(workspace.calendar!, workspace.session.now());
    return Padding(
      padding: EdgeInsets.fromLTRB(
        MileafLayout.pageInset(context),
        MileafSpace.s12,
        MileafLayout.pageInset(context),
        0,
      ),
      child: MileafModuleCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Prism S05.6：卡头 = 图标底座 + 名称 + 右端区间，图内不再重复标题。
            MileafPeriodHeader(
              label: '每日充电',
              range: range,
              leading: const MileafIconBadge(
                MileafIconName.bolt,
                hue: MileafHue.mint,
              ),
            ),
            const SizedBox(height: MileafSpace.s12),
            _trend(stats, values: values, active: active, hue: hue),
          ],
        ),
      ),
    );
  }

  MileafHue get _trendHue => chartMetric == 1 || chartMetric == 2
      ? MileafDataDomain.cost.hue
      : MileafDataDomain.energy.hue;

  num? _trendValue(expanded.ChargingBucket bucket) => switch (chartMetric) {
    0 =>
      bucket.sessions > 0 && bucket.energyKnownSessions == 0
          ? null
          : bucket.energyAddedKwh,
    1 =>
      bucket.sessions > 0 && bucket.costKnownSessions == 0 ? null : bucket.cost,
    2 => bucket.unitCostAdded.value,
    _ => bucket.sessions,
  };

  Widget _trend(
    expanded.ChargingStats stats, {
    required List<num?> values,
    required bool active,
    required MileafHue? hue,
  }) {
    if (!active) {
      final colors = context.colors;
      final type = context.type;
      return Text(
        // CP07 空：这段时间没有充电（与方式的首次空「还没有充电记录」区分）。
        messages.emptyMessage('充电'),
        style: type.body.copyWith(color: colors.textSecondary),
      );
    }
    final entries = [
      ('电量', 'kWh'),
      ('费用', widget.currency.symbol),
      ('均价', '${widget.currency.symbol}/kWh'),
      ('次数', '次'),
    ];
    final metric = entries[chartMetric];
    // AP05 的图表按本地墙钟写轴与读数；bucket_start 是 UTC 瞬时，先换墙钟，
    // 否则读数行与 X 轴会比站点日历早一天（与 AP07 概览/行程同一修正）。
    final times = [
      for (final bucket in stats.buckets)
        workspace.calendar!.local(bucket.bucketStart),
    ];
    final lastActive = stats.buckets.lastIndexWhere((b) => b.sessions > 0);
    final selected =
        bucketIndexAt(times, chartDayAt) ??
        (stats.buckets.isEmpty
            ? 0
            : (lastActive < 0 ? stats.buckets.length - 1 : lastActive));
    final day =
        stats.query.timeBasis == 'ended_at' &&
            (stats.buckets.elementAtOrNull(selected)?.sessions ?? 0) > 0 &&
            values.elementAtOrNull(selected) != null
        ? recordWindow(
            StatisticsWindow(
              from,
              to,
              'day',
            ).capped(stats.query.from, stats.query.to),
            workspace.calendar!,
            stats.buckets[selected].bucketStart,
          )
        : null;
    return StemChart(
      title: '每日充电',
      unit: metric.$2,
      showHeading: false,
      hue: hue,
      times: times,
      values: values,
      semanticsLabel: '每日充电图表',
      plotKey: const Key('charging-briefing-chart'),
      selectedIndex: selected,
      onSelected: (index) => setState(() => chartDayAt = times[index]),
      height: MileafLayout.rootChartHeight(context),
      // Prism S10：每日充电量是累计柱，不用细茎图形。
      style: ChartSeriesStyle.bars,
      // R29 紧凑读数行：一行内日期、数值与行尾下钻；朗读句用 DF1 日期。
      compactReadout: true,
      readout: (index) {
        if (index < 0 || index >= stats.buckets.length) return '—';
        final bucket = stats.buckets[index];
        final day = copy.formatDay(times[index], _today);
        final value = switch (chartMetric) {
          0 =>
            bucket.sessions > 0 && bucket.energyKnownSessions == 0
                ? '—'
                : '${decimal(bucket.energyAddedKwh)} kWh',
          1 => widget.currency.amountValue(values[index]),
          2 => switch (bucket.unitCostAdded.value) {
            final value? => '${decimal(value)} ${widget.currency.symbol}/kWh',
            null => '—',
          },
          _ => '${bucket.sessions} 次',
        };
        return '$day，$value';
      },
      // 下钻留在图下方的行尾：读数行只放日期、数值与步进，避免长短语挤占。
      trailing: day == null
          ? null
          : TextButton(
              onPressed: () => showDay(day),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, MileafSpace.touch),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('查看这一天的充电'),
            ),
      headerTrailing: ChipRow(
        equalWidth: true,
        children: [
          for (final (index, entry) in entries.indexed)
            StatusChip(
              label: entry.$1,
              selected: chartMetric == index,
              onTap: () => setState(() => chartMetric = index),
            ),
        ],
      ),
    );
  }

  /// 「充电方式」：一句结论（类型未知分行）→ 构成环 + 图例 → 三列绝对量 →
  /// 分母口径脚注。
  ///
  /// The ring shares the exact denominator of \`dc_energy_share\` (AC + DC known
  /// energy); unknown energy is declared in the note instead of becoming a
  /// third arc, so one screen never shows two different DC percentages.
  Widget _methodCard(expanded.ChargingStats stats) {
    final reading = ChargingMethodReading.from(stats.totals);
    final colors = context.colors;
    final type = context.type;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        MileafLayout.pageInset(context),
        MileafSpace.section,
        MileafLayout.pageInset(context),
        0,
      ),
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
                Text(
                  reading.conclusion,
                  style: type.body.copyWith(color: colors.text),
                ),
                if (reading.unknownLine.isNotEmpty) ...[
                  const SizedBox(height: MileafSpace.s4),
                  // CP09：类型未知不拼进结论句，单独一行。
                  Text(
                    reading.unknownLine,
                    style: type.body.copyWith(color: colors.text),
                  ),
                ],
                const SizedBox(height: MileafSpace.s16),
                _supplyRing(reading),
                if (reading.categories.isNotEmpty) ...[
                  const SizedBox(height: MileafSpace.s20),
                  Container(height: 1, color: colors.line),
                  const SizedBox(height: MileafSpace.s16),
                  _categoryColumns(reading.categories),
                ],
                if (reading.note.isNotEmpty) ...[
                  const SizedBox(height: MileafSpace.s12),
                  Text(
                    reading.note,
                    style: type.footnote.copyWith(color: colors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _supplyRing(ChargingMethodReading reading) {
    final colors = context.colors;
    // AC/DC 共用补能色相，通过明度和一致的弧段图例区分。
    final hue = MileafDataDomain.energy.hue;
    final primary = hue.solid(colors);
    final secondary = hue.secondarySeries(colors);
    final ring = MileafShareRing(
      hue: hue,
      segments: [
        ShareRingSegment(label: 'AC', value: reading.acShare, color: primary),
        ShareRingSegment(label: 'DC', value: reading.dcShare, color: secondary),
      ],
      centerValue: reading.centerValue,
      centerLabel: reading.centerLabel,
    );
    if (!reading.showLegend) {
      return Center(child: ring);
    }
    Widget legend(
      String label,
      String share,
      Color color,
      String chargeFilter,
    ) => ShareRingLegendRow(
      color: color,
      label: label,
      share: share,
      onTap: () => openType(chargeFilter),
      semanticsLabel: '查看 $label 充电记录',
    );
    final rows = <Widget>[
      legend('AC', '${decimal(reading.acShare * 100)}%', primary, 'ac'),
      legend('DC', '${decimal(reading.dcShare * 100)}%', secondary, 'dc'),
    ];
    if (MileafLayout.largeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: ring),
          const SizedBox(height: MileafSpace.s16),
          ...rows,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ring,
        const SizedBox(width: MileafSpace.s24),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: rows),
        ),
      ],
    );
  }

  Widget _categoryColumns(List<ChargingMethodCategory> categories) {
    final columns = [
      for (final category in categories) _categoryColumn(category),
    ];
    if (MediaQuery.sizeOf(context).width < MileafBreakpoints.wide &&
        columns.length > 1) {
      return MetricGrid(children: columns);
    }
    if (MileafLayout.largeText(context) || columns.length == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < columns.length; i++) ...[
            if (i > 0) const SizedBox(height: MileafSpace.s16),
            columns[i],
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < columns.length; i++) ...[
          if (i > 0) const SizedBox(width: MileafSpace.s16),
          Expanded(child: columns[i]),
        ],
      ],
    );
  }

  Widget _categoryColumn(ChargingMethodCategory category) {
    final colors = context.colors;
    final type = context.type;
    return Semantics(
      key: ValueKey('charging-method-column-${category.label}'),
      container: true,
      label:
          '${category.label} ${category.value}'
          '${category.unit == null ? '' : ' ${category.unit}'}，${category.note}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            category.label,
            style: type.subheadline.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: MileafSpace.s4),
          // 单位紧跟在空格之后：列宽不够时由文本引擎把它换到下一行，
          // 不缩小字号、不用 FittedBox（Spec §10.1）。
          Text.rich(
            TextSpan(
              text: category.value,
              style: type.metricMd.copyWith(color: colors.text),
              children: [
                if (category.unit != null)
                  TextSpan(
                    text: ' ${category.unit}',
                    style: type.footnote.copyWith(color: colors.textSecondary),
                  ),
              ],
            ),
          ),
          const SizedBox(height: MileafSpace.s4),
          Text(
            category.note,
            style: type.footnote.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  /// Jump to the record list pre-filtered by charging type (Spec §9).
  void openType(String value) {
    chargeType = value;
    recordsOnly = true;
    applyFilters();
    scrollToTop();
  }

  Widget _compositionSkeleton() {
    final inset = MileafLayout.pageInset(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(inset, MileafSpace.section, inset, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: '充电方式'),
          const SizedBox(height: MileafSpace.s8),
          const SkeletonBlock(width: 160, height: 14),
          const SizedBox(height: MileafSpace.s16),
          const Row(
            children: [
              SkeletonBlock(
                width: MileafShareRingMetrics.diameter,
                height: MileafShareRingMetrics.diameter,
                radius: MileafShareRingMetrics.diameter / 2,
              ),
              SizedBox(width: MileafSpace.s24),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBlock(width: 120, height: 12),
                  SizedBox(height: MileafSpace.s16),
                  SkeletonBlock(width: 96, height: 12),
                ],
              ),
            ],
          ),
          const SizedBox(height: MileafSpace.s20),
          const Row(
            children: [
              SkeletonBlock(width: 64, height: 40),
              SizedBox(width: MileafSpace.s16),
              SkeletonBlock(width: 64, height: 40),
              SizedBox(width: MileafSpace.s16),
              SkeletonBlock(width: 64, height: 40),
            ],
          ),
        ],
      ),
    );
  }

  Widget filterControls() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const Key('charging-search'),
        controller: search,
        maxLength: 100,
        decoration: const InputDecoration(labelText: '搜索地点'),
        onSubmitted: (_) => applyFilters(),
      ),
      Wrap(
        spacing: MileafSpace.s12,
        runSpacing: MileafSpace.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // R27：筛选改小胶囊下拉，按钮文字即当前值；菜单按 R28。
          MileafPullDown<String>(
            label: '类型',
            value: chargeType,
            onChanged: (value) {
              chargeType = value;
              applyFilters();
            },
            options: const [
              MileafPullDownOption(value: 'all', label: '全部类型'),
              MileafPullDownOption(value: 'ac', label: 'AC'),
              MileafPullDownOption(value: 'dc', label: 'DC'),
              MileafPullDownOption(value: 'unknown', label: '类型未知'),
            ],
          ),
          MileafPullDown<String>(
            label: '费用',
            // 缺费视图由账目卡派生，小胶囊显示它当前的列表口径；选「未知」
            // 之外的任何费用条件（含「全部费用」）都视为离开缺费视图。
            value: _listCostStatus,
            onChanged: (value) {
              missingOnly = false;
              costStatus = value;
              applyFilters();
            },
            options: const [
              MileafPullDownOption(value: 'all', label: '全部费用'),
              MileafPullDownOption(value: 'known', label: '费用已知'),
              MileafPullDownOption(value: 'unknown', label: '费用未知'),
              MileafPullDownOption(value: 'zero', label: '费用为零'),
            ],
          ),
          MileafPullDown<String>(
            label: '排序',
            value: sort,
            onChanged: (value) {
              sort = value;
              applyFilters();
            },
            options: const [
              MileafPullDownOption(value: 'ended_desc', label: '最近结束'),
              MileafPullDownOption(value: 'started_desc', label: '最近开始'),
              MileafPullDownOption(
                value: 'unit_cost_added_asc',
                label: '充入均价从低到高',
              ),
              MileafPullDownOption(value: 'duration_desc', label: '充电时长从长到短'),
            ],
          ),
          TextButton(onPressed: applyFilters, child: const Text('查找')),
          if (locationId != null)
            TextButton(
              onPressed: () {
                locationId = null;
                locationName = null;
                applyFilters();
              },
              child: Text('清除地点 ${locationName ?? ''}'),
            ),
        ],
      ),
    ],
  );

  /// 全部记录 ↔ 账本：入口在「最近充电」区块标题尾部的「查看全部」（CP06），
  /// 进入后顶部是一条二级导航（返回 + 标题「全部充电记录」），返回时沿用
  /// 原有的「退出日筛选」行为。
  void _toggleRecords({required bool open}) {
    final leaving = recordsOnly && !open;
    final leavingMissing = leaving && missingOnly;
    setState(() {
      recordsOnly = open;
      if (!open) {
        missingOnly = false;
        _missingWindow = null;
      }
      if (leavingMissing) {
        next = null;
        matchedSessions = null;
        items.clear();
        loaded = false;
        loadedPages = 0;
      }
    });
    final restore = leavingMissing ? _ledgerOffset : null;
    _ledgerOffset = null;
    if (restore == null) {
      scrollToTop();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !scroll.hasClients ||
            recordsOnly ||
            revision != workspace.revision) {
          return;
        }
        scroll.jumpTo(restore.clamp(0.0, scroll.position.maxScrollExtent));
      });
    }
    if (leaving && selectedDay != null) {
      showDay(null);
    } else if (leavingMissing) {
      // 缺费视图的列表条件不会随返回自动消失，必须重取默认列表。
      load();
    }
  }

  /// 期间区间：与卡片头共用同一来源，避免出现「页面一行区间 + 卡片头无区间」
  /// 两套写法（Prism S05.4：区间固定放在焦点卡头右侧）。
  PeriodRange? get _periodRange {
    final window =
        (missingOnly ? _missingWindow : null) ??
        StatisticsWindow(from, to, 'day');
    return window.range(workspace.calendar!, workspace.session.now());
  }

  Widget _periodRow() {
    final zone = workspace.calendar!;
    final range = _periodRange;
    if (chartBasis != null && range != null) {
      final label = records.recordPeriod(
        widget.initialEntry!.sourceMetric,
        range.text,
        byEnd: chartBasis == 'ended_at',
      );
      return Text(label, semanticsLabel: copy.readRangeLabel(label));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatisticsPeriodControls(
          selection: selection,
          calendar: zone,
          now: workspace.session.now(),
          editor: readingEditor,
          records: true,
          minimumYear: 1970,
          showRange: false,
          onChanged: (dates) => applyFilters(dates: dates),
          semanticLabel: range == null
              ? null
              : '自定义日期，${range.reading}，按${expandedAvailable ? '结束' : '开始'}日期统计',
          trailing: MileafIconButton(
            icon: MileafIconName.refresh,
            tooltip: '刷新充电',
            fill: MileafIconButtonFill.surface,
            onPressed: loading ? null : refreshAll,
          ),
        ),
        // 汇总卡存在时区间由卡头承担；只有「全部记录」列表没有卡片才留在
        // 期间行下方。
        if (range != null && recordsOnly) ...[
          const SizedBox(height: MileafSpace.s8),
          Text(
            range.text,
            semanticsLabel: range.reading,
            style: context.type.footnote,
          ),
        ],
      ],
    );
  }

  Widget _activeRow(dto.ChargingSession value) {
    final colors = context.colors;
    final type = context.type;
    return InkWell(
      key: ValueKey('charge-${value.id}'),
      onTap: () => widget.onRecord?.call('charge', value.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: MileafSpace.s12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MileafOptics.onFirstLine(
              context,
              style: type.headline,
              height: MileafSpace.iconBase,
              child: MileafIconBadge(
                MileafIconName.bolt,
                hue: MileafDataDomain.energy.hue,
              ),
            ),
            const SizedBox(width: MileafSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '正在充电，${value.location.displayName ?? '未知地点'}',
                    maxLines: MileafLayout.largeText(context) ? null : 2,
                    overflow: MileafLayout.largeText(context)
                        ? null
                        : TextOverflow.ellipsis,
                    style: type.headline,
                  ),
                  const SizedBox(height: MileafSpace.inline2),
                  Text(
                    // CP02/CP08：已充入 X kWh，结束后计入统计。
                    '已充入 ${number(value.energyAddedKwh, 'kWh')}，结束后计入统计',
                    style: type.footnote.copyWith(color: colors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: MileafSpace.s8),
            MileafOptics.onFirstLine(
              context,
              style: type.headline,
              height: MileafIconMetrics.inline,
              child: MileafIcon(
                MileafIconName.chevron,
                size: MileafIconMetrics.inline,
                color: colors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legacySummary(
    BuildContext context,
    legacy.ChargingStats stats,
    PeriodRange? range,
  ) {
    final type = context.type;
    final colors = context.colors;
    final cost = stats.totals.cost;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 旧合约只展示当前期间，不推算覆盖次数。
        MileafPeriodHeader(
          label: terms.recordedCost,
          range: range,
          leading: MileafIcon(
            MileafIconName.wallet,
            size: MileafIconMetrics.cardIcon,
            color: colors.textMuted,
          ),
        ),
        const SizedBox(height: MileafSpace.s12),
        Align(
          alignment: Alignment.centerLeft,
          child: MetricBlock(
            value: cost == null ? null : widget.currency.amountValue(cost),
            note: widget.currency.amountNote,
            scale: MetricValueScale.display,
            semanticLabel:
                '${terms.recordedCost} ${widget.currency.amountValue(cost)}',
          ),
        ),
        const SizedBox(height: MileafSpace.s12),
        Container(height: MileafStroke.painted, color: colors.line),
        const SizedBox(height: MileafSpace.s12),
        MetricStrip(
          children: [
            MetricColumn(
              label: terms.chargedEnergy,
              value: decimal(stats.totals.energyAddedKwh),
              unit: 'kWh',
              hue: MileafDataDomain.energy.hue,
            ),
            MetricColumn(
              label: '已完成',
              value: '${stats.totals.sessions}',
              unit: '次',
            ),
          ],
        ),
        const SizedBox(height: MileafSpace.s12),
        Text(
          // 0.1/0.2 合约没有费用覆盖计数，无法区分「未知」与「0 元」。
          '当前服务未提供费用覆盖和充入均价。',
          style: type.footnote.copyWith(color: colors.textFaint),
        ),
      ],
    );
  }

  /// R05/R24：地点行是结论式行——标题行（行尾箭头）、覆盖句一行，再接
  /// 「充入 / 充入均价」两格同基线读值；缺失用「—」与旁注说明，不造句。
  Widget _locationRow(expanded.ChargingLocation place) {
    final colors = context.colors;
    final type = context.type;
    final large = MileafLayout.largeText(context);
    final energyMissing = place.sessions > 0 && place.energyKnownSessions == 0;
    final unitCost = place.unitCostAdded.value;
    // 币种未设置时不把「币种未记录」拼进单位；口径由均价格旁注说明。
    final unit = unitCost == null || widget.currency.code == null
        ? null
        : '${widget.currency.symbol}/kWh';
    final name = place.location.displayName ?? '未知地点';
    // CP02 覆盖句式：总数已含在「N 次中」，不再重复一个「N 次」。
    final coverage = '${place.sessions} 次中 ${place.costKnownSessions} 次有费用';
    final spokenEnergy = energyMissing
        ? '充入电量缺失'
        : '充入 ${decimal(place.energyAddedKwh)} kWh';
    final spokenPrice =
        '充入均价 ${unitCost == null ? '—' : decimal(unitCost)}'
        '${unit == null ? '' : ' $unit'}';
    void onTap() {
      locationId = place.locationId;
      locationName = place.location.displayName;
      recordsOnly = true;
      applyFilters();
      scrollToTop();
    }

    return Semantics(
      container: true,
      button: true,
      enabled: true,
      excludeSemantics: true,
      label: [name, coverage, spokenEnergy, spokenPrice].join('，'),
      onTap: onTap,
      child: InkWell(
        key: chargingLocationKey(place.locationId),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: MileafSpace.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Prism S05.3：地点行与记录行同一语法——32 徽章 + 12 间距，
                  // 徽章中心与地点首行对齐（行盒度量，不写死 s4）。
                  MileafOptics.onFirstLine(
                    context,
                    style: type.headline,
                    height: MileafSpace.iconBase,
                    child: MileafIconBadge(
                      MileafIconName.mapPin,
                      hue: MileafDataDomain.energy.hue,
                    ),
                  ),
                  const SizedBox(width: MileafSpace.s12),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: large ? null : 2,
                      overflow: large ? null : TextOverflow.ellipsis,
                      style: type.headline,
                    ),
                  ),
                  const SizedBox(width: MileafSpace.s4),
                  MileafOptics.onFirstLine(
                    context,
                    style: type.headline,
                    height: MileafIconMetrics.inline,
                    child: MileafIcon(
                      MileafIconName.chevron,
                      size: MileafIconMetrics.inline,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: MileafSpace.s8),
              Padding(
                padding: const EdgeInsets.only(
                  left: MileafSpace.iconBase + MileafSpace.s12,
                ),
                child: Text(
                  coverage,
                  style: type.footnote.copyWith(color: colors.textSecondary),
                ),
              ),
              const SizedBox(height: MileafSpace.s12),
              // Prism S05.7：两列读数与记录行三列同一语法（19/600 + 13 标签）。
              MetricStrip(
                children: [
                  MetricColumn(
                    label: '充入',
                    value: energyMissing ? null : decimal(place.energyAddedKwh),
                    unit: energyMissing ? null : 'kWh',
                    note: energyMissing ? '充入电量缺失' : null,
                    hue: MileafDataDomain.energy.hue,
                    semanticLabel: energyMissing ? '充入，充入电量缺失' : null,
                  ),
                  MetricColumn(
                    label: terms.averagePrice,
                    value: unitCost == null ? null : decimal(unitCost),
                    unit: unit,
                    note: unitCost == null ? null : widget.currency.amountNote,
                    // CL01：充入均价属 cost 域。
                    hue: MileafDataDomain.cost.hue,
                    semanticLabel: spokenPrice,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 三等分容不下完整时长、金额或单位时，末格独占下一行。
  Widget _chargingMetrics(List<MetricColumn> cells) => LayoutBuilder(
    builder: (context, box) {
      const gap = MileafSpace.s8;
      final type = context.type;
      final scaler = MediaQuery.textScalerOf(context);
      final widths = <double>[];
      for (final cell in cells) {
        final painter = TextPainter(
          text: TextSpan(
            children: [
              TextSpan(text: cell.label, style: type.footnote),
              TextSpan(
                text: '\n${cell.value ?? '—'}',
                style: cell.value == null ? type.metricMd : type.metricSm,
              ),
              if (cell.unit != null)
                TextSpan(text: ' ${cell.unit}', style: type.caption),
              if (cell.note != null)
                TextSpan(text: '\n${cell.note}', style: type.caption),
            ],
          ),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout();
        widths.add(painter.width.ceilToDouble());
        painter.dispose();
      }
      if (widths.any((width) => width > box.maxWidth)) {
        return MetricGrid(
          columns: 1,
          children: [
            for (final (i, cell) in cells.indexed)
              if (widths[i] > box.maxWidth)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: widths[i], child: cell),
                )
              else
                cell,
          ],
        );
      }
      final third = (box.maxWidth - 4 * gap - 2 * MileafStroke.painted) / 3;
      if (MileafLayout.largeText(context) ||
          (MediaQuery.sizeOf(context).width >= MileafBreakpoints.wide &&
              widths.every((width) => width <= third))) {
        return MetricStrip(spacing: gap, children: cells);
      }
      final half = (box.maxWidth - 2 * gap - MileafStroke.painted) / 2;
      if (widths.take(2).any((width) => width > half)) {
        return MetricGrid(columns: 1, children: cells);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MetricStrip(spacing: gap, children: cells.take(2).toList()),
          const SizedBox(height: MileafSpace.s12),
          cells.last,
        ],
      );
    },
  );

  Widget _recordRow(dto.ChargingSession value) {
    final colors = context.colors;
    final type = context.type;
    final local = workspace.calendar!.local(value.startedAt);
    // CP10：未知类型用独立人话小标签，不再写「充电类型未知」。
    final (kind, methodHue) = switch (value.isDc) {
      true => ('DC', MileafHue.mint),
      false => ('AC', MileafHue.teal),
      null => ('类型未知', null),
    };
    final place = value.location.displayName?.trim();
    final name = place == null || place.isEmpty ? '未知地点' : place;
    final note = widget.currency.amountNote;
    final cost = value.cost == null
        ? '未记录'
        : widget.currency.amountValue(value.cost);
    final endedLocal = value.endedAt == null
        ? null
        : workspace.calendar!.local(value.endedAt!);
    final day = copy.formatDay(local, _today);
    // Prism S05.7：日期 + 起止时刻 + 时长；跨天时 formatTimeRange 自带两端日期。
    final span = endedLocal == null
        ? copy.formatDayTime(local, _today)
        : copy.formatDay(endedLocal, _today) == day
        ? '$day ${copy.formatTimeRange(local, endedLocal, today: _today)}'
        : copy.formatTimeRange(local, endedLocal, today: _today);
    return InkWell(
      key: ValueKey('charge-${value.id}'),
      onTap: () => widget.onRecord?.call('charge', value.id),
      child: Padding(
        padding: const EdgeInsets.all(MileafSpace.cardPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (methodHue == null)
                  SizedBox.square(
                    dimension: MileafSpace.iconBase,
                    child: Center(
                      child: MileafIcon(
                        MileafIconName.bolt,
                        size: MileafIconMetrics.cardIcon,
                        color: colors.textMuted,
                      ),
                    ),
                  )
                else
                  MileafIconBadge(MileafIconName.bolt, hue: methodHue),
                const SizedBox(width: MileafSpace.s8),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: MileafSpace.s8,
                    runSpacing: MileafSpace.s4,
                    children: [
                      Text(name, style: type.headline),
                      Wrap(
                        spacing: MileafSpace.s4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (value.isActive)
                            const StatusChip(label: '进行中', compact: true),
                          StatusChip(
                            label: kind,
                            compact: true,
                            hue: methodHue,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: MileafSpace.s8),
                MileafIcon(
                  MileafIconName.chevron,
                  size: MileafIconMetrics.inline,
                  color: colors.textMuted,
                ),
              ],
            ),
            const SizedBox(height: MileafSpace.s8),
            // Prism S05.7：3月29日 16:35–17:09  34 分钟。
            Text(
              '$span  ${value.durationMin == null ? '—' : copy.duration(Duration(minutes: value.durationMin!.round()))}',
              style: type.footnote.copyWith(color: colors.textSecondary),
            ),
            const SizedBox(height: MileafSpace.s12),
            SocIntervalBar(
              start: value.startSoc,
              end: value.endSoc,
              hue: MileafDataDomain.energy.hue,
              compact: true,
              // D-AP10-03：充电记录行端点按对照表写「开始/结束」；行程侧
              // 「出发/到达」由组件默认值保持。
              beginLabel: '开始',
              endLabel: '结束',
            ),
            const SizedBox(height: MileafSpace.s12),
            // Prism S05.7：结果读值三列等分、列间发丝线；充入取 energy、
            // 电网用电取正文色、费用取 cost 语义色。
            _chargingMetrics([
              MetricColumn(
                label: '充入',
                value: value.energyAddedKwh == null
                    ? null
                    : decimal(value.energyAddedKwh!),
                unit: value.energyAddedKwh == null ? null : 'kWh',
                hue: MileafDataDomain.energy.hue,
              ),
              MetricColumn(
                label: '电网用电',
                value: value.energyUsedKwh == null
                    ? null
                    : decimal(value.energyUsedKwh!),
                unit: value.energyUsedKwh == null ? null : 'kWh',
              ),
              MetricColumn(
                label: '费用',
                value: cost,
                note: note,
                hue: value.cost == null ? null : MileafDataDomain.cost.hue,
                semanticLabel: '费用 $cost${note == null ? '' : '，$note'}',
              ),
            ]),
            if (costSupported &&
                canFillChargingCost(
                  cost: value.cost,
                  active: value.isActive,
                  endedAt: value.endedAt,
                  added: value.energyAddedKwh,
                  used: value.energyUsedKwh,
                )) ...[
              const SizedBox(height: MileafSpace.s8),
              // P03：补录是独立小胶囊，点按不触发行导航（S06/S07 沿旧）。
              Align(
                alignment: Alignment.centerRight,
                child: ChargingCostAction(
                  identityLabel: '$name $local 充电 #${value.id}',
                  onPressed: () async {
                    if (costSheetOpen) return;
                    // The sheet is this ledger's own fee context: the
                    // refresh it triggers must run inline, so the flag
                    // has to drop even if the sheet throws.
                    costSheetOpen = true;
                    try {
                      await readingEditor(
                        () => showChargingCostSheet(
                          context,
                          workspace,
                          widget.currency,
                          value.id,
                        ),
                      );
                    } finally {
                      costSheetOpen = false;
                    }
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _recordCard(List<dto.ChargingSession> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, value) in rows.indexed) ...[
        if (index > 0) const SizedBox(height: MileafSpace.s12),
        MileafGroupCard(child: _recordRow(value)),
      ],
    ],
  );

  /// 卡内行共享的横向内边（页面边距 + 16，R24「两条起始线」）。
  Widget _cardRow(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: MileafSpace.cardPad),
    child: child,
  );

  /// R24 分隔线：一物理像素，从行内文字起始处（卡内 16）到卡片右缘。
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

  Widget _recordsSection() {
    final colors = context.colors;
    final type = context.type;
    // MG09 空态四档：对象名沿用原 CP07 口径。页面没有独立离线信号（读取走
    // 站点缓存），离线档不由本页触发；读取失败由页尾错误条承担三要素（现状
    // 句+数据截至+重试），模块内不重复叙事（双轴审查建议 3）；带筛选（地点/
    // 类型/费用/搜索/单日）给筛选无结果句。
    final object = expandedAvailable ? '已完成的充电' : '充电记录';
    if (items.isEmpty) {
      if (error != null || !loaded) return const SizedBox.shrink();
      final tier = hasFilters || selectedDay != null
          ? state_feedback.EmptyStateTier.filterNoMatch
          : state_feedback.EmptyStateTier.noData;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: MileafSpace.s16),
        child: Text(
          state_feedback.emptyStateCopy(tier, object: object).status,
          style: type.body.copyWith(color: colors.textSecondary),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.only(
        top: expandedAvailable && !recordsOnly
            ? MileafSpace.s4
            : MileafSpace.s12,
      ),
      child: _recordCard(items),
    );
  }

  /// P03：最近充电是固定的一段——区块标题（尾部「查看全部」）+ 分组卡；
  /// 没有记录时标题与入口仍在，空态由记录区自己说明，用户依然能进全部记录去
  /// 搜索与筛选。
  Widget _recentSection() {
    if (!expandedAvailable || recordsOnly) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        MileafLayout.pageInset(context),
        MileafSpace.s12,
        MileafLayout.pageInset(context),
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: '最近充电',
            // CP05/CP06：入口是区块标题尾部的「查看全部」，不再保留整行按钮。
            action: TextButton(
              onPressed: () => _toggleRecords(open: true),
              child: const Text('查看全部'),
            ),
          ),
          const SizedBox(height: MileafSpace.s8),
          _recordsSection(),
        ],
      ),
    );
  }

  /// R30.2：页尾「关于这些数据」，说明行按五类分组；精确时间（DF8）只在
  /// 说明层出现，主界面不重复区间与单位。
  Widget _notes() {
    final groups = <MileafDataNoteGroup>[
      MileafDataNoteGroup(
        category: DataNoteCategory.caliber,
        note:
            '按${expandedAvailable && chartBasis != 'started_at' ? '结束' : '开始'}时间归期。'
            '构成环只含 AC / DC 已知分类能量，类型未知的能量单列显示，不并入任何一类。'
            '充电时长按分类累计，不等于等待时间。'
            '${expandedAvailable ? '' : '— 表示数据缺失；进行中指标不代表最终结果。'}',
      ),
      MileafDataNoteGroup(
        category: DataNoteCategory.time,
        note: '按站点时区 ${workspace.calendar!.identifier} 显示与归期。',
      ),
      MileafDataNoteGroup(
        category: DataNoteCategory.source,
        note: [
          '来源：当前站点的充电记录与服务端统计。',
          if (capabilityChecked && !expandedAvailable)
            '${messages.unsupportedMessage('扩展充电数据')}，显示已有记录。',
          if (statsCheckedAt != null)
            '统计生成于 ${copy.formatPrecise(workspace.calendar!.local(statsCheckedAt!))}',
          if (locationsCheckedAt != null && locations.isNotEmpty)
            '地点数据生成于 ${copy.formatPrecise(workspace.calendar!.local(locationsCheckedAt!))}',
        ].join(' '),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: MileafSpace.s4),
      child: MileafDataNotes(groups: groups),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inset = MileafLayout.pageInset(context);
    final colors = context.colors;
    final type = context.type;
    final stats = expandedStats;
    final content = ListenableBuilder(
      listenable: widget.currency,
      builder: (context, _) => RefreshIndicator(
        onRefresh: refreshAll,
        child: NotificationListener<ScrollNotification>(
          onNotification: (event) {
            if (event is ScrollUpdateNotification &&
                event.metrics.axis == Axis.vertical &&
                event.dragDetails != null &&
                (event.scrollDelta ?? 0) > 0 &&
                event.metrics.extentAfter < 120 &&
                loaded &&
                next != null &&
                !loading &&
                error == null) {
              load(more: true);
            }
            return false;
          },
          child: ListView(
            controller: scroll,
            padding: EdgeInsets.zero,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (widget.topBar == null && chartBasis == null)
                SizedBox(height: MileafLayout.rootTopClearance(context)),
              // P03/CP06：全部记录模式顶部是二级导航（返回 + 标题
              // 「全部充电记录」），取代原来的页头文字按钮。宿主已提供页头
              // （统计专题以 initialEntry 推入本页，标题「充电记录」）时不重复。
              if (recordsOnly && widget.initialEntry == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: MileafSpace.s4),
                  child: MileafNavigationRow(
                    title: Text(
                      missingOnly
                          ? cost_copy.missingCostsTitle
                          : cost_copy.allChargeRecords,
                    ),
                    onBack: () => _toggleRecords(open: false),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(inset, MileafSpace.s8, inset, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _periodRow(),
                    if (chartBasis == null &&
                        selection.period == StatisticsPeriod.custom)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => applyFilters(
                            dates: const StatisticsSelection.records(),
                          ),
                          child: const Text('恢复近 30 天'),
                        ),
                      ),
                    if (expandedAvailable && hasFilters)
                      Padding(
                        padding: const EdgeInsets.only(top: MileafSpace.s8),
                        child: Wrap(
                          spacing: MileafSpace.s8,
                          runSpacing: MileafSpace.s4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            // CP09：多个条件分项显示，不用「·」串成一行。
                            if (searchTerm.isNotEmpty)
                              Text(
                                '地点搜索：$searchTerm',
                                style: type.footnote.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            if (locationId != null)
                              Text(
                                '地点：${locationName ?? '未知地点'}',
                                style: type.footnote.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            if (chargeType != 'all')
                              Text(
                                '类型：${switch (chargeType) {
                                  'ac' => 'AC',
                                  'dc' => 'DC',
                                  _ => '未知',
                                }}',
                                style: type.footnote.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            if (costStatus != 'all' || missingOnly)
                              Text(
                                '费用：${switch (_listCostStatus) {
                                  'known' => '已知',
                                  'unknown' => '未知',
                                  _ => '为零',
                                }}',
                                style: type.footnote.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            TextButton(
                              onPressed: clearFilters,
                              child: const Text('清除筛选'),
                            ),
                          ],
                        ),
                      ),
                    // Prism S05.11：口径与能力说明不进首屏，统一放在页尾
                    // 「关于这些数据」；首屏只留期间操作与第一张卡。
                    if (workspace.calendar!.fallback)
                      Padding(
                        padding: const EdgeInsets.only(top: MileafSpace.s8),
                        child: Text(
                          messages.timezoneUnreadableMessage(),
                          style: type.footnote.copyWith(color: colors.warning),
                        ),
                      ),
                    if (capabilityError != null)
                      InlineBanner(
                        message: capabilityError!,
                        tone: BannerTone.error,
                        actionLabel: '重试',
                        actionSemanticLabel: copy_actions.retryCapabilities,
                        onAction: () => loadCapability(force: true),
                      ),
                    if (!missingOnly && activeError != null)
                      InlineBanner(
                        message: activeError!,
                        tone: BannerTone.error,
                        actionLabel: '重试',
                        actionSemanticLabel: copy_actions.retryChargingActive,
                        onAction: () => loadActive(force: true),
                      ),
                    if (!missingOnly &&
                        activeConfirmed &&
                        activeItems.isNotEmpty &&
                        (!recordsOnly || selectedDay == null))
                      Padding(
                        padding: const EdgeInsets.only(top: MileafSpace.s12),
                        child: MileafModuleCard(
                          hue: MileafDataDomain.energy.hue,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (index, active)
                                  in activeItems.indexed) ...[
                                if (index > 0) ...[
                                  const SizedBox(height: MileafSpace.s8),
                                  Container(height: 1, color: colors.line),
                                  const SizedBox(height: MileafSpace.s8),
                                ],
                                _activeRow(active),
                              ],
                            ],
                          ),
                        ),
                      ),
                    if (loading || statsLoading) const MileafProgressLine(),
                    if (statsError != null)
                      InlineBanner(
                        message: statsError!,
                        tone: BannerTone.error,
                        actionLabel: '重试',
                        actionSemanticLabel: copy_actions.retryChargingStats,
                        onAction: () => loadStats(force: true),
                      ),
                  ],
                ),
              ),
              if (stats == null && statsLoading && !recordsOnly)
                _compositionSkeleton(),
              if (stats != null && !recordsOnly) ...[
                _accountCard(stats),
                _trendCard(stats),
                if (stats.totals.unitCostAdded.excludedCostSessions > 0)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      inset,
                      MileafSpace.s8,
                      inset,
                      0,
                    ),
                    child: Text(
                      '充入均价不含 ${stats.totals.unitCostAdded.excludedCostSessions} 次能量无效的已记录费用。',
                      style: type.footnote.copyWith(color: colors.textMuted),
                    ),
                  ),
              ] else if (legacyStats != null && !recordsOnly)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    inset,
                    MileafSpace.s12,
                    inset,
                    0,
                  ),
                  child: MileafModuleCard.focused(
                    hue: legacyStats!.totals.cost == null
                        ? null
                        : MileafDataDomain.cost.hue,
                    padding: const EdgeInsets.all(MileafSpace.cardPad),
                    child: Builder(
                      builder: (context) =>
                          _legacySummary(context, legacyStats!, _periodRange),
                    ),
                  ),
                ),
              if (expandedAvailable && recordsOnly)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    inset,
                    MileafSpace.s16,
                    inset,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (chartBasis == null) filterControls(),
                      if (missingOnly)
                        if (_missingCosts case final count?)
                          Padding(
                            padding: const EdgeInsets.only(top: MileafSpace.s8),
                            child: Text(
                              cost_copy.missingCostsRemaining(count),
                              style: type.footnote.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          ),
                      if (selectedDay != null)
                        Padding(
                          padding: const EdgeInsets.only(top: MileafSpace.s8),
                          child: Wrap(
                            spacing: MileafSpace.s8,
                            runSpacing: MileafSpace.s4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '只看 ${recordDay(selectedDay!.from)}结束的充电',
                                style: type.footnote.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                              TextButton(
                                onPressed: () => showDay(null),
                                child: const Text('查看完整区间'),
                              ),
                            ],
                          ),
                        ),
                      if (sort == 'unit_cost_added_asc')
                        Padding(
                          padding: const EdgeInsets.only(top: MileafSpace.s4),
                          child: Text(
                            '按充入均价从低到高排序；单次均价可在详情查看。',
                            style: type.footnote.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        ),
                      if (matchedSessions != null)
                        Padding(
                          padding: const EdgeInsets.only(top: MileafSpace.s4),
                          child: Text(
                            '匹配 $matchedSessions 次充电',
                            style: type.footnote.copyWith(
                              color: colors.textFaint,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              if (!recordsOnly) _recentSection(),
              if (stats != null && !recordsOnly) _accountCellsCard(stats),
              if (stats != null && !recordsOnly) _methodCard(stats),
              if (expandedAvailable && !recordsOnly)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    inset,
                    MileafSpace.section,
                    inset,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader(title: '充电地点'),
                      const SizedBox(height: MileafSpace.s8),
                      if (locationsLoading) const MileafProgressLine(),
                      if (locationError != null)
                        InlineBanner(
                          message: locationError!,
                          tone: BannerTone.error,
                          actionLabel: '重试',
                          actionSemanticLabel:
                              copy_actions.retryChargingLocations,
                          onAction: () => loadLocations(
                            more: locationFailedMore,
                            force: true,
                          ),
                        ),
                      if (locations.isNotEmpty)
                        MileafGroupCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (index, place)
                                  in locations.indexed) ...[
                                if (index > 0) _hairline(),
                                _cardRow(_locationRow(place)),
                              ],
                            ],
                          ),
                        ),
                      if (locationCursor != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(top: MileafSpace.s4),
                            child: TextButton(
                              onPressed: locationsLoading
                                  ? null
                                  : () => loadLocations(more: true),
                              child: const Text('加载更多地点'),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              if (!expandedAvailable || recordsOnly)
                Padding(
                  padding: EdgeInsets.fromLTRB(inset, 0, inset, 0),
                  child: _recordsSection(),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  inset,
                  MileafSpace.s8,
                  inset,
                  MileafLayout.rootNavigationClearance(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (loading) const MileafProgressLine(),
                    if (error != null)
                      InlineBanner(
                        message: error!,
                        tone: BannerTone.error,
                        // MG09 三要素之二：有旧快照时给出精确截至时间。
                        statusLine: items.isNotEmpty && listCheckedAt != null
                            ? state_feedback.dataAsOfLine(
                                workspace.calendar!.local(listCheckedAt!),
                              )
                            : null,
                        actionLabel: '重试',
                        actionSemanticLabel: copy_actions.retryChargingRecords,
                        onAction: retryLoad,
                      ),
                    if (loaded &&
                        next != null &&
                        (!expandedAvailable || recordsOnly))
                      Align(
                        alignment: Alignment.center,
                        child: TextButton(
                          onPressed: loading
                              ? null
                              : () => load(more: true, force: error != null),
                          child: const Text('加载更多充电'),
                        ),
                      ),
                    if (loaded &&
                        next == null &&
                        items.isNotEmpty &&
                        (!expandedAvailable || recordsOnly))
                      Padding(
                        padding: const EdgeInsets.only(top: MileafSpace.s8),
                        child: Text(
                          '已显示全部充电',
                          textAlign: TextAlign.center,
                          style: type.footnote.copyWith(
                            color: colors.textFaint,
                          ),
                        ),
                      ),
                    _notes(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final bar = widget.topBar;
    final page = MileafContent(child: content);
    return PopScope<Object?>(
      canPop: !missingOnly || !readingActive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && missingOnly && readingVisible) {
          _toggleRecords(open: false);
        }
      },
      child: bar == null
          ? page
          : Column(
              children: [
                bar,
                Expanded(child: page),
              ],
            ),
    );
  }
}
