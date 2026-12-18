import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/main.dart';
import 'package:mileaf/src/appearance.dart';
import 'package:mileaf/src/workspace.dart';

import 'charging_missing_cost_test.dart' show MissingLedger, openMissingCosts;
import 'prism_render_test.dart' show prismClient;
import 'support/render_fonts.dart';
import 'support/render_png.dart';
import 'support/session_store.dart';
import 'support/test_trust_store.dart';
import 'support/vehicle_preferences.dart';

const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
const fontPath = String.fromEnvironment('MILEAF_RENDER_FONT');

class _Appearance implements AppearancePreferenceStore {
  _Appearance(String initial) : value = initial;
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? next) async => value = next;
}

/// 概览与统计的数据端点直接 500：用于复核错误与重试态。
http.Client brokenDataClient() {
  final inner = prismClient(<Uri>[]);
  return MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/summary') || path.endsWith('/stats')) {
      return http.Response('', 500);
    }
    return inner.get(request.url);
  });
}

/// 行程列表为空：用于复核空态。
http.Client emptyDrivesClient() {
  final inner = prismClient(<Uri>[]);
  return MockClient((request) async {
    if (request.url.path.endsWith('/drives')) {
      return http.Response(jsonEncode({'items': [], 'next_cursor': null}), 200);
    }
    return inner.get(request.url);
  });
}

void main() {
  setUpAll(() async {
    if (output.isEmpty) return;
    await loadRenderFonts(cjkFontPath: fontPath);
  });

  Future<void> render(
    WidgetTester tester,
    String folder,
    String name,
    Brightness brightness, {
    required http.Client client,
    bool siteOnly = false,
    Size size = const Size(390, 844),
    Future<void> Function(WidgetTester)? open,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final store = MemorySessionStore()
      ..value = jsonEncode({
        'site': 'https://example.com/prefix',
        if (!siteOnly) 'token': 'test',
        if (!siteOnly) 'expires_at': '2099-01-01T00:00:00Z',
      });
    final appearance = AppearanceController(
      _Appearance(brightness == Brightness.dark ? 'dark' : 'light'),
    );
    await appearance.restore();
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MileafApp(
          key: ValueKey('${brightness.name}-$name'),
          client: client,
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
    if (open != null) await open(tester);
    await tester.pumpAndSettle();
    await saveRenderPng(
      tester,
      find.byKey(boundary),
      '$output/$folder/$name-${brightness.name}.png',
    );
    expect(tester.takeException(), isNull);
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  for (final brightness in Brightness.values) {
    testWidgets('P16 认证：登录 ${brightness.name}', (tester) async {
      await render(
        tester,
        'authentication',
        '登录',
        brightness,
        client: prismClient(<Uri>[]),
        siteOnly: true,
      );
    }, skip: output.isEmpty);

    testWidgets('P16 认证：初始化 ${brightness.name}', (tester) async {
      await render(
        tester,
        'authentication',
        '初始化',
        brightness,
        client: prismClient(<Uri>[]),
        siteOnly: true,
        open: (tester) async {
          await tester.tap(find.text('首次设置站点口令'));
          await tester.pumpAndSettle();
        },
      );
    }, skip: output.isEmpty);

    testWidgets('P16 状态：概览错误与重试 ${brightness.name}', (tester) async {
      await render(
        tester,
        'states',
        '概览-错误',
        brightness,
        client: brokenDataClient(),
      );
    }, skip: output.isEmpty);

    testWidgets('P16 状态：行程空态 ${brightness.name}', (tester) async {
      await render(
        tester,
        'states',
        '行程-空态',
        brightness,
        client: emptyDrivesClient(),
        open: (tester) => tapTab(tester, '行程'),
      );
    }, skip: output.isEmpty);

    testWidgets('P16 弹层：缺失费用补录 ${brightness.name}', (tester) async {
      final site = MissingLedger();
      await render(
        tester,
        'sheets',
        '费用补录',
        brightness,
        client: site.client,
        open: (tester) async {
          await tapTab(tester, '充电');
          await openMissingCosts(tester);
          final button = find.text('补录费用');
          if (button.evaluate().isNotEmpty) {
            await tester.scrollUntilVisible(
              button.first,
              120,
              scrollable: find.byType(Scrollable).last,
            );
            await tester.pumpAndSettle();
            await tester.tap(button.first);
            await tester.pumpAndSettle();
          }
        },
      );
    }, skip: output.isEmpty);
  }
}
