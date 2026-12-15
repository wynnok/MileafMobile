import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/src/api.dart';
import 'package:mileaf/src/auth_contract.g.dart';
import 'package:mileaf/src/session.dart';
import 'package:mileaf/src/workspace.dart';
import 'package:mileaf/src/owner_reads.dart';

import 'support/test_trust_store.dart' show MemoryTrustStore;
import 'support/session_store.dart';
import 'support/vehicle_preferences.dart';
import 'support/owner_fixtures.dart';

http.Response ok(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {
    'cache-control': 'max-age=30',
    'content-type': 'application/json; charset=utf-8',
    'etag': '"one"',
  },
);
SiteSession site(String name) => SiteSession(
  SiteAddress.parse('https://$name.example'),
  'fixture',
  DateTime.now().add(const Duration(days: 1)),
  0,
);
VehicleWorkspace setupWorkspace(
  Future<http.Response> Function(http.Request) handler,
) {
  final session =
      SessionController(
          MileafApi(MockClient(handler), trustStore: MemoryTrustStore()),
          MemorySessionStore(),
        )
        ..current = site('first')
        ..vehicles = [
          for (final id in [1, 2])
            Vehicle(
              id: id,
              name: null,
              model: null,
              vinSuffix: '0000',
              state: null,
              battery: null,
              freshness: Freshness(lastPositionAt: null, lastStateAt: null),
            ),
        ];
  final workspace = VehicleWorkspace(session, MemoryVehiclePreferences())
    ..select(1);
  addTearDown(session.dispose);
  addTearDown(workspace.dispose);
  return workspace;
}

