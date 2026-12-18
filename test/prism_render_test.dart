import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/main.dart';
import 'package:mileaf/src/appearance.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/workspace.dart';

import 'overview_statistics_reading_test.dart' show capableClient, ok;
import 'statistics_conditions_test.dart' show conditionsFixture;
import 'statistics_range_test.dart' show rangeResponse;
import 'support/c_gallery_client.dart';
import 'support/a_gallery_fixture.dart';
import 'support/render_fonts.dart';
import 'support/statistics_insights_fixture.dart';
import 'support/render_png.dart';
import 'support/session_store.dart';
import 'support/test_trust_store.dart';
import 'support/vehicle_preferences.dart';

const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
const fontPath = String.fromEnvironment('MILEAF_RENDER_FONT');

/// 统计根页需要 statistics-insights 的日桶数据；其余端点由 capableClient 兜底。
http.Client prismClient(List<Uri> seen, {int maxAge = 1}) {
  final inner = capableClient(seen, maxAge: maxAge);
  return MockClient((request) async {
    final kind = request.url.queryParameters['kind'];
    // 概览焦点卡右上「车况详情」与底部「电量历史」两条入口由 owner-experience
    // 能力位决定；共享夹具只声明统计能力，这里补出真实站点的扩展声明，
    // 否则样张无法验证原型里最重要的两条下钻入口（不改业务默认）。
    if (request.url.path.endsWith('/meta')) {
      final response = await inner.get(request.url);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      body['owner_experience'] = {
        'contract_version': 'owner-experience-v1',
        'minimum_server_version': '0.2.0',
        'tested_schema_version': 20260808090000,
        'features': {
          'battery_history': true,
          'activity_timeline': true,
          'vehicle_observations': true,
        },
      };
      return ok(body);
    }
    if (request.url.path.endsWith('/stats') && kind != 'charging') {
      return ok(_insightsStats(request.url), maxAge: maxAge);
    }
    return inner.get(request.url);
  });
}

Map<String, dynamic> _insightsStats(Uri url) {
  final body = statisticsInsightsFixture(url);
  final from = DateTime.parse(url.queryParameters['from']!);
  final to = DateTime.parse(url.queryParameters['to']!);
  final days = math.min(30, math.max(1, to.difference(from).inDays));
  final template = Map<String, dynamic>.from(
    (body['buckets'] as List).first as Map,
  );
  body['buckets'] = [
    for (var i = 0; i < days; i++)
      {
        ...template,
        'bucket_start': from.add(Duration(days: i)).toIso8601String(),
        'drives': 1 + i % 3,
        'distance_km': 4.0 + (i * 7) % 23,
      },
  ];
  return body;
}

/// 详情页（行程 / 充电）需要列表行与详情、series 端点：c 图册夹具已覆盖
/// /drives、/drives/17(+series)、/charging-sessions/9(+series)，统计与概览
/// 仍用 [prismClient] 的扩展能力数据。
http.Client prismDetailClient() {
  final inner = prismClient(<Uri>[]);
  final gallery = cGalleryClient();
  return MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/drives/17') ||
        path.endsWith('/drives/17/series') ||
        path.endsWith('/charging-sessions/9') ||
        path.endsWith('/charging-sessions/9/series')) {
      return gallery.get(request.url);
    }
    if (path.endsWith('/drives')) return gallery.get(request.url);
    if (path.contains('/charging-sessions')) return gallery.get(request.url);
    return inner.get(request.url);
  });
}

/// 能耗专题要 `driving-analysis?view=conditions`：capableClient 只覆盖首版
/// 统计端点，这里补上条件分组的固定样例，其余回落到 [prismClient]。
http.Client prismConditionsClient() {
  final inner = prismClient(<Uri>[]);
  return MockClient((request) async {
    if (request.url.path.endsWith('/driving-analysis') &&
        request.url.queryParameters['view'] == 'conditions') {
      return ok(conditionsFixture());
    }
    return inner.get(request.url);
  });
}

