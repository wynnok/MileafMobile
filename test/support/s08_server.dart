import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/src/api.dart';
import 'package:mileaf/src/auth_contract.g.dart' show Freshness;
import 'package:mileaf/src/design/theme.dart';
import 'package:mileaf/src/firmware_history_page.dart';
import 'package:mileaf/src/overview_contract.g.dart' as dto;
import 'package:mileaf/src/session.dart';
import 'package:mileaf/src/vehicle_detail_page.dart';
import 'package:mileaf/src/workspace.dart';

import 'owner_fixtures.dart';
import 'session_store.dart';
import 'test_trust_store.dart' show MemoryTrustStore;
import 'vehicle_preferences.dart';

http.Response s08OkJson(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {
    'cache-control': 'max-age=30',
    'content-type': 'application/json; charset=utf-8',
    'etag': '"s08"',
  },
);

SiteSession s08SiteSession() => SiteSession(
  SiteAddress.parse('https://mileaf.example'),
  'fixture',
  DateTime.utc(2026, 12, 3),
  0,
);

List<Map<String, dynamic>> defaultEnvironmentItems() => [
  {
    'at': '2026-12-01T01:00:00Z',
    'inside_temp_c': 0,
    'outside_temp_c': -4.5,
    'source': 'position',
    'source_id': 1,
  },
  {
    'at': '2026-12-01T02:00:00Z',
    'inside_temp_c': 20,
    'outside_temp_c': null,
    'source': 'position',
    'source_id': 2,
  },
  {
    'at': '2026-12-01T03:00:00Z',
    'inside_temp_c': null,
    'outside_temp_c': -2,
    'source': 'position',
    'source_id': 3,
  },
  {
    'at': '2026-12-01T04:00:00Z',
    'inside_temp_c': 18,
    'outside_temp_c': 3,
    'source': 'position',
    'source_id': 4,
  },
];

Map<String, dynamic> defaultEnvironmentGaps() => {
  'truncated': false,
  'items': [
    {'started_at': '2026-12-01T02:30:00Z', 'ended_at': '2026-12-01T03:10:00Z'},
  ],
};

/// S08 定向测试用的只读站点：各能力端点可独立成功、降级或失败。
class S08Server {
  S08Server(this.now);

  final DateTime now;
  Map<String, dynamic> meta = ownerMeta();
  Map<String, dynamic> latestPayload = ownerLatest();
  List<Map<String, dynamic>> environmentItems = defaultEnvironmentItems();
  Map<String, dynamic>? environmentGaps = defaultEnvironmentGaps();
  String? environmentStatus;
  Map<String, dynamic>? environmentCoverage;
  Map<String, dynamic> softwareFirst = ownerFirmware();
  Map<String, dynamic> softwareSecond = ownerFirmware(second: true);
  String? softwareStatus;
  bool softwareEmpty = false;

  bool failLatest = false;
  bool failEnvironment = false;
  bool failSoftware = false;
  bool failSoftwareMore = false;
  bool failMeta = false;

  int metaCalls = 0;
  int latestCalls = 0;
  int environmentCalls = 0;
  int softwareCalls = 0;
  final List<Map<String, String>> environmentQueries = [];
  final List<Map<String, String>> softwareQueries = [];
  final List<String> paths = [];

  Map<String, dynamic> _environmentBody(Map<String, String> query) {
    final base = ownerHistory(environment: true);
    final status =
        environmentStatus ??
        (environmentItems.isEmpty ? 'no_records' : 'available');
    final items = status == 'available'
        ? environmentItems
        : <Map<String, dynamic>>[];
    return {
      ...base,
      'as_of': query['to'],
      'query': {
        'from': query['from'],
        'to': query['to'],
        'tz': query['tz'],
        'max_points': int.parse(query['max_points']!),
      },
      'status': status,
      'items': items,
      'gaps': environmentGaps,
      if (environmentCoverage != null) 'coverage': environmentCoverage,
      'raw_points': items.length,
      'deduplicated_points': items.length,
      'output_points': items.length,
    };
  }

