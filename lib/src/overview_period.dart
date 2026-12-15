import 'statistics_period.dart';
import 'workspace.dart';

/// Keep the overview's daily series and pass its inclusive dates to topics.
class OverviewWindow {
  factory OverviewWindow(
    StatisticsSelection selection,
    CalendarContext calendar,
    DateTime now,
  ) {
    final w = selection.resolve(calendar, now);
    return OverviewWindow._(
      StatisticsWindow(w.from, w.to, 'day'),
      calendar,
      selection.period,
    );
  }

  OverviewWindow._(
    this.current,
    CalendarContext calendar,
    StatisticsPeriod period,
  ) : selection = StatisticsSelection.custom(
        calendar.local(current.from),
        calendar.local(current.to.subtract(const Duration(microseconds: 1))),
      ),
      previous = referenceWindow(current, calendar, period);

  OverviewWindow effective(
    Map<String, dynamic> body,
    CalendarContext calendar,
    StatisticsPeriod period,
  ) {
    final actual = current.effective(body);
    return identical(actual, current)
        ? this
        : OverviewWindow._(actual, calendar, period);
  }

  final StatisticsWindow current;
  final StatisticsWindow? previous;
  final StatisticsSelection selection;
}
