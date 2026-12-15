// S08 OX-A08 / OX-A09 样张入口（评审包）。opt-in：未设置 MILEAF_RENDER_OUTPUT 时跳过。
// 机位覆盖 390×844、360×800，浅深色和 200% 大字号；夹具为合成只读响应，
// 不是实际站点证据。输出到协调会话指定的 build/ox-s08-renders/。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/firmware_history_page.dart';
import 'package:mileaf/src/overview_contract.g.dart' as dto;
import 'package:mileaf/src/vehicle_detail_page.dart';

import 'support/owner_fixtures.dart';
import 'support/render_fonts.dart';
import 'support/render_png.dart';
import 'support/s08_server.dart';

const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
const fontPath = String.fromEnvironment('MILEAF_RENDER_FONT');
final moment = DateTime.utc(2026, 12, 2, 0, 30);

dto.Summary _summary() {
  final body = s08SummaryBody();
  body['vehicle'] = {
    'id': 1,
    'name': '行笺通勤车',
    'model': '3',
    'vin_suffix': '8K42',
  };
  body['state'] = {'value': 'charging', 'since': '2026-12-01T22:50:00Z'};
  body['battery'] = {'level': 68, 'range_km': 320.0, 'range_kind': 'rated'};
  body['odometer_km'] = 10020.0;
  body['charging_power_kw'] = 11.0;
  body['firmware'] = {
    'version': '2026.44.1',
    'installed_at': '2026-11-20T03:20:00Z',
  };
  body['freshness'] = {
    'last_position_at': '2026-12-01T23:00:00Z',
    'last_state_at': '2026-12-01T22:55:00Z',
  };
  return dto.Summary.fromJson(body);
}

Map<String, dynamic> _latestNormal() {
  final payload = ownerLatest();
  final item = (payload['items'] as List).first as Map<String, dynamic>;
  const sampled = '2026-12-01T23:00:00Z';
  item['sampled_at'] = sampled;
  final metrics = item['metrics'] as Map<String, dynamic>;
  final values = <String, num>{
    'inside_temp_c': 21.5,
    'outside_temp_c': -3,
    'driver_temp_setting_c': 21,
    'tpms_fl_bar': 2.6,
    'tpms_fr_bar': 2.5,
    'tpms_rl_bar': 2.5,
    'tpms_rr_bar': 2.4,
  };
  for (final entry in values.entries) {
    final metric = metrics[entry.key] as Map<String, dynamic>;
    metric['value'] = entry.value;
    metric['status'] = 'available';
    metric['sampled_at'] = sampled;
    metric['coverage'] = {'candidate': 1, 'valid': 1};
  }
  return payload;
}

List<Map<String, dynamic>> _environmentItems() {
  const inside = <num?>[18, 19, 21, 22, 21, 20, 18, null, 19, 20, 19, 18];
  const outside = <num?>[-4, -5, -3, -1, 2, 4, 5, 3, 1, 0, -2, -3];
  return [
    for (var i = 0; i < inside.length; i++)
      {
        'at': DateTime.utc(2026, 12, 1, 1 + i * 2).toIso8601String(),
        'inside_temp_c': inside[i],
        'outside_temp_c': outside[i],
        'source': 'position',
        'source_id': 100 + i,
      },
  ];
}

Map<String, dynamic> _environmentGaps() => {
  'truncated': false,
  'items': [
    {'started_at': '2026-12-01T07:30:00Z', 'ended_at': '2026-12-01T09:00:00Z'},
  ],
};

Map<String, dynamic> _firmwareRecord({
  required int id,
  required String? version,
  required String startedAt,
  required String? endedAt,
  required String status,
  required String? previousCompletedAt,
  required num? intervalSeconds,
}) => {
  'id': id,
  'version': version,
  'started_at': startedAt,
  'ended_at': endedAt,
  'status': status,
  'previous_completed_at': previousCompletedAt,
  'interval_seconds': intervalSeconds,
  'coverage': {
    'predecessor_available':
        previousCompletedAt != null && intervalSeconds != null,
  },
};

Map<String, dynamic> _softwareFirst() {
  final payload = ownerFirmware();
  payload['next_cursor'] = null;
  payload['items'] = [
    _firmwareRecord(
      id: 5,
      version: '2026.44.1',
      startedAt: '2026-12-01T16:00:00Z',
      endedAt: null,
      status: 'ongoing',
      previousCompletedAt: '2026-11-20T04:00:00Z',
      intervalSeconds: 1036800,
    ),
    _firmwareRecord(
      id: 4,
      version: '2026.44.1',
      startedAt: '2026-11-20T03:00:00Z',
      endedAt: '2026-11-20T04:00:00Z',
      status: 'completed',
      previousCompletedAt: '2026-10-30T04:00:00Z',
      intervalSeconds: 1814400,
    ),
    _firmwareRecord(
      id: 3,
      version: '2026.40.2',
      startedAt: '2026-10-30T03:00:00Z',
      endedAt: '2026-10-30T04:00:00Z',
      status: 'completed',
      previousCompletedAt: null,
      intervalSeconds: null,
    ),
  ];
  return payload;
}

