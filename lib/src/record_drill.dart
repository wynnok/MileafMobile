import 'package:flutter/material.dart';

import 'copy/dates.dart' as dates;
import 'copy/records.dart' as copy;
import 'design/components/components.dart';

import 'drives_page.dart';
import 'charging_page.dart';
import 'charging_detail.dart';
import 'currency.dart';
import 'statistics_period.dart';
import 'workspace.dart';

/// Keep the chart readout and the record action on the same calendar bucket.
String bucketReadout(
  StatisticsWindow window,
  CalendarContext calendar,
  DateTime now,
  DateTime start,
) {
  final local = calendar.local(start);
  final today = calendar.local(now);
  return switch (window.bucket) {
    'month' => dates.formatMonth(local, today),
    'week' =>
      recordWindow(window, calendar, start)?.range(calendar, now)?.text ?? '—',
    _ => dates.formatDay(local, today),
  };
}

String Function(DateTime) bucketTicks(
  StatisticsWindow window,
  CalendarContext calendar,
  DateTime now,
  List<DateTime> times,
) {
  final today = calendar.local(now);
  if (window.bucket == 'month') {
    return (time) => dates.formatAxisMonth(calendar.local(time), today);
  }
  if (window.bucket == 'week') {
    return (time) => dates.formatAxisWeekBucket(calendar.local(time), today);
  }
  final labels = dates.formatAxisDayTicks(
    times.map(calendar.local).toList(),
    today,
  );
  final ticks = Map<DateTime, String>.fromIterables(times, labels);
  return (time) => ticks[time] ?? dates.formatDay(calendar.local(time), today);
}

String recordLabel(
  VehicleWorkspace ws,
  StatisticsWindow window, {
  bool charging = false,
}) => copy.viewRecords(
  window.bucket == 'day'
      ? null
      : window.range(ws.calendar!, ws.session.now())!.text,
  charging: charging,
);

Future<void> openDriveRecords(
  BuildContext context,
  VehicleWorkspace ws,
  StatisticsWindow window,
  ValueChanged<int>? onRecord,
  String metric,
) => _openRecords(
  context,
  ws,
  copy.driveRecords,
  DrivesPage(
    workspace: ws,
    initialWindow: window,
    sourceMetric: metric,
    onRecord: onRecord,
  ),
);

Future<void> _openRecords(
  BuildContext context,
  VehicleWorkspace ws,
  String title,
  Widget page,
) {
  final revision = ws.revision;
  return Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (context) => Scaffold(
        appBar: mileafPageBar(context, title: Text(title)),
        body: ListenableBuilder(
          listenable: ws,
          builder: (context, _) => revision == ws.revision
              ? page
              : const Center(child: Text(copy.readingChanged)),
        ),
      ),
    ),
  );
}

/// Root charts are unfiltered. Never silently widen a filtered aggregate.
String? recordBasis(
  Map<String, dynamic>? body,
  VehicleWorkspace workspace, {
  required bool charging,
}) {
  if (body == null) return null;
  final query = body['query'];
  if (query != null && query is! Map) return null;
  if (query is Map &&
      (query.containsKey('tz') &&
              query['tz'] != workspace.calendar?.identifier ||
          query.containsKey('vehicle_id') &&
              query['vehicle_id'] != workspace.selectedId)) {
    return null;
  }
  final filters = query?['filters'];
  if (filters != null &&
      (filters is! Map || filters.values.any((v) => v != null))) {
    return null;
  }
  final basis = query?['time_basis'] ?? (charging ? 'ended_at' : 'started_at');
  if (basis == 'started_at') return 'started_at';
  return charging && basis == 'ended_at' ? 'ended_at' : null;
}

Future<void> openChargeRecords(
  BuildContext context,
  VehicleWorkspace ws,
  CurrencySettings currency,
  StatisticsWindow window,
  String basis, {
  required String metric,
  void Function(String, int)? onRecord,
}) {
  final calendar = ws.calendar!;
  final filter = ChargingFilter()
    ..selection = StatisticsSelection.custom(
      calendar.local(window.from),
      calendar.local(window.to.subtract(const Duration(microseconds: 1))),
    );
  return _openRecords(
    context,
    ws,
    copy.chargeRecords,
    ChargingPage(
      workspace: ws,
      currency: currency,
      filter: filter,
      initialEntry: ChargingEntry(
        from: window.from,
        to: window.to,
        chartBasis: basis,
        sourceMetric: metric,
      ),
      onRecord:
          onRecord ?? (_, id) => openChargingDetail(context, ws, currency, id),
    ),
  );
}
