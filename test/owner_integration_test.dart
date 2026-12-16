import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mileaf/src/drive_detail_page.dart';
import 'package:mileaf/src/charging_detail.dart';
import 'package:mileaf/src/environment_history_chart.dart';
import 'package:mileaf/src/workspace.dart';

import 'battery_history_page_test.dart'
    show BatteryServer, activityEvent, moment;
import 'overview_battery_entry_test.dart' show overviewHandler;
import 'overview_visualization_test.dart'
    show openOverviewVisual, overviewFixture, overviewResponse;
import 'support/owner_fixtures.dart';
import 'support/s08_server.dart';

void main() {
  testWidgets('S09 从同一概览往返两类活动详情、车况与固件末页，历史按需读取', (t) async {
    final history = BatteryServer(moment)
      ..timelineItems = [
        for (final kind in ['charging_session', 'drive'])
          activityEvent(
            kind: kind,
            eventId: kind,
            startedAt: '2026-12-01T02:00:00Z',
            endedAt: '2026-12-01T03:00:00Z',
            intersectionStart: '2026-12-01T02:00:00Z',
            intersectionEnd: '2026-12-01T03:00:00Z',
          ),
      ];
    final vehicle = S08Server(moment);
    final base = overviewHandler(
      meta: {...overviewFixture('meta'), ...ownerMeta()},
    );
    final opened = <String>[];
    await openOverviewVisual(
      t,
      (request) async {
        expect(request.method, 'GET');
        final path = request.url.path.replaceFirst('/prefix', '');
        final local = http.Request('GET', request.url.replace(path: path));
        if (path.endsWith('/activity-timeline') ||
            path.endsWith('/battery-history')) {
          return history.handle(local);
        }
        if (path.endsWith('/latest') ||
            path.endsWith('/environment-history') ||
            path.endsWith('/software-updates')) {
          return vehicle.handle(local);
        }
        for (final (resource, fixture) in [
          ('drives', 'drive'),
          ('charging-sessions', 'charging'),
        ]) {
          if (path.endsWith('/$resource/1')) {
            opened.add(resource);
            return overviewResponse(
              overviewFixture('$fixture-detail')
                ..['started_at'] = '2026-12-01T02:00:00Z'
                ..['ended_at'] = '2026-12-01T03:00:00Z'
                ..['duration_min'] = 60,
            );
          }
          if (path.endsWith('/$resource/1/series')) {
            return overviewResponse(overviewFixture('$fixture-series'));
          }
        }
        return base(request);
      },
      now: () => moment,
      calendar: () async => CalendarContext('UTC'),
      briefing: true,
      ownerCapabilities: true,
    );
    expect(history.paths, isEmpty);
    expect(vehicle.paths, isEmpty);
    Future<void> tap(Finder target) async {
      await Scrollable.ensureVisible(t.element(target), alignment: .5);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    Future<void> back() async {
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
    }

    await tap(find.text('电量历史'));
    for (final (kind, page) in [
      ('drive', DriveDetailPage),
      ('charging_session', ChargingDetailPage),
    ]) {
      final action = find.byKey(ValueKey('activity-detail-$kind'));
      await tap(action);
      expect(find.byType(page), findsOneWidget);
      await back();
      expect(action.hitTestable(), findsOneWidget);
    }
    expect(opened, ['drives', 'charging-sessions']);
    expect(history.historyCalls, 1);
    expect(history.timelineCalls, 1);
    await back();
    await tap(find.text('车况详情'));
    expect(find.byType(EnvironmentHistoryChart), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('左前轮，2.50 bar')), findsOneWidget);
    expect(vehicle.softwareCalls, 0);
    await tap(find.text('更新履历'));
    await tap(find.byKey(const ValueKey('firmware-history-load-more')));
    expect(vehicle.softwareQueries.last['cursor'], 'older');
    expect(find.text('已显示全部更新记录'), findsOneWidget);
    await back();
    await back();
    expect(find.text('电量历史'), findsOneWidget);
    expect(vehicle.environmentCalls, 1);
    expect(vehicle.latestCalls, 1);
  });
}
