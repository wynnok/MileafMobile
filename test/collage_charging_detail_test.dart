import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/main.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/map/map_consent.dart';
import 'package:mileaf/src/map/map_key.dart';
import 'package:mileaf/src/map/map_panel.dart';
import 'package:mileaf/src/map/map_platform.dart';

import 'support/fake_map_platform.dart';
import 'support/map_key_fixture.dart';

import 'package:mileaf/src/workspace.dart';

import 'support/session_store.dart';
import 'support/vehicle_preferences.dart';
import 'support/test_trust_store.dart' show MemoryTrustStore;
import 'charging_expansion_test.dart' show detailV2, seriesV2;
import 'charging_test.dart' show MemoryCurrency;

Map<String, dynamic> fixture(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync())
        as Map<String, dynamic>;
http.Response response(Object body, {Map<String, String> headers = const {}}) =>
    http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8', ...headers},
    );
Widget app(
  http.Client client, {
  MemoryCurrency? currency,
  MapConsentController? mapConsent,
  MapPlatform? mapPlatform,
  MapKeyController? mapKeys,
}) => MileafApp(
  client: client,
  mapConsent: mapConsent,
  mapPlatform: mapPlatform,
  mapKeys: mapKeys,
  trustStore: MemoryTrustStore(),
  sessionStore: MemorySessionStore()
    ..value = jsonEncode({
      'site': 'https://example.com/prefix',
      'token': 'test',
      'expires_at': '2099-01-01T00:00:00Z',
    }),
  vehiclePreferences: MemoryVehiclePreferences(),
  currencyPreferences: currency,
  calendar: () async => CalendarContext('UTC'),
  now: () => DateTime.utc(2026, 3, 30, 12),
);
http.Response initial(http.Request request) {
  if (request.url.path.endsWith('/stats')) {
    return response(fixture('driving-stats'));
  }
  if (request.url.path.endsWith('/vehicles')) {
    return http.Response(
      File('test/fixtures/vehicles.json').readAsStringSync(),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
  if (request.url.path.endsWith('/charging-sessions')) {
    return response(fixture('charging-sessions'));
  }
  final summary = fixture('summary');
  summary['last_charge']['id'] = 1;
  return response(summary);
}

Future<void> openDetail(WidgetTester tester, Widget application) async {
  await tester.pumpWidget(application);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text('最近充电').hitTestable(), 300);
  await tester.tap(find.text('最近充电').hitTestable());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('360x800充电详情先展示主要结果和完整默认功率图', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/charging-sessions/1')) {
        return response(fixture('charging-detail'));
      }
      if (request.url.path.endsWith('/charging-sessions/1/series')) {
        return response(fixture('charging-series'));
      }
      return initial(request);
    });
    await openDetail(tester, app(client));
    expect(find.textContaining('服务端采样'), findsNothing);
    expect(find.textContaining('采样峰值不等同原始峰值'), findsNothing);
    // P05：身份行与电量卡在上，标题写「充电过程」。
    expect(find.text('充电过程'), findsOneWidget);
    expect(find.text('40% → 70%'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('40% → 70%')).dy,
      lessThan(tester.getTopLeft(find.text('充入电量')).dy),
    );
    final graph = tester.getRect(find.byKey(const Key('charging-time-chart')));
    // §6 充电详情：功率绘图区至少 120 可见。
    expect(800 - graph.top, greaterThanOrEqualTo(120));
    expect(graph.top, greaterThan(0));
  });
  testWidgets('充电过程九项指标折行后与图表左右对齐', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/charging-sessions/1')) {
        return response(detailV2());
      }
      if (request.url.path.endsWith('/charging-sessions/1/series')) {
        final body = seriesV2();
        body['capabilities']['fields'].addAll({
          'actual_current_a': true,
          'pilot_current_a': true,
          'outside_temp_c': true,
          'rated_range_km': true,
          'ideal_range_km': true,
          'charge_energy_added_kwh': true,
        });
        return response(body);
      }
      return initial(request);
    });
    await openDetail(tester, app(client));
    expect(
      find.descendant(
        of: find.byType(TimeSeriesChart),
        matching: find.byType(StatusChip),
      ),
      findsNWidgets(9),
    );
    final track = tester.getRect(find.byKey(MileafChipKeys.track));
    final plot = tester.getRect(find.byKey(const Key('charging-time-chart')));
    expect((track.left, track.right), (plot.left, plot.right));
  });

  for (final state in ['normal', 'missing', 'tile-failure']) {
    testWidgets('充电地点地图 $state 保留SOC和功率结果且不泄漏站点凭据', (tester) async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/charging-sessions/1')) {
          final body = fixture('charging-detail');
          if (state == 'missing') {
            body['location']['lat'] = null;
            body['location']['lon'] = null;
          }
          return response(body);
        }
        if (request.url.path.endsWith('/charging-sessions/1/series')) {
          return response(fixture('charging-series'));
        }
        return initial(request);
      });
      final fake = FakeMapPlatform();
      final consent = MapConsentController();
      await consent.grant('高德地图');
      final keys = await configuredMapKeys();
      addTearDown(keys.dispose);
      await openDetail(
        tester,
        app(client, mapConsent: consent, mapPlatform: fake, mapKeys: keys),
      );
      await tester.scrollUntilVisible(find.text('40% → 70%'), 200);
      expect(find.text('40% → 70%'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('充电过程'), 200);
      expect(find.text('充电过程'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('充电地点').hitTestable(), 240);
      if (state == 'missing') {
        expect(find.text('没有有效轨迹坐标'), findsOneWidget);
        expect(fake.builds, 0);
      } else if (state == 'tile-failure') {
        fake.fail();
        await tester.pumpAndSettle();
        expect(find.textContaining('地图暂不可用'), findsOneWidget);
      } else {
        fake.completeLoad('GS(test)');
        await tester.pumpAndSettle();
        expect(fake.scene, isNotNull);
        expect(find.textContaining('GS(test)'), findsOneWidget);
        final map = find.byType(MapPanel);
        final card = find.ancestor(
          of: map,
          matching: find.byType(MileafGroupCard),
        );
        expect(tester.getRect(map), tester.getRect(card));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
