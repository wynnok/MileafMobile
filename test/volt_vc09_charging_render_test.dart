// VC-09 电光瓷充电详情与补录渲染入口。未设置 MILEAF_RENDER_OUTPUT 时跳过。
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/main.dart';
import 'package:mileaf/src/appearance.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/map/map_consent.dart';
import 'package:mileaf/src/map/map_key.dart';
import 'package:mileaf/src/workspace.dart';

import 'charging_cost_test.dart' show CostSite;
import 'charging_detail_test.dart' as detail;
import 'charging_expansion_test.dart' show detailV2, seriesV2;
import 'charging_test.dart' show MemoryCurrency;
import 'support/map_key_fixture.dart';
import 'support/render_fonts.dart';
import 'support/render_png.dart';
import 'support/session_store.dart';
import 'support/test_trust_store.dart' show MemoryTrustStore;
import 'support/vehicle_preferences.dart';

const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
const fontPath = String.fromEnvironment('MILEAF_RENDER_FONT');
const site = 'https://example.com/prefix';

class _FixedAppearance implements AppearancePreferenceStore {
  _FixedAppearance(this.value);
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String? next) async => value = next;
}

/// 已知费用详情：用扩展契约覆盖费用明细与能力位。
http.Client _knownDetailClient(CostSite site) => MockClient((request) async {
  if (request.url.path.endsWith('/charging-sessions/1')) {
    return detail.response(detailV2());
  }
  if (request.url.path.endsWith('/charging-sessions/1/series')) {
    return detail.response(seriesV2());
  }
  return site.handle(request);
});

/// 缺失电量：摘要必须退回中性，费用仍保持费用域。
http.Client _missingEnergyClient(CostSite site) => MockClient((request) async {
  if (request.url.path.endsWith('/charging-sessions/1')) {
    final body = detail.fixture('charging-detail');
    body.addAll({
      'cost': 12,
      'is_dc': null,
      'start_soc': null,
      'end_soc': null,
      'energy_added_kwh': null,
      'energy_used_kwh': null,
    });
    return detail.response(body);
  }
  return site.handle(request);
});

Future<GlobalKey> _pumpApp(
  WidgetTester tester, {
  required http.Client client,
  required Brightness brightness,
  Size size = const Size(390, 844),
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
  tester.view.padding = tester.view.viewPadding;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewPadding();
    tester.view.resetPadding();
    tester.view.resetViewInsets();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });

  final appearance = AppearanceController(
    _FixedAppearance(brightness == Brightness.dark ? 'dark' : 'light'),
  );
  await appearance.restore();
  addTearDown(appearance.dispose);
  final keys = MapKeyController(TestKeyStore());
  await keys.restore();
  addTearDown(keys.dispose);
  final consent = MapConsentController();
  addTearDown(consent.dispose);
  final session = MemorySessionStore()
    ..value = jsonEncode({
      'site': site,
      'token': 'test',
      'expires_at': '2099-01-01T00:00:00Z',
    });
  final currency = MemoryCurrency()..values[site] = 'CNY';
  final boundary = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MileafApp(
        client: client,
        sessionStore: session,
        trustStore: MemoryTrustStore(),
        vehiclePreferences: MemoryVehiclePreferences(),
        currencyPreferences: currency,
        appearance: appearance,
        mapConsent: consent,
        mapKeys: keys,
        now: () => DateTime.utc(2026, 3, 30, 12),
        calendar: () async => CalendarContext('UTC'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return boundary;
}

Future<void> _openDetail(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.text('最近充电').hitTestable(), 300);
  await tester.tap(find.text('最近充电').hitTestable());
  await tester.pumpAndSettle();
}

Future<void> _openSheet(WidgetTester tester) async {
  final fixed = find.text('补录费用').hitTestable();
  expect(fixed, findsOneWidget);
  await tester.tap(fixed);
  await tester.pumpAndSettle();
  expect(find.byType(MileafSheetFrame), findsOneWidget);
}

Finder get _sheetScroll => find
    .byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    )
    .last;

