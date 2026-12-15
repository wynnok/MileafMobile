import 'package:flutter/material.dart';

import '../../copy/dates.dart' as copy_dates;
import '../../copy/periods.dart' as periods;
import '../../statistics_period.dart';
import '../../workspace.dart';
import '../tokens.dart';
import 'chip.dart';
import 'chip_row.dart';
import 'date_range_sheet.dart';
import 'sheet.dart';

class StatisticsPeriodControls extends StatelessWidget {
  const StatisticsPeriodControls({
    super.key,
    required this.selection,
    required this.calendar,
    required this.now,
    required this.onChanged,
    this.editor,
    this.trailing,
    this.records = false,
    this.showRange = true,
    this.semanticLabel,
    this.minimumYear = 1900,
  });
  final StatisticsSelection selection;
  final Widget? trailing;
  final bool records, showRange;
  final String? semanticLabel;
  final int minimumYear;
  StatisticsSelection get primary => records
      ? const StatisticsSelection.records()
      : const StatisticsSelection();
  static const recent = StatisticsSelection(period: StatisticsPeriod.recent);
  bool matches(StatisticsSelection s) =>
      selection.period == s.period &&
      selection.offset == s.offset &&
      selection.recentDays == s.recentDays;
  Widget steps(ValueChanged<StatisticsSelection> choose) {
    final back = selection.step(-1);
    final forward = selection.step(1);
    final target = selection.step(-selection.offset) ?? primary;
    return Wrap(
      children: [
        if (back != null)
          TextButton(
            onPressed: back.dates(calendar, now).first.year < minimumYear
                ? null
                : () => choose(back),
            child: const Text(periods.previous),
          ),
        TextButton(
          onPressed: matches(target) ? null : () => choose(target),
          child: Text(periods.returnTo(target.label)),
        ),
        if (back != null)
          TextButton(
            onPressed: forward == null ? null : () => choose(forward),
            child: const Text(periods.next),
          ),
      ],
    );
  }

  final CalendarContext calendar;
  final DateTime now;
  final ValueChanged<StatisticsSelection> onChanged;

  /// Wraps the page-owned modal date editor, so closing it is not mistaken for
  /// a reading-route return: the editor's own completion already loads the
  /// period the owner picked.
  final Future<R> Function<R>(Future<R> Function())? editor;

  /// R27/PD10：自定义期间走共享日期区间弹层；本周/本年等预设在弹层内，
  /// 校验（不晚于今天、最长 730×24 小时）与回调由本页注入。
  Future<void> custom(BuildContext context) async {
    final today = calendar.local(now);
    final dates = selection.dates(calendar, now);
    Future<Object?> open() => showMileafSheet<Object>(
      context: context,
      title: periods.choose,
      style: MileafSheetStyle.edge,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          steps((s) => Navigator.pop(sheetContext, s)),
          ChipRow(
            alignment: WrapCrossAlignment.start,
            children: [
              for (final preset in const [
                StatisticsSelection(period: StatisticsPeriod.week),
                StatisticsSelection(period: StatisticsPeriod.month),
                StatisticsSelection(period: StatisticsPeriod.year),
                StatisticsSelection(period: StatisticsPeriod.week, offset: -1),
                StatisticsSelection(period: StatisticsPeriod.month, offset: -1),
                StatisticsSelection(period: StatisticsPeriod.year, offset: -1),
                recent,
              ])
                StatusChip(
                  label: preset.label.replaceAll(' ', ''),
                  selected: matches(preset),
                  onTap: () => Navigator.pop(sheetContext, preset),
                ),
            ],
          ),
          const SizedBox(height: MileafSpace.s12),
          MileafDateRangeSheet(
            initialRange: DateTimeRange(start: dates.first, end: dates.last),
            firstDate: DateTime(minimumYear),
            lastDate: today,
            today: today,
            validator: (start, end) {
              if (end.isAfter(DateTime(today.year, today.month, today.day))) {
                return periods.futureEnd;
              }
              if (start.isAfter(end)) return periods.reversed;
              if (start.year < minimumYear) {
                return periods.earliest(minimumYear);
              }
              try {
                if (!records) {
                  StatisticsSelection.custom(start, end).resolve(calendar, now);
                }
                return null;
              } on FormatException catch (e) {
                return e.message;
              }
            },
          ),
          if (records) const Text(periods.recordsOnly),
        ],
      ),
    );
    final value = await (editor?.call(open) ?? open());
    if (value is StatisticsSelection && context.mounted) {
      onChanged(value);
    } else if (value is DateTimeRange && context.mounted) {
      onChanged(StatisticsSelection.custom(value.start, value.end));
    }
  }

  /// Quick periods and the shared custom-date entry, with a visible custom range.
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      MileafPeriodRow(
        trailing: trailing,
        children: [
          for (final s in [primary, recent])
            StatusChip(
              label: s.label.replaceAll(' ', ''),
              selected: matches(s),
              onTap: () => onChanged(s),
            ),
          StatusChip(
            label: periods.custom,
            semanticLabel: semanticLabel,
            selected: !matches(primary) && !matches(recent),
            onTap: () => custom(context),
          ),
        ],
      ),
      if (selection.offset != 0) steps(onChanged),
      if (showRange && selection.period == StatisticsPeriod.custom) ...[
        const SizedBox(height: MileafSpace.s8),
        Text(
          copy_dates.formatRange(
            selection.start!,
            selection.end!,
            today: calendar.local(now),
          ),
        ),
      ],
    ],
  );
}