/// 长期续航专题要 `range_observations` 能力与 `/range-observations`：
/// capableClient 的 meta 只声明首版统计能力，这里补声明与月度观测。
http.Client prismRangeClient() {
  final inner = prismClient(<Uri>[]);
  return MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/meta')) {
      final body = statisticsInsightsMeta(
        features: {
          'driving_coverage': true,
          'driving_analysis': true,
          'range_observations': true,
        },
      );
      body['version'] = '0.4.0';
      body['charging_experience'] = {
        'contract_version': 'charging-experience-v1',
        'minimum_server_version': '0.2.0',
        'tested_schema_version': 20260808090000,
        'fields': <String, bool>{},
      };
      return ok(body);
    }
    if (path.endsWith('/range-observations')) {
      final months = int.parse(request.url.queryParameters['months']!);
      return ok(rangeResponse(months: months));
    }
    return inner.get(request.url);
  });
}

/// 专题渲染各有额外能力：能耗要条件分组，长期续航要月度观测。
http.Client? topicClient(String topic) => switch (topic) {
  '能耗' => prismConditionsClient(),
  '长期' => prismRangeClient(),
  _ => null,
};

/// 充电详情要 /charging-sessions/9(+series) 与 /charging-locations：c 图册
/// 未提供地点目录，a 图册夹具覆盖这两个端点，其余回落到 [prismClient]。
http.Client prismChargingDetailClient() {
  final inner = prismClient(<Uri>[]);
  final gallery = aGalleryClient();
  return MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/charging-sessions/9') ||
        path.endsWith('/charging-sessions/9/series') ||
        path.contains('/charging-locations')) {
      return gallery.get(request.url);
    }
    return inner.get(request.url);
  });
}

class _Appearance implements AppearancePreferenceStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? next) async => value = next;
}

