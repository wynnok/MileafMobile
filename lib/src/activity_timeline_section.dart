import 'package:flutter/material.dart';

import 'activity_timeline.dart';
import 'copy/activity.dart' as copy;
import 'copy/dates.dart' as dates;
import 'design/components/components.dart';
import 'design/components/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'owner_contract.g.dart';

/// Shared activity colour identity for timeline cards, chart bands and legend.
MileafHue activityKindHue(ActivityKind kind) => switch (kind) {
  ActivityKind.drive => MileafHue.sky,
  ActivityKind.charging => MileafHue.mint,
  ActivityKind.online => MileafHue.teal,
  ActivityKind.asleep => MileafHue.mutedPlum,
  ActivityKind.offline => MileafHue.coral,
  ActivityKind.unknown => MileafHue.mutedPlum,
};

MileafIconName activityKindIcon(ActivityKind kind) => switch (kind) {
  ActivityKind.drive => MileafIconName.route,
  ActivityKind.charging => MileafIconName.bolt,
  ActivityKind.online => MileafIconName.car,
  ActivityKind.asleep => MileafIconName.moon,
  ActivityKind.offline => MileafIconName.offline,
  ActivityKind.unknown => MileafIconName.clock,
};

/// The activity timeline body used by the battery history page.
///
/// It is presentation-only: page state owns loaded pages, selection and
/// navigation. Events remain in server order inside each natural-day group.
class ActivityTimelineSection extends StatelessWidget {
  const ActivityTimelineSection({
    super.key,
    required this.events,
    required this.status,
    required this.loaded,
    required this.loading,
    required this.loadingMore,
    required this.failed,
    required this.moreFailed,
    required this.hasMore,
    required this.selectedEventId,
    required this.today,
    required this.toWall,
    required this.onRetry,
    required this.onLoadMore,
    required this.onSelectEvent,
    required this.onOpenDrive,
    required this.onOpenCharging,
  });

