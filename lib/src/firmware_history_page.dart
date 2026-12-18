import 'package:flutter/material.dart';

import 'copy/dates.dart' as dates;
import 'copy/durations.dart' as durations;
import 'copy/firmware.dart' as copy;
import 'copy/messages.dart' as messages;
import 'design/components/components.dart';
import 'design/components/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'owner_contract.g.dart' as dto;
import 'owner_reads.dart';
import 'vehicle_detail.dart';
import 'workspace.dart';

/// OX-A09 固件更新履历：服务端顺序、游标分页、跨页前驱与局部失败恢复。
class FirmwareHistoryPage extends StatefulWidget {
  const FirmwareHistoryPage({super.key, required this.workspace});

  final VehicleWorkspace workspace;

  @override
  State<FirmwareHistoryPage> createState() => _FirmwareHistoryPageState();
}

class _FirmwareHistoryPageState extends State<FirmwareHistoryPage>
    with WidgetsBindingObserver {
  final List<dto.FirmwareUpdate> _items = [];
  String? _nextCursor;
  DateTime? _checkedAt;
  bool _loading = true;
  bool _loaded = false;
  bool _loadingMore = false;
  bool _unsupported = false;
  bool _insufficient = false;
  String? _error;
  String? _moreError;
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
    _token++;
    if (!mounted) return;
    setState(() {
      _items.clear();
      _nextCursor = null;
      _checkedAt = null;
      _loading = false;
      _loaded = false;
      _loadingMore = false;
      _unsupported = false;
      _error = null;
      _moreError = null;
    });
    if (_selectedId == null || workspace.session.current == null) return;
    _load();
  }

  DateTime _now() => widget.workspace.session.now();
  DateTime _wall(DateTime instant) =>
      widget.workspace.calendar?.local(instant) ?? instant.toUtc();
  DateTime _todayWall() => _wall(_now());
  String _dateText(DateTime at) => dates.formatDayTime(_wall(at), _todayWall());
  String _preciseText(DateTime at) => dates.formatPrecise(_wall(at));

  bool get _busy => _loading || _loadingMore;

  Future<void> _load({bool force = false}) async {
    final token = ++_token;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
      _moreError = null;
    });
    try {
      final reads = await OwnerReads.open(widget.workspace, force: force);
      if (!mounted || token != _token) return;
      if (!reads.supports(OwnerFeature.softwareUpdates)) {
        setState(() {
          _items.clear();
          _nextCursor = null;
          _checkedAt = null;
          _unsupported = true;
          _loaded = true;
        });
        return;
      }
      final result = await reads.software(force: force);
      if (!mounted || token != _token) return;
      final data = result.data;
      final unsupported = data.status == 'unsupported';
      final available = data.status == 'available';
      setState(() {
        _unsupported = unsupported;
        _insufficient = data.status == 'insufficient_data';
        _loaded = true;
        _checkedAt = result.checkedAt;
        _items.clear();
        if (available) {
          final seen = <int>{};
          _items.addAll(data.items.where((item) => seen.add(item.id)));
        }
        _nextCursor = unsupported ? null : data.nextCursor;
      });
    } catch (_) {
      if (!mounted || token != _token) return;
      setState(() => _error = messages.readFailedMessage(copy.pageTitle));
    } finally {
      if (mounted && token == _token) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _loadMore() async {
    final cursor = _nextCursor;
    if (_busy || cursor == null) return;
    final token = _token;
    setState(() {
      _loadingMore = true;
      _moreError = null;
    });
    try {
      final reads = await OwnerReads.open(widget.workspace);
      if (!mounted || token != _token) return;
      if (!reads.supports(OwnerFeature.softwareUpdates)) {
        setState(() => _moreError = copy.unsupported);
        return;
      }
      final result = await reads.software(cursor: cursor);
      if (!mounted || token != _token) return;
      final data = result.data;
      if (data.status == 'unsupported') {
        setState(() => _moreError = copy.unsupported);
        return;
      }
      if (data.nextCursor == cursor || data.status == 'insufficient_data') {
        throw const FormatException();
      }
      setState(() {
        final seen = _items.map((item) => item.id).toSet();
        for (final item in data.items) {
          if (seen.add(item.id)) _items.add(item);
        }
        _nextCursor = data.nextCursor;
        _checkedAt = result.checkedAt;
        _moreError = null;
      });
    } catch (_) {
      if (!mounted || token != _token) return;
      setState(
        () => _moreError = messages.paginationFailedMessage(
          copy.paginationObject,
        ),
      );
    } finally {
      if (mounted && token == _token) {
        setState(() => _loadingMore = false);
      }
    }
  }

  String _durationText(dto.FirmwareUpdate update) {
    final duration = firmwareDuration(update);
    if (duration != null) return durations.duration(duration);
    if (update.status == 'ongoing') return copy.durationOngoing;
    return copy.intervalMissing;
  }

  String _endedText(dto.FirmwareUpdate update) {
    final ended = update.endedAt;
    if (ended != null) return _dateText(ended);
    if (update.status == 'ongoing') return copy.endedOngoing;
    return copy.intervalMissing;
  }

  String _intervalText(dto.FirmwareUpdate update) {
    if (!firmwareIntervalKnown(update)) return copy.intervalMissing;
    final seconds = update.intervalSeconds!;
    return durations.duration(Duration(milliseconds: (seconds * 1000).round()));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final calendar = widget.workspace.calendar;
    final content = <Widget>[
      Text(
        copy.subtitle,
        style: type.footnote.copyWith(color: colors.textSecondary),
      ),
      if (calendar?.fallback ?? true)
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s8),
          child: InlineBanner(
            message: messages.timezoneUnreadableMessage(),
            tone: BannerTone.neutral,
          ),
        ),
      if (_loading)
        const Padding(
          padding: EdgeInsets.only(top: MileafSpace.s12),
          child: MileafProgressLine(),
        ),
      if (_error != null && _items.isEmpty && !_loading)
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: StateView(
            kind: StateViewKind.error,
            title: _error!,
            message: copy.errorHint,
            actionLabel: copy.retryAction,
            actionSemanticLabel: copy.retryReading,
            onAction: () => _load(force: true),
          ),
        )
      else if (_unsupported && !_loading)
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: StateView(kind: StateViewKind.empty, title: copy.unsupported),
        )
      else if (_loaded && _items.isEmpty && !_loading && _error == null)
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: StateView(
            kind: StateViewKind.empty,
            title: _insufficient ? copy.insufficient : copy.emptyTitle,
            message: _insufficient ? null : copy.emptyHint,
          ),
        ),
      if (_error != null && _items.isNotEmpty && !_loading)
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: InlineBanner(
            message: _checkedAt == null
                ? _error!
                : messages.staleMessage(_checkedAt!, _now()),
            tone: BannerTone.error,
            actionLabel: copy.retryAction,
            actionSemanticLabel: copy.retryReading,
            onAction: () => _load(force: true),
          ),
        ),
      if (_items.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: Text(
            _nextCursor == null
                ? copy.recordCount(_items.length)
                : copy.loadedCount(_items.length),
            style: type.footnote.copyWith(color: colors.textSecondary),
          ),
        ),
        for (final update in _items)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: _recordCard(context, update),
          ),
        if (_loadingMore)
          const Padding(
            padding: EdgeInsets.only(top: MileafSpace.s12),
            child: MileafProgressLine(),
          ),
        if (_moreError != null)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: InlineBanner(
              message: _moreError!,
              tone: BannerTone.error,
              actionLabel: copy.retryAction,
              actionSemanticLabel: copy.retryReading,
              onAction: _loadMore,
            ),
          ),
        if (_nextCursor != null)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: MileafButton(
              key: const ValueKey('firmware-history-load-more'),
              label: _loadingMore ? copy.loadingMore : copy.loadMore,
              kind: MileafButtonKind.secondary,
              loading: _loadingMore,
              expand: true,
              onPressed: _loadMore,
            ),
          )
        else if (!_loadingMore)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s12),
            child: Text(
              copy.endOfList,
              style: type.footnote.copyWith(color: colors.textSecondary),
            ),
          ),
        if (_checkedAt != null)
          Padding(
            padding: const EdgeInsets.only(top: MileafSpace.s8),
            child: Text(
              copy.checkedNote(_preciseText(_checkedAt!)),
              style: type.footnote.copyWith(color: colors.textSecondary),
            ),
          ),
      ],
      const SizedBox(height: MileafSpace.section),
      const MileafDataNotes(
        groups: [
          MileafDataNoteGroup(
            category: DataNoteCategory.records,
            note: copy.noteOrder,
          ),
          MileafDataNoteGroup(
            category: DataNoteCategory.time,
            note: copy.noteTime,
          ),
          MileafDataNoteGroup(
            category: DataNoteCategory.caliber,
            note: copy.noteYear,
          ),
        ],
      ),
      const SizedBox(height: MileafSpace.section),
    ];
    return Scaffold(
      key: const ValueKey('firmware-history-page'),
      appBar: mileafPageBar(
        context,
        title: const Text(copy.pageTitle),
        actions: [
          MileafIconButton(
            icon: MileafIconName.refresh,
            tooltip: copy.refreshTooltip,
            fill: MileafIconButtonFill.surface,
            onPressed: _busy ? null : () => _load(force: true),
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

  Widget _recordCard(BuildContext context, dto.FirmwareUpdate update) {
    final colors = context.colors;
    final type = context.type;
    // 固件是长期记录，不属于能量域：按 Prism 归入 mutedPlum；升级中的记录
    // 用 mint 提示「正在进行」，完成后退回中性色，状态一眼可辨。
    final hue = MileafHue.mutedPlum;
    final ongoing = update.status == 'ongoing';
    final statusText = ongoing ? copy.ongoing : copy.completed;
    final trimmed = update.version?.trim();
    final versionText = trimmed == null || trimmed.isEmpty
        ? copy.versionLine(null)
        : trimmed;
    final startedText = _dateText(update.startedAt);
    final endedText = _endedText(update);
    final durationText = _durationText(update);
    final previousAt = update.previousCompletedAt;
    final previousText = previousAt == null
        ? copy.previousMissing
        : _dateText(previousAt);
    final intervalText = _intervalText(update);
    final semantic = copy.recordFullSemantic(
      version: versionText,
      status: statusText,
      started: startedText,
      ended: endedText,
      duration: durationText,
      previous: previousText,
      interval: intervalText,
    );
    return Semantics(
      container: true,
      label: semantic,
      child: ExcludeSemantics(
        child: MileafModuleCard(
          key: ValueKey('firmware-update-${update.id}'),
          hue: hue,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Prism S09：徽章 + 版本号（title2）+ 行尾状态胶囊；长版本号
              // 在 Expanded 里换行，不把胶囊挤出卡面。
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MileafIconBadge(MileafIconName.settings, hue: hue),
                  const SizedBox(width: MileafSpace.s12),
                  Expanded(
                    child: Text(
                      versionText,
                      style: type.headline.copyWith(color: colors.text),
                    ),
                  ),
                  const SizedBox(width: MileafSpace.s8),
                  StatusChip(
                    label: statusText,
                    hue: ongoing ? MileafHue.mint : hue,
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: MileafSpace.s12),
              Divider(height: 1, thickness: 1, color: colors.line),
              const SizedBox(height: MileafSpace.s4),
              _field(context, copy.startedLabel, startedText),
              _field(context, copy.endedLabel, endedText),
              _field(
                context,
                copy.durationLabel,
                durationText,
                emphasized: !ongoing && firmwareDuration(update) != null,
              ),
              _field(context, copy.previousLabel, previousText),
              _field(
                context,
                copy.intervalLabel,
                intervalText,
                emphasized: firmwareIntervalKnown(update),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    BuildContext context,
    String label,
    String value, {
    bool emphasized = false,
  }) {
    final colors = context.colors;
    final type = context.type;
    final labelWidget = Text(
      label,
      style: type.footnote.copyWith(color: colors.textSecondary),
    );
    final valueWidget = Text(
      value,
      style: type.body.copyWith(
        color: emphasized ? colors.text : colors.textSecondary,
        fontWeight: emphasized ? FontWeight.w600 : FontWeight.w400,
      ),
    );
    if (MileafLayout.largeText(context)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: MileafSpace.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            labelWidget,
            const SizedBox(height: MileafSpace.inline2),
            valueWidget,
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: MileafSpace.s8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 2, child: labelWidget),
          const SizedBox(width: MileafSpace.s8),
          Expanded(flex: 5, child: valueWidget),
        ],
      ),
    );
  }
}

Future<void> openFirmwareHistory(
  BuildContext context,
  VehicleWorkspace workspace,
) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => FirmwareHistoryPage(workspace: workspace),
    ),
  );
}