void main() {
  final range = OwnerRange(
    DateTime.parse(ownerStart),
    DateTime.parse(ownerEnd),
    'UTC',
  );
  test('capability cache and late responses stay within selected vehicle and session', () async {
    var calls = 0;
    late VehicleWorkspace w;
    w = setupWorkspace((r) async {
      if (r.url.path == '/v1/meta') {
        expect(r.url.query, isEmpty);
        calls++;
        return ok(
          calls == 1 ? ownerMeta(features: {'battery_history': true}) : {},
        );
      }
      w.select(2);
      return ok(ownerHistory());
    });
    final reads = await OwnerReads.open(w);
    expect(reads.supports(OwnerFeature.batteryHistory), isTrue);
    await expectLater(reads.latest(), throwsA(isA<ApiFailure>()));
    await expectLater(reads.battery(range), throwsA(isA<ApiFailure>()));
    expect(reads.supports(OwnerFeature.batteryHistory), isFalse);
    expect(
      (await OwnerReads.open(w)).supports(OwnerFeature.batteryHistory),
      isFalse,
    );
    w.select(1);
    expect(reads.supports(OwnerFeature.batteryHistory), isFalse);
    final same = await OwnerReads.open(w);
    expect(calls, 2);
    w.session.current = site('first');
    expect(same.supports(OwnerFeature.batteryHistory), isFalse);
    await OwnerReads.open(w);
    w.session.current = site('second');
    await OwnerReads.open(w);
    expect(calls, 4);
  });
  test('GETs preserve intersecting events, raw gaps, wheel states and full-history predecessor', () async {
    final w = setupWorkspace((r) async {
      expect(r.method, 'GET');
      expect(r.headers.containsKey('authorization'), isTrue);
      if (r.url.path == '/v1/meta') return ok(ownerMeta());
      expect(r.url.path, startsWith('/v1/vehicles/1/'));
      final q = r.url.queryParameters;
      switch (r.url.path.split('/1/').last) {
        case 'vehicle-observations/latest':
          expect(q, isEmpty);
          return ok(ownerLatest());
        case 'software-updates':
          expect(q.containsKey('from'), isFalse);
          return ok(ownerFirmware(second: q['cursor'] == 'older'));
        case 'activity-timeline':
          expect(q['from'], '2026-12-01T00:00:00.000Z');
          expect(q['tz'], 'UTC');
          return ok(ownerTimeline(second: q['cursor'] == 'page+2='));
        case 'environment-history':
          expect(q['max_points'], '2');
          return ok(ownerHistory(environment: true));
        case 'battery-history':
          return ok(ownerHistory(truncated: true));
        default:
          fail('unexpected route');
      }
    });
    final reads = await OwnerReads.open(w);
    expect((await reads.battery(range)).data.gaps!['truncated'], true);
    expect(
      (await reads.environment(
        range,
        maxPoints: 2,
      )).data.items.first.insideTempC,
      0,
    );
    final metrics = (await reads.latest()).data.items.single.metrics;
    expect(metrics['outside_temp_c']!.value, -5);
    expect(metrics['tpms_fr_bar']!.value, isNull);
    expect(metrics['tpms_rl_bar']!.status, 'unsupported');
    expect(metrics['tpms_rr_bar']!.value, 0);
    final events = (await reads.timeline(range)).data;
    expect(events.items.map((e) => e.eventId), ['state_segment:7', 'drive:7']);
    final open = (await reads.timeline(
      range,
      cursor: events.nextCursor,
    )).data.items.single;
    expect(open.endedAt, isNull);
    expect(open.intersectionStart.isAfter(open.startedAt), isTrue);
    final first = (await reads.software()).data;
    expect(first.items.single.intervalSeconds, 82800);
    expect(first.items.single.version, isNull);
    final older = (await reads.software(cursor: first.nextCursor))
        .data
        .items
        .single;
    expect(older.intervalSeconds, isNull);
    expect(first.items.single.previousCompletedAt, older.endedAt);
  });
  test('retry metadata, distinguish empty statuses, revalidate and reject wrong vehicle', () async {
    var calls = 0;
    final w = setupWorkspace((r) async {
      switch (++calls) {
        case 1:
          return http.Response('{}', 503);
        case 2:
          return ok(ownerMeta());
        case 3:
          return ok(ownerResult('position-history-v1', status: 'unsupported'));
        case 4:
          expect(r.headers['if-none-match'], '"one"');
          return http.Response('', 304);
        case 5:
          return ok(
            ownerResult('environment-history-v1', status: 'no_records'),
          );
        case 6:
          return ok(
            ownerResult('activity-timeline-v1', status: 'insufficient_data'),
          );
        case 7:
          return ok(ownerFirmware()..['query']['vehicle_id'] = 2);
        case 8:
          return ok(
            ownerLatest()
              ..['items'][0]['metrics']['inside_temp_c']['value'] = false,
          );
        default:
          return http.Response('{}', 429, headers: {'retry-after': '60'});
      }
    });
    await expectLater(
      OwnerReads.open(w),
      throwsA(isA<BusinessFailure>().having((e) => e.status, 'status', 503)),
    );
    final reads = await OwnerReads.open(w, force: true);
    expect((await reads.battery(range)).data.status, 'unsupported');
    expect(
      (await reads.battery(range, force: true)).data.status,
      'unsupported',
    );
    expect((await reads.environment(range)).data.status, 'no_records');
    expect((await reads.timeline(range)).data.status, 'insufficient_data');
    await expectLater(reads.software(), throwsFormatException);
    await expectLater(reads.latest(), throwsFormatException);
    for (var i = 0; i < 2; i++) {
      await expectLater(
        reads.latest(force: true),
        throwsA(isA<BusinessFailure>().having((e) => e.status, 'status', 429)),
      );
    }
    expect(calls, 9);
  });
  test(
    'range echo must match the request, allowing only the Server as_of cap',
    () async {
      var bad = false;
      final w = setupWorkspace((r) async {
        if (r.url.path == '/v1/meta') return ok(ownerMeta());
        final json = ownerTimeline();
        json['query']['tz'] = bad ? 'Asia/Shanghai' : 'UTC';
        return ok(json);
      });
      final reads = await OwnerReads.open(w);
      final future = OwnerRange(
        range.from,
        range.to.add(const Duration(hours: 2)),
        'UTC',
      );
      expect((await reads.timeline(future)).data.asOf, range.to);
      bad = true;
      await expectLater(
        reads.timeline(future, force: true),
        throwsFormatException,
      );
    },
  );
}