Future<void> _scrollToSheetAction(WidgetTester tester, String label) async {
  for (
    var step = 0;
    step < 50 && find.text(label).hitTestable().evaluate().isEmpty;
    step++
  ) {
    final rect = tester.getRect(_sheetScroll);
    await tester.dragFrom(
      Offset(rect.right - 8, rect.bottom - 12),
      const Offset(0, -120),
    );
    await tester.pumpAndSettle();
  }
  expect(find.text(label).hitTestable(), findsOneWidget);
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    if (output.isNotEmpty) {
      await loadRenderFonts(cjkFontPath: fontPath);
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('VC-09 充电详情与费用明细 ${brightness.name}', (tester) async {
      final cost = CostSite()..cost = 71.28;
      final boundary = await _pumpApp(
        tester,
        client: _knownDetailClient(cost),
        brightness: brightness,
      );
      await _openDetail(tester);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/detail/充电详情-${brightness.name}.png',
      );
      final scroll = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .last;
      var steps = 0;
      while (find.text('费用明细').hitTestable().evaluate().isEmpty &&
          steps++ < 20) {
        await tester.drag(scroll, const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.text('费用明细'));
      await tester.pumpAndSettle();
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/detail/费用明细-${brightness.name}.png',
      );
    }, skip: output.isEmpty);

    testWidgets('VC-09 缺费可写与不可写 ${brightness.name}', (tester) async {
      final writable = CostSite();
      var boundary = await _pumpApp(
        tester,
        client: writable.client,
        brightness: brightness,
      );
      await _openDetail(tester);
      expect(find.text('本次充电未记录费用'), findsOneWidget);
      expect(find.text('补录'), findsOneWidget);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/detail/可写-${brightness.name}.png',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      final readOnly = CostSite()..version = '0.3.0';
      boundary = await _pumpApp(
        tester,
        client: readOnly.client,
        brightness: brightness,
      );
      await _openDetail(tester);
      expect(find.text('补录'), findsNothing);
      expect(find.text('本次充电未记录费用'), findsNothing);
      expect(find.text('补录费用'), findsNothing);
      expect(find.text('未记录'), findsOneWidget);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/detail/不可写-${brightness.name}.png',
      );
    }, skip: output.isEmpty);

    testWidgets('VC-09 缺电量回中性 ${brightness.name}', (tester) async {
      final site = CostSite();
      final boundary = await _pumpApp(
        tester,
        client: _missingEnergyClient(site),
        brightness: brightness,
      );
      await _openDetail(tester);
      expect(find.text('类型未知'), findsOneWidget);
      expect(find.textContaining('—%'), findsNothing);
      expect(find.text('电量未知'), findsOneWidget);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/detail/缺电量-${brightness.name}.png',
      );
    }, skip: output.isEmpty);

    testWidgets('VC-09 窄屏大字详情 ${brightness.name}', (tester) async {
      final site = CostSite()..place = '上海湖畔超级充电站地下停车场新能源专用补能区域';
      final boundary = await _pumpApp(
        tester,
        client: site.client,
        brightness: brightness,
        size: const Size(320, 568),
        scale: 2,
      );
      await _openDetail(tester);
      expect(tester.takeException(), isNull);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/detail/窄屏大字-${brightness.name}.png',
      );
      await tester.scrollUntilVisible(
        find.text('补录').hitTestable(),
        180,
        scrollable: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('补录')),
        alignment: 0.8,
      );
      await tester.pumpAndSettle();
      expect(find.text('补录').hitTestable(), findsOneWidget);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/detail/大字读数-${brightness.name}.png',
      );
    }, skip: output.isEmpty);

    testWidgets('VC-09 可写输入与校验失败 ${brightness.name}', (tester) async {
      final site = CostSite();
      final boundary = await _pumpApp(
        tester,
        client: site.client,
        brightness: brightness,
      );
      await _openDetail(tester);
      await _openSheet(tester);
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), '1.25');
      await tester.pumpAndSettle();
      expect(
        InputDecorator.containerOf(tester.element(find.byType(EditableText)))!
            .size
            .height,
        52,
      );
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/sheet/可写-${brightness.name}.png',
      );
      await tester.enterText(find.byType(TextField), '1,25');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.textContaining('请输入有效单价'), findsOneWidget);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/sheet/校验失败-${brightness.name}.png',
      );
    }, skip: output.isEmpty);

    testWidgets('VC-09 预检失败重试 ${brightness.name}', (tester) async {
      final site = CostSite();
      final boundary = await _pumpApp(
        tester,
        client: site.client,
        brightness: brightness,
      );
      await _openDetail(tester);
      site.failRead = true;
      await _openSheet(tester);
      expect(find.text('暂时无法读取本次充电，请重试'), findsOneWidget);
      expect(find.text('重试读取'), findsOneWidget);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/sheet/重试-${brightness.name}.png',
      );
    }, skip: output.isEmpty);

    testWidgets('VC-09 提交中 ${brightness.name}', (tester) async {
      final pending = Completer<http.Response>();
      final site = CostSite()..patch = (_) => pending.future;
      final boundary = await _pumpApp(
        tester,
        client: site.client,
        brightness: brightness,
      );
      await _openDetail(tester);
      await _openSheet(tester);
      await tester.enterText(find.byType(TextField), '1.25');
      await tester.pumpAndSettle();
      await _scrollToSheetAction(tester, '确认补录');
      await tester.tap(find.text('确认补录'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('正在补录费用…'), findsOneWidget);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/sheet/提交中-${brightness.name}.png',
        settle: false,
      );
      pending.complete(http.Response('', 503));
      await tester.pumpAndSettle();
    }, skip: output.isEmpty);

    testWidgets('VC-09 键盘避让 ${brightness.name}', (tester) async {
      final site = CostSite();
      final boundary = await _pumpApp(
        tester,
        client: site.client,
        brightness: brightness,
        size: const Size(320, 568),
        scale: 2,
      );
      await _openDetail(tester);
      await _openSheet(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), '1.25');
      await tester.pumpAndSettle();
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/sheet/键盘输入-${brightness.name}.png',
      );
      await _scrollToSheetAction(tester, '确认补录');
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/sheet/键盘动作-${brightness.name}.png',
      );
    }, skip: output.isEmpty);

    testWidgets('VC-09 双列、宽屏大字和横屏固定操作 ${brightness.name}', (tester) async {
      for (final (size, scale) in const [
        (Size(360, 800), 1.0),
        (Size(560, 960), 1.5),
        (Size(844, 390), 1.0),
      ]) {
        final boundary = await _pumpApp(
          tester,
          client: CostSite().client,
          brightness: brightness,
          size: size,
          scale: scale,
        );
        await _openDetail(tester);
        expect(find.text('补录费用').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        final width = size.width.toInt();
        await saveRenderPng(
          tester,
          find.byKey(boundary),
          '$output/detail/可写-$width-${brightness.name}.png',
        );
        if (size.width > size.height) {
          await _openSheet(tester);
          await tester.enterText(find.byType(TextField), '1.25');
          await _scrollToSheetAction(tester, '确认补录');
          await saveRenderPng(
            tester,
            find.byKey(boundary),
            '$output/sheet/横屏-${brightness.name}.png',
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }, skip: output.isEmpty);

    testWidgets('VC-09 宽屏 700 ${brightness.name}', (tester) async {
      final site = CostSite()..cost = 12;
      final boundary = await _pumpApp(
        tester,
        client: site.client,
        brightness: brightness,
        size: const Size(700, 900),
      );
      await _openDetail(tester);
      await saveRenderPng(
        tester,
        find.byKey(boundary),
        '$output/detail/宽屏-${brightness.name}.png',
      );
      await tester.pumpWidget(const SizedBox.shrink());
      final sheetSite = CostSite();
      final sheetBoundary = await _pumpApp(
        tester,
        client: sheetSite.client,
        brightness: brightness,
        size: const Size(700, 900),
      );
      await _openDetail(tester);
      await _openSheet(tester);
      await saveRenderPng(
        tester,
        find.byKey(sheetBoundary),
        '$output/sheet/宽屏-${brightness.name}.png',
      );
    }, skip: output.isEmpty);
  }
}