/// P16：Prism 全量渲染。每页浅深两色，输出到 build/prism-implementation-renders/。
void main() {
  setUpAll(() async {
    if (output.isEmpty) return;
    await loadRenderFonts(cjkFontPath: fontPath);
  });

  Future<void> render(
    WidgetTester tester,
    String folder,
    String name,
    Brightness brightness,
    Future<void> Function(WidgetTester) open, {
    http.Client? client,
    bool session = true,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final store = MemorySessionStore();
    if (session) {
      store.value = jsonEncode({
        'site': 'https://example.com/prefix',
        'token': 'test',
        'expires_at': '2099-01-01T00:00:00Z',
      });
    }
    final appearance = AppearanceController(
      _Appearance()..value = brightness == Brightness.dark ? 'dark' : 'light',
    );
    await appearance.restore();
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MileafApp(
          key: ValueKey('${brightness.name}-$name'),
          client: client ?? prismClient(<Uri>[]),
          sessionStore: store,
          trustStore: MemoryTrustStore(),
          vehiclePreferences: MemoryVehiclePreferences(),
          appearance: appearance,
          now: () => DateTime.utc(2026, 3, 30, 12),
          calendar: () async => CalendarContext('UTC'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await open(tester);
    await tester.pumpAndSettle();
    await saveRenderPng(
      tester,
      find.byKey(boundary),
      '$output/$folder/$name-${brightness.name}.png',
    );
    expect(tester.takeException(), isNull);
  }

  Future<void> nav(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(MileafNavBar),
        matching: find.text(label),
      ),
    );
  }

  Future<void> openSetting(WidgetTester tester, String title) async {
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    final row = find.text(title);
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  /// 统计根页 → 专题入口（Prism 把 2×2 专题网格排在焦点卡下方，懒加载
  /// 列表需要先滚到入口再点）。
  Future<void> openTopic(WidgetTester tester, String title) async {
    await nav(tester, '统计');
    await tester.pumpAndSettle();
    final card = find.text(title);
    await tester.scrollUntilVisible(
      card,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(card.first);
    await tester.pumpAndSettle();
  }

  Future<void> openRow(WidgetTester tester, String tab, String key) async {
    await nav(tester, tab);
    await tester.pumpAndSettle();
    final row = find.byKey(ValueKey(key));
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(tester.element(row), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      '充电页（扩展能力）${brightness.name}',
      (tester) => render(
        tester,
        'roots',
        '充电-扩展',
        brightness,
        (tester) async => nav(tester, '充电'),
      ),
      skip: output.isEmpty,
    );
    testWidgets(
      '统计页（扩展能力）${brightness.name}',
      (tester) => render(
        tester,
        'roots',
        '统计-扩展',
        brightness,
        (tester) async => nav(tester, '统计'),
      ),
      skip: output.isEmpty,
    );
    testWidgets(
      '行程详情${brightness.name}',
      (tester) => render(
        tester,
        'details',
        '行程详情',
        brightness,
        (tester) async => openRow(tester, '行程', 'drive-17'),
        client: prismDetailClient(),
      ),
      skip: output.isEmpty,
    );
    testWidgets(
      '充电详情${brightness.name}',
      (tester) => render(
        tester,
        'details',
        '充电详情',
        brightness,
        (tester) async => openRow(tester, '充电', 'charge-9'),
        client: prismChargingDetailClient(),
      ),
      skip: output.isEmpty,
    );
    testWidgets(
      '设置首页${brightness.name}',
      (tester) => render(
        tester,
        'settings',
        '设置首页',
        brightness,
        (tester) async => tester.tap(find.byTooltip('设置')),
      ),
      skip: output.isEmpty,
    );
    testWidgets(
      '连接页${brightness.name}',
      (tester) => render(
        tester,
        'authentication',
        '连接页',
        brightness,
        (tester) async {},
        client: MockClient((request) async => http.Response('{}', 404)),
        session: false,
      ),
      skip: output.isEmpty,
    );
    // P11 设置子页：每组一行，浅深各一张。
    for (final page in ['外观', '币种', '服务信息', '站点连接']) {
      testWidgets(
        '设置-$page-${brightness.name}',
        (tester) => render(
          tester,
          'settings',
          '设置-$page',
          brightness,
          (tester) async => openSetting(tester, page),
        ),
        skip: output.isEmpty,
      );
    }
    // P10 统计专题：节奏（紫）/ 能耗（青）/ 补能（薄荷）/ 长期（中性）。
    for (final topic in ['节奏', '能耗', '补能', '长期']) {
      testWidgets(
        '专题-$topic-${brightness.name}',
        (tester) => render(tester, 'statistics', '专题-$topic', brightness, (
          tester,
        ) async {
          await openTopic(tester, topic);
          if (topic == '长期') expect(find.byTooltip('刷新续航观察'), findsOneWidget);
        }, client: topicClient(topic)),
        skip: output.isEmpty,
      );
    }
    // P16 广屏：560 上限的内容列在更宽视口里居中，两侧留画布。
    testWidgets(
      '广屏-${brightness.name}',
      (tester) => render(
        tester,
        'comparison',
        '700-概览',
        brightness,
        (tester) async {},
        size: const Size(700, 900),
      ),
      skip: output.isEmpty,
    );
    // P14 浮层：日期选择、车辆切换、外观弹层。
    testWidgets(
      '日期选择${brightness.name}',
      (tester) => render(tester, 'sheets', '日期选择', brightness, (tester) async {
        await tester.tap(find.widgetWithText(StatusChip, '自定义'));
        await tester.pumpAndSettle();
      }),
      skip: output.isEmpty,
    );
    testWidgets(
      '车辆弹层${brightness.name}',
      (tester) => render(tester, 'sheets', '车辆弹层', brightness, (tester) async {
        await tester.tap(find.bySemanticsLabel(RegExp('选择车辆')));
        await tester.pumpAndSettle();
      }),
      skip: output.isEmpty,
    );
    testWidgets(
      '外观弹层${brightness.name}',
      (tester) => render(
        tester,
        'sheets',
        '外观弹层',
        brightness,
        (tester) async => openSetting(tester, '外观'),
      ),
      skip: output.isEmpty,
    );
  }
}