  Map<String, dynamic> _softwareBody(Map<String, String> query, int vehicle) {
    final cursor = query['cursor'];
    final base = cursor == null ? softwareFirst : softwareSecond;
    final body = Map<String, dynamic>.from(base);
    if (softwareEmpty) {
      body['status'] = 'no_records';
      body['items'] = <Map<String, dynamic>>[];
      body['next_cursor'] = null;
    }
    if (softwareStatus != null) {
      body['status'] = softwareStatus;
      if (softwareStatus != 'available') {
        body['items'] = <Map<String, dynamic>>[];
        body['next_cursor'] = null;
      }
    }
    body['query'] = {
      ...(body['query'] as Map? ?? const {}),
      'vehicle_id': vehicle,
    };
    return body;
  }

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    final query = request.url.queryParameters;
    paths.add(path);
    if (path == '/v1/meta') {
      metaCalls++;
      if (failMeta) return http.Response('{}', 503);
      return s08OkJson(meta);
    }
    if (path == '/v1/vehicles/2/summary') {
      final body = s08SummaryBody();
      (body['vehicle'] as Map)
        ..['id'] = 2
        ..['name'] = '第二辆车'
        ..['vin_suffix'] = '0002';
      body['firmware'] = null;
      return s08OkJson(body);
    }
    final latestMatch = RegExp(
      r'^/v1/vehicles/(\d+)/vehicle-observations/latest$',
    ).firstMatch(path);
    if (latestMatch != null) {
      latestCalls++;
      if (failLatest) return http.Response('{}', 503);
      final payload = Map<String, dynamic>.from(latestPayload);
      payload['query'] = {
        ...(payload['query'] as Map? ?? const {}),
        'vehicle_id': int.parse(latestMatch.group(1)!),
      };
      return s08OkJson(payload);
    }
    if (RegExp(r'^/v1/vehicles/\d+/environment-history$').hasMatch(path)) {
      environmentCalls++;
      environmentQueries.add(query);
      if (failEnvironment) return http.Response('{}', 503);
      return s08OkJson(_environmentBody(query));
    }
    final softwareMatch = RegExp(r'^/v1/vehicles/(\d+)/software-updates$')
        .firstMatch(path);
    if (softwareMatch != null) {
      softwareCalls++;
      softwareQueries.add(query);
      if (failSoftware || (failSoftwareMore && query.containsKey('cursor'))) {
        return http.Response('{}', 503);
      }
      return s08OkJson(
        _softwareBody(query, int.parse(softwareMatch.group(1)!)),
      );
    }
    return http.Response('{}', 404);
  }

  MockClient get client => MockClient(handle);
}

Map<String, dynamic> s08SummaryBody() =>
    jsonDecode(File('test/fixtures/summary.json').readAsStringSync())
        as Map<String, dynamic>;

dto.Summary s08Summary({bool withoutFirmwareVersion = false}) {
  final body = s08SummaryBody();
  if (withoutFirmwareVersion) {
    (body['firmware'] as Map<String, dynamic>)['version'] = null;
  }
  return dto.Summary.fromJson(body);
}

Future<VehicleWorkspace> _pumpS08(
  WidgetTester tester,
  S08Server server, {
  required Widget Function(VehicleWorkspace workspace) home,
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  String zone = 'UTC',
  bool zoneFallback = false,
  GlobalKey? boundary,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final session =
      SessionController(
          MileafApi(server.client, trustStore: MemoryTrustStore()),
          MemorySessionStore(),
          now: () => server.now,
        )
        ..current = s08SiteSession()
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
  workspace.calendar = CalendarContext(zone, fallback: zoneFallback);
  addTearDown(session.dispose);
  addTearDown(workspace.dispose);
  final app = MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: mileafTheme(brightness),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: home(workspace),
  );
  await tester.pumpWidget(
    boundary == null ? app : RepaintBoundary(key: boundary, child: app),
  );
  await tester.pumpAndSettle();
  return workspace;
}

Future<VehicleWorkspace> pumpVehicleDetail(
  WidgetTester tester,
  S08Server server, {
  dto.Summary? summary,
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  String zone = 'UTC',
  bool zoneFallback = false,
  GlobalKey? boundary,
}) async {
  final ws = await _pumpS08(
    tester,
    server,
    size: size,
    textScale: textScale,
    brightness: brightness,
    zone: zone,
    zoneFallback: zoneFallback,
    boundary: boundary,
    home: (workspace) => VehicleDetailPage(
      workspace: workspace,
      summary: summary ?? s08Summary(),
    ),
  );
  return ws;
}

Future<VehicleWorkspace> pumpFirmwareHistory(
  WidgetTester tester,
  S08Server server, {
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  String zone = 'UTC',
  bool zoneFallback = false,
  GlobalKey? boundary,
}) => _pumpS08(
  tester,
  server,
  size: size,
  textScale: textScale,
  brightness: brightness,
  zone: zone,
  zoneFallback: zoneFallback,
  boundary: boundary,
  home: (workspace) => FirmwareHistoryPage(workspace: workspace),
);