  final List<ActivityEvent> events;
  final String? status;
  final bool loaded;
  final bool loading;
  final bool loadingMore;
  final bool failed;
  final bool moreFailed;
  final bool hasMore;
  final String? selectedEventId;
  final DateTime today;
  final DateTime Function(DateTime instant) toWall;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;
  final ValueChanged<ActivityEvent>? onSelectEvent;
  final ValueChanged<int> onOpenDrive;
  final ValueChanged<int> onOpenCharging;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    if (loading && !loaded) {
      return Padding(
        padding: const EdgeInsets.only(top: MileafSpace.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const MileafProgressLine(),
            const SizedBox(height: MileafSpace.s8),
            Text(
              copy.loading,
              style: type.footnote.copyWith(color: colors.textMuted),
            ),
          ],
        ),
      );
    }
    if (failed && events.isEmpty && !loading) {
      return Padding(
        padding: const EdgeInsets.only(top: MileafSpace.s12),
        child: StateView(
          kind: StateViewKind.error,
          title: copy.loadFailed,
          message: onSelectEvent == null ? null : copy.loadFailedHint,
          actionLabel: copy.retryAction,
          actionSemanticLabel: copy.retrySemanticLabel,
          onAction: onRetry,
        ),
      );
    }
    if (events.isEmpty) {
      if (loading) {
        return Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: const MileafProgressLine(),
        );
      }
      if (status == 'unsupported') {
        return const Padding(
          padding: EdgeInsets.only(top: MileafSpace.s12),
          child: StateView(kind: StateViewKind.empty, title: copy.unsupported),
        );
      }
      if (status == 'insufficient_data') {
        return const Padding(
          padding: EdgeInsets.only(top: MileafSpace.s12),
          child: StateView(kind: StateViewKind.empty, title: copy.insufficient),
        );
      }
      if (moreFailed) {
        return Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: InlineBanner(
            message: copy.moreFailedHint,
            tone: BannerTone.error,
            actionLabel: copy.moreRetry,
            actionSemanticLabel: copy.moreRetry,
            onAction: onLoadMore,
          ),
        );
      }
      if (hasMore) {
        return Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                copy.incomplete,
                style: type.title2.copyWith(color: colors.text),
              ),
              const SizedBox(height: MileafSpace.s8),
              InlineBanner(
                message: copy.incompleteHint,
                tone: BannerTone.warning,
                actionLabel: copy.loadMore,
                actionSemanticLabel: copy.loadMore,
                onAction: onLoadMore,
              ),
            ],
          ),
        );
      }
      return const Padding(
        padding: EdgeInsets.only(top: MileafSpace.s12),
        child: StateView(
          kind: StateViewKind.empty,
          title: copy.emptyTitle,
          message: copy.emptyHint,
        ),
      );
    }

    final groups = groupActivityEventsByDay(events, toWall);
    final anyOngoing = events.any((event) => event.endedAt == null);
    final children = <Widget>[];
    if (failed) {
      children.add(
        InlineBanner(
          message: copy.retained,
          tone: BannerTone.error,
          actionLabel: copy.retryAction,
          actionSemanticLabel: copy.retrySemanticLabel,
          onAction: onRetry,
        ),
      );
    }
    for (var index = 0; index < groups.length; index++) {
      final group = groups[index];
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: MileafSpace.s12),
          child: MileafGroupCard(
            key: ValueKey('activity-day-${group.day.month}-${group.day.day}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    MileafSpace.s16,
                    MileafSpace.s12,
                    MileafSpace.s16,
                    MileafSpace.s4,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: MileafSpace.s8,
                    runSpacing: MileafSpace.s4,
                    children: [
                      Text(
                        dates.formatDayGroup(group.day, today),
                        style: type.headline.copyWith(color: colors.text),
                      ),
                      Text(
                        copy.eventCount(group.events.length),
                        style: type.footnote.copyWith(color: colors.textMuted),
                      ),
                    ],
                  ),
                ),
                for (
                  var eventIndex = 0;
                  eventIndex < group.events.length;
                  eventIndex++
                ) ...[
                  if (eventIndex > 0)
                    Divider(height: 1, thickness: 1, color: colors.line),
                  _ActivityEventCard(
                    key: ValueKey(
                      'activity-event-${group.events[eventIndex].eventId}',
                    ),
                    event: group.events[eventIndex],
                    selected:
                        group.events[eventIndex].eventId == selectedEventId,
                    today: today,
                    toWall: toWall,
                    onSelect: onSelectEvent,
                    onOpenDrive: onOpenDrive,
                    onOpenCharging: onOpenCharging,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    children.add(
      Padding(
        padding: const EdgeInsets.only(top: MileafSpace.s12),
        child: moreFailed
            ? InlineBanner(
                message: copy.moreFailedHint,
                tone: BannerTone.error,
                actionLabel: copy.moreRetry,
                actionSemanticLabel: copy.moreRetry,
                onAction: onLoadMore,
              )
            : loadingMore
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const MileafProgressLine(),
                  const SizedBox(height: MileafSpace.s8),
                  Text(
                    copy.loadingMore,
                    style: type.footnote.copyWith(color: colors.textMuted),
                  ),
                ],
              )
            : hasMore
            ? InlineBanner(
                message: copy.incompleteHint,
                tone: BannerTone.warning,
                actionLabel: copy.loadMore,
                actionSemanticLabel: copy.loadMore,
                onAction: onLoadMore,
              )
            : const SizedBox.shrink(),
      ),
    );
    children.add(
      Padding(
        padding: const EdgeInsets.only(top: MileafSpace.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              copy.boundaryNote,
              style: type.footnote.copyWith(color: colors.textMuted),
            ),
            if (anyOngoing) ...[
              const SizedBox(height: MileafSpace.s4),
              Text(
                copy.scopeNote,
                style: type.footnote.copyWith(color: colors.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _ActivityEventCard extends StatelessWidget {
  const _ActivityEventCard({
    super.key,
    required this.event,
    required this.selected,
    required this.today,
    required this.toWall,
    required this.onSelect,
    required this.onOpenDrive,
    required this.onOpenCharging,
  });

  final ActivityEvent event;
  final bool selected;
  final DateTime today;
  final DateTime Function(DateTime instant) toWall;
  final ValueChanged<ActivityEvent>? onSelect;
  final ValueChanged<int> onOpenDrive;
  final ValueChanged<int> onOpenCharging;

  bool get _clipped =>
      activityStartsBeforeRange(event) ||
      activityEndsAfterRange(event) ||
      event.endedAt == null;

  List<String> get _badgeLabels => [
    if (activityCrossesDay(event, toWall)) copy.crossDay,
    if (event.endedAt == null) copy.ongoing,
    if (activityStartsBeforeRange(event)) copy.startsBefore,
    if (activityEndsAfterRange(event)) copy.endsAfter,
    if (selected) copy.selectedBadge,
  ];

  String _rangeText(DateTime start, DateTime? end) {
    final startText = dates.formatDayTime(toWall(start), today);
    final endText = end == null
        ? copy.ongoing
        : dates.formatDayTime(toWall(end), today);
    return '$startText ${dates.rangeSeparator} $endText';
  }

  String _semanticLabel(ActivityKind kind) {
    final parts = <String>[
      copy.eventTitle(kind, event.recordId),
      ..._badgeLabels,
      copy.joinParts([
        copy.originalTimeLabel,
        _rangeText(event.startedAt, event.endedAt),
      ]),
      if (_clipped)
        copy.joinParts([
          copy.shownTimeLabel,
          _rangeText(event.intersectionStart, event.intersectionEnd),
        ]),
    ];
    return copy.joinParts(parts);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final kind = activityKindOf(event);
    final hue = activityKindHue(kind);
    final detailLabel = copy.detailActionLabel(kind);
    final hasDetail =
        kind == ActivityKind.drive || kind == ActivityKind.charging;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: onSelect != null,
          onTap: onSelect == null ? null : () => onSelect!(event),
          selected: onSelect == null ? null : selected,
          label: _semanticLabel(kind),
          child: ExcludeSemantics(
            child: InkWell(
              onTap: onSelect == null ? null : () => onSelect!(event),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  MileafSpace.s16,
                  MileafSpace.s12,
                  MileafSpace.s16,
                  MileafSpace.s12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: MileafSpace.s32,
                      height: MileafSpace.s32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hue.solid(colors).withValues(alpha: .16),
                      ),
                      child: Center(
                        child: MileafIcon(
                          activityKindIcon(kind),
                          size: MileafSpace.s16,
                          color: hue.strong(colors),
                        ),
                      ),
                    ),
                    const SizedBox(width: MileafSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            copy.eventTitle(kind, event.recordId),
                            style: type.headline.copyWith(color: colors.text),
                          ),
                          if (_badgeLabels.isNotEmpty) ...[
                            const SizedBox(height: MileafSpace.s4),
                            Wrap(
                              spacing: MileafSpace.s4,
                              runSpacing: MileafSpace.s4,
                              children: [
                                for (final label in _badgeLabels)
                                  _EventBadge(
                                    label: label,
                                    emphasized: label == copy.selectedBadge,
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: MileafSpace.s8),
                          _EventTimeLine(
                            label: copy.originalTimeLabel,
                            value: _rangeText(event.startedAt, event.endedAt),
                          ),
                          if (_clipped) ...[
                            const SizedBox(height: MileafSpace.s4),
                            _EventTimeLine(
                              label: copy.shownTimeLabel,
                              value: _rangeText(
                                event.intersectionStart,
                                event.intersectionEnd,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (hasDetail)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              MileafSpace.s16,
              0,
              MileafSpace.s16,
              MileafSpace.s4,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: MileafButton(
                key: ValueKey('activity-detail-${event.eventId}'),
                label: detailLabel,
                kind: MileafButtonKind.ghost,
                onPressed: () {
                  if (kind == ActivityKind.drive) {
                    onOpenDrive(event.recordId);
                  } else {
                    onOpenCharging(event.recordId);
                  }
                },
              ),
            ),
          ),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? colors.accentSoft : Colors.transparent,
      ),
      child: content,
    );
  }
}

class _EventTimeLine extends StatelessWidget {
  const _EventTimeLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    if (MileafLayout.largeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: type.caption.copyWith(color: colors.textMuted)),
          const SizedBox(height: MileafSpace.s4),
          Text(value, style: type.subheadline.copyWith(color: colors.text)),
        ],
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: label,
            style: type.caption.copyWith(color: colors.textMuted),
          ),
          TextSpan(
            text: '  $value',
            style: type.subheadline.copyWith(color: colors.text),
          ),
        ],
      ),
      style: type.subheadline.copyWith(color: colors.text),
    );
  }
}

class _EventBadge extends StatelessWidget {
  const _EventBadge({required this.label, this.emphasized = false});

  final String label;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final background = emphasized ? colors.accentStrong : colors.segmentTrack;
    final foreground = emphasized ? colors.textOnAccent : colors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: MileafSpace.s8,
        vertical: MileafSpace.s4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: MileafRadius.fullAll,
      ),
      child: Text(label, style: type.caption.copyWith(color: foreground)),
    );
  }
}