S08Server _normalServer() => S08Server(moment)
  ..latestPayload = _latestNormal()
  ..environmentItems = _environmentItems()
  ..environmentGaps = _environmentGaps()
  ..softwareFirst = _softwareFirst();

Future<void> _fitWholePage(WidgetTester tester, GlobalKey boundary) async {
  final scrollFinder = find.byType(SingleChildScrollView);
  final column = find
      .descendant(of: scrollFinder, matching: find.byType(Column))
      .first;
  final scrollView = tester.widget<SingleChildScrollView>(scrollFinder);
  final padding =
      scrollView.padding?.resolve(Directionality.of(tester.element(column))) ??
      EdgeInsets.zero;
  final appBar = tester.getSize(find.byType(AppBar));
  final columnHeight = tester.getSize(column).height;
  final height = (appBar.height + padding.vertical + columnHeight)
      .ceilToDouble();
  final width = tester.view.physicalSize.width;
  tester.view.physicalSize = Size(width, height);
  await tester.pumpAndSettle();
  final state = tester.state<ScrollableState>(find.byType(Scrollable).first);
  state.position.jumpTo(0);
  await tester.pumpAndSettle();
  expect(find.byKey(boundary), findsOneWidget);
}

void main() {
  setUpAll(() async {
    if (fontPath.isNotEmpty) await loadRenderFonts(cjkFontPath: fontPath);
  });

  final detailScenes =
      <
        String,
        ({
          Brightness brightness,
          double width,
          double height,
          double textScale,
          bool edge,
        })
      >{
        'vehicle-detail-light-390': (
          brightness: Brightness.light,
          width: 390,
          height: 844,
          textScale: 1,
          edge: false,
        ),
        'vehicle-detail-dark-390': (
          brightness: Brightness.dark,
          width: 390,
          height: 844,
          textScale: 1,
          edge: false,
        ),
        'vehicle-detail-light-360': (
          brightness: Brightness.light,
          width: 360,
          height: 800,
          textScale: 1,
          edge: false,
        ),
        'vehicle-detail-dark-360': (
          brightness: Brightness.dark,
          width: 360,
          height: 800,
          textScale: 1,
          edge: false,
        ),
        'vehicle-detail-large-light-360': (
          brightness: Brightness.light,
          width: 360,
          height: 800,
          textScale: 2,
          edge: false,
        ),
        'vehicle-detail-large-dark-390': (
          brightness: Brightness.dark,
          width: 390,
          height: 844,
          textScale: 2,
          edge: false,
        ),
        'vehicle-detail-edge-light-390': (
          brightness: Brightness.light,
          width: 390,
          height: 844,
          textScale: 1,
          edge: true,
        ),
      };
  for (final entry in detailScenes.entries) {
    testWidgets('车况详情样张 ${entry.key}', (tester) async {
      final boundary = GlobalKey();
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
      tester.view.padding = tester.view.viewPadding;
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.view.resetPadding);
      final server = entry.value.edge ? S08Server(moment) : _normalServer();
      await pumpVehicleDetail(
        tester,
        server,
        summary: _summary(),
        boundary: boundary,
        size: Size(entry.value.width, entry.value.height),
        textScale: entry.value.textScale,
        brightness: entry.value.brightness,
        zone: 'Asia/Shanghai',
      );
      expect(find.byType(VehicleDetailPage), findsOneWidget);
      await _fitWholePage(tester, boundary);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/${entry.key}.png',
      );
    }, skip: output.isEmpty);
  }

  final firmwareScenes =
      <
        String,
        ({Brightness brightness, double width, double height, double textScale})
      >{
        'firmware-history-light-390': (
          brightness: Brightness.light,
          width: 390,
          height: 844,
          textScale: 1,
        ),
        'firmware-history-dark-390': (
          brightness: Brightness.dark,
          width: 390,
          height: 844,
          textScale: 1,
        ),
        'firmware-history-light-360': (
          brightness: Brightness.light,
          width: 360,
          height: 800,
          textScale: 1,
        ),
        'firmware-history-dark-360': (
          brightness: Brightness.dark,
          width: 360,
          height: 800,
          textScale: 1,
        ),
        'firmware-history-large-light-360': (
          brightness: Brightness.light,
          width: 360,
          height: 800,
          textScale: 2,
        ),
        'firmware-history-large-dark-390': (
          brightness: Brightness.dark,
          width: 390,
          height: 844,
          textScale: 2,
        ),
      };
  for (final entry in firmwareScenes.entries) {
    testWidgets('固件履历样张 ${entry.key}', (tester) async {
      final boundary = GlobalKey();
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
      tester.view.padding = tester.view.viewPadding;
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.view.resetPadding);
      await pumpFirmwareHistory(
        tester,
        _normalServer(),
        boundary: boundary,
        size: Size(entry.value.width, entry.value.height),
        textScale: entry.value.textScale,
        brightness: entry.value.brightness,
        zone: 'Asia/Shanghai',
      );
      expect(find.byType(FirmwareHistoryPage), findsOneWidget);
      await _fitWholePage(tester, boundary);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/${entry.key}.png',
      );
    }, skip: output.isEmpty);
  }
}
