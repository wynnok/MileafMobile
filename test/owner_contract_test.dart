import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/owner_contract.g.dart';
import 'package:mileaf/src/owner_reads.dart';

import 'support/owner_fixtures.dart';

void main() {
  test(
    'owner slice freezes six authenticated GETs with resolvable references',
    () {
      final spec = jsonDecode(
        File('docs/contracts/openapi-owner-0.4.0.json').readAsStringSync(),
      );
      final paths = spec['paths'] as Map;
      const prefix = '/v1/vehicles/{vehicle_id}/';
      expect(
        paths.keys,
        unorderedEquals([
          '/v1/meta',
          for (final name in [
            'battery-history',
            'activity-timeline',
            'vehicle-observations/latest',
            'environment-history',
            'software-updates',
          ])
            '$prefix$name',
        ]),
      );
      for (final path in paths.values) {
        expect(path.keys, ['get']);
        expect(path['get']['security'], [
          {'HTTPBearer': []},
        ]);
      }
      final schemas = spec['components']['schemas'] as Map;
      final seen = <String>{};
      void visit(dynamic node) {
        if (node is Map) {
          if (node[r'$ref'] case final String ref) {
            final name = ref.split('/').last;
            expect(schemas.containsKey(name), isTrue, reason: name);
            if (seen.add(name)) visit(schemas[name]);
          }
          node.values.forEach(visit);
        } else if (node is List) {
          node.forEach(visit);
        }
      }

      visit(paths);
      expect(schemas.keys, unorderedEquals(seen));
    },
  );
  test('typed history preserves zero, null, rejects invalid status and malformed points', () {
    final json = ownerHistory();
    final dto = OwnerResultBatteryHistoryPoint.fromJson(json);
    expect(dto.items.first.socPct, 0);
    expect(dto.items.first.usableSocPct, isNull);
    expect(dto.thresholds['max_gap_seconds'], 300);
    expect(
      () =>
          OwnerResultBatteryHistoryPoint.fromJson({...json, 'status': 'other'}),
      throwsFormatException,
    );
    json['items'][0]['soc_pct'] = '0';
    expect(
      () => OwnerResultBatteryHistoryPoint.fromJson(json),
      throwsFormatException,
    );
    json['items'][0].remove('soc_pct');
    expect(
      () => OwnerResultBatteryHistoryPoint.fromJson(json),
      throwsFormatException,
    );
  });
  test('only explicit v1 booleans enable a feature independently', () {
    for (final meta in [
      {'version': '0.4.0'},
      {
        'owner_experience': {
          'features': {'battery_history': true},
        },
      },
      ownerMeta()..['owner_experience']['contract_version'] = 'future',
    ]) {
      expect(ownerFeatures(meta), isEmpty);
    }
    expect(
      ownerFeatures(
        ownerMeta(
          features: {
            'software_updates': true,
            'battery_history': 'true',
            'activity_timeline': false,
            'other': true,
          },
        ),
      ),
      {OwnerFeature.softwareUpdates},
    );
  });
  test('history uses explicit gaps and marks unknown coverage separately', () {
    for (final truncated in [true, false]) {
      final dto = OwnerResultEnvironmentHistoryPoint.fromJson(
        ownerHistory(environment: true, truncated: truncated),
      );
      expect(dto.items.first.outsideTempC, -4.5);
      final gaps = OwnerGaps.parse(dto.gaps)!;
      expect(gaps.truncated, truncated);
      expect(gaps.items.first.end, DateTime.utc(2026, 12, 1, 1));
    }
    expect(OwnerGaps.parse(null), isNull);
    expect(
      () => OwnerGaps.parse({'items': [], 'truncated': 0}),
      throwsFormatException,
    );
  });
}
