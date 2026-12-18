import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/main.dart';
import 'package:mileaf/src/appearance.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/design/icons.dart';
import 'package:mileaf/src/design/layout.dart';
import 'package:mileaf/src/design/semantic.dart';
import 'package:mileaf/src/design/theme.dart';
import 'package:mileaf/src/design/tokens.dart';
import 'package:mileaf/src/workspace.dart';

import 'support/color_math.dart';
import 'support/session_store.dart';
import 'support/shell_harness.dart' show MemoryAppearanceStore, pumpShell;
import 'support/test_trust_store.dart' show MemoryTrustStore;
import 'support/vehicle_preferences.dart';

class _PendingAppearanceStore implements AppearancePreferenceStore {
  final pending = Completer<void>();
  int writes = 0;
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String? next) {
    writes++;
    return pending.future;
  }
}

MemorySessionStore _savedSession() => MemorySessionStore()
  ..value = jsonEncode({
    'site': 'https://example.com/prefix',
    'token': 'synthetic-token',
    'expires_at': '2099-01-01T00:00:00Z',
  });

void main() {
  testWidgets('S15 设置图标按外观和站点语义，表单实框至少52', (tester) async {
    await pumpShell(tester);
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    final badges = tester.widgetList<MileafIconBadge>(
      find.byType(MileafIconBadge),
    );
    expect(badges.map((badge) => badge.icon), [
      MileafIconName.mapPin,
      MileafIconName.moon,
      MileafIconName.mapPin,
      MileafIconName.wallet,
      MileafIconName.info,
    ]);
    await tester.tap(find.text('站点连接'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('更换连接'));
    await tester.pumpAndSettle();
    for (final element in find.byType(EditableText).evaluate()) {
      expect(
        InputDecorator.containerOf(element)!.size.height,
        greaterThanOrEqualTo(52),
      );
      expect((element.widget as EditableText).style.fontSize, 16);
    }
  });
  testWidgets('S16 大字长重试动作独占一行', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: mileafTheme(Brightness.light),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SizedBox(
              width: 240,
              child: InlineBanner(
                message: '安装包绑定信息读取失败',
                actionLabel: '重试读取绑定信息',
                onAction: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getTopLeft(find.byType(TextButton)).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text('安装包绑定信息读取失败')).dy),
    );
  });
  for (final brightness in Brightness.values) {
    for (final tone in [BannerTone.warning, BannerTone.error]) {
      testWidgets('V04 ${brightness.name} ${tone.name} 状态条正文与图标分级清晰', (
        tester,
      ) async {
        final colors = brightness == Brightness.dark
            ? const MileafColors.dark()
            : const MileafColors.light();
        const message = '状态提示正文';
        await tester.pumpWidget(
          MaterialApp(
            theme: mileafTheme(brightness),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(MileafSpace.s16),
                child: InlineBanner(message: message, tone: tone),
              ),
            ),
          ),
        );
        await tester.pump();
        final banner = find.byType(InlineBanner);
        final surface = tester.widget<Container>(
          find.descendant(
            of: banner,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container &&
                  widget.decoration is BoxDecoration &&
                  (widget.decoration! as BoxDecoration).borderRadius ==
                      BorderRadius.circular(16),
            ),
          ),
        );
        final background = (surface.decoration! as BoxDecoration).color!;
        final icon = tester.widget<MileafIcon>(
          find.descendant(of: banner, matching: find.byType(MileafIcon)),
        );
        final text = tester.widget<Text>(find.text(message));
        final expectedIcon = tone.statusTone.resolveColor(colors);
        expect(
          background.toARGB32(),
          compositeOver(expectedIcon, .10, colors.surface).toARGB32(),
        );
        expect(icon.color, expectedIcon);
        expect(text.style?.color, colors.text);
        expect(
          contrastRatio(text.style!.color!, background),
          greaterThanOrEqualTo(4.5),
        );
        expect(contrastRatio(icon.color!, background), greaterThanOrEqualTo(3));
      });
    }
  }

  testWidgets('加载态有可见文字且减动效下无转动指示器', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: mileafTheme(Brightness.light),
        home: const Scaffold(
          body: StateView(kind: StateViewKind.loading, title: '正在读取站点车辆'),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('正在读取站点车辆'), findsOneWidget);
    expect(find.byType(SkeletonBlock), findsNWidgets(3));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('离线状态条保留离线图标与说明文字', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: mileafTheme(Brightness.light),
        home: Scaffold(
          body: InlineBanner(
            message: '网络不可用，显示的是缓存数据',
            tone: BannerTone.warning,
            icon: MileafIconName.offline,
            statusLine: '数据截至 10:02',
            actionLabel: '重试',
            onAction: () {},
          ),
        ),
      ),
    );
    final icon = tester.widget<MileafIcon>(find.byType(MileafIcon));
    expect(icon.name, MileafIconName.offline);
    expect(find.text('网络不可用，显示的是缓存数据'), findsOneWidget);
    expect(find.text('数据截至 10:02'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('状态条在减少动效下直接到终态', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: mileafTheme(Brightness.light),
        home: const Scaffold(
          body: InlineBanner(message: '状态提示正文', tone: BannerTone.warning),
        ),
      ),
    );
    await tester.pump();
    expect(
      tester
          .widget<AnimatedSize>(
            find.descendant(
              of: find.byType(InlineBanner),
              matching: find.byType(AnimatedSize),
            ),
          )
          .duration,
      Duration.zero,
    );
    expect(
      tester
          .widget<AnimatedOpacity>(
            find.descendant(
              of: find.byType(InlineBanner),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .duration,
      Duration.zero,
    );
  });

  testWidgets('会话恢复读取车辆时显示加载文字，空结果回到空态', (tester) async {
    final pending = Completer<http.Response>();
    await tester.pumpWidget(
      MileafApp(
        client: MockClient((request) {
          if (request.url.path.endsWith('/vehicles')) return pending.future;
          return Future.value(http.Response('[]', 200));
        }),
        sessionStore: _savedSession(),
        trustStore: MemoryTrustStore(),
        vehiclePreferences: MemoryVehiclePreferences(),
        calendar: () async => CalendarContext('UTC'),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('正在读取站点车辆'), findsOneWidget);
    expect(find.byType(SkeletonBlock), findsWidgets);
    pending.complete(http.Response('[]', 200));
    await tester.pumpAndSettle();
    expect(find.textContaining('此站点暂无车辆'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('外观保存失败显示状态条、保留弹层并可重试', (tester) async {
    final store = MemoryAppearanceStore()..failWrites = true;
    final controller = AppearanceController(store);
    await controller.restore();
    await pumpShell(tester, appearance: controller);
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('外观'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    expect(find.byType(MileafSheetFrame), findsOneWidget);
    expect(find.byType(InlineBanner), findsOneWidget);
    expect(find.text('外观偏好保存失败，请重试'), findsOneWidget);
    expect(controller.mode, MileafAppearance.system);
    store.failWrites = false;
    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    expect(find.byType(MileafSheetFrame), findsNothing);
    expect(controller.mode, MileafAppearance.light);
    expect(store.value, 'light');
  });

  testWidgets('外观保存中禁用重复选择并显示静态进度', (tester) async {
    final store = _PendingAppearanceStore();
    final controller = AppearanceController(store);
    await controller.restore();
    await pumpShell(tester, appearance: controller);
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('外观'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('深色'));
    await tester.pump();
    expect(store.writes, 1);
    expect(find.byType(MileafProgressLine), findsOneWidget);
    final list = tester.widget<MileafSelectionList<MileafAppearance>>(
      find.byType(MileafSelectionList<MileafAppearance>),
    );
    expect(list.options.every((option) => !option.enabled), isTrue);
    await tester.tap(find.text('浅色'), warnIfMissed: false);
    await tester.pump();
    expect(store.writes, 1);
    store.pending.complete();
    await tester.pumpAndSettle();
    expect(find.byType(MileafSheetFrame), findsNothing);
  });

  testWidgets('站点连接编辑在320宽200%字号与键盘下保留说明和主操作', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });
    await pumpShell(tester, textScale: 2);
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('站点连接'), 160);
    await tester.pumpAndSettle();
    await tester.tap(find.text('站点连接'));
    await tester.pumpAndSettle();
    expect(find.text('连接另一个 Mileaf 站点'), findsOneWidget);
    expect(find.text('使用站点口令更新本机访问'), findsOneWidget);
    await tester.ensureVisible(find.text('更换连接'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('更换连接'));
    await tester.pumpAndSettle();
    final password = find.widgetWithText(TextFormField, '站点访问口令');
    final editable = tester.widget<EditableText>(
      find.descendant(of: password, matching: find.byType(EditableText)),
    );
    expect(editable.obscureText, isTrue);
    expect(editable.autocorrect, isFalse);
    expect(editable.enableSuggestions, isFalse);
    final address = find.widgetWithText(TextFormField, '服务根地址');
    await tester.enterText(address, 'HTTP://private.example:8080/prefix');
    await tester.pump();
    expect(find.text('此确切站点使用可信私网或 VPN；HTTP 会明文传输凭据'), findsOneWidget);
    await tester.enterText(
      address,
      'https://mileaf.example.com:8443/teslamate/family/proxy-prefix',
    );
    await tester.enterText(password, 'synthetic-password');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('验证并替换连接'));
    await tester.pumpAndSettle();
    expect(find.text('验证并替换连接').hitTestable(), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('验证并替换连接')).dy,
      lessThanOrEqualTo(268),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('连接检查在减动效下使用静态进度，不保留转圈', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final pending = Completer<http.Response>();
    await tester.pumpWidget(
      MileafApp(
        client: MockClient((request) {
          if (request.url.path.endsWith('/health')) return pending.future;
          return Future.value(http.Response('{}', 404));
        }),
        sessionStore: MemorySessionStore(),
        trustStore: MemoryTrustStore(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField),
      'https://example.com/prefix',
    );
    await tester.tap(find.text('检查连接'));
    await tester.pump();
    expect(find.byType(MileafProgressLine), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    pending.complete(http.Response('', 503));
    await tester.pumpAndSettle();
    expect(find.byType(InlineBanner), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('登录口令默认遮蔽，错误后清空并给出状态条', (tester) async {
    final store = MemorySessionStore()
      ..value = jsonEncode({'site': 'https://example.com/prefix'});
    await tester.pumpWidget(
      MileafApp(
        client: MockClient(
          (_) async => http.Response('{"error":{"code":"unauthorized"}}', 401),
        ),
        sessionStore: store,
        trustStore: MemoryTrustStore(),
      ),
    );
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextFormField, '站点访问口令');
    final editable = tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(editable.obscureText, isTrue);
    expect(editable.autocorrect, isFalse);
    expect(editable.enableSuggestions, isFalse);
    await tester.enterText(field, 'synthetic-password');
    await tester.tap(find.text('登录'));
    await tester.pumpAndSettle();
    expect(find.byType(InlineBanner), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.widgetWithText(TextFormField, '站点访问口令'))
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets('初始化口令字段默认遮蔽且关闭建议', (tester) async {
    await tester.pumpWidget(
      MileafApp(
        client: MockClient((_) async => http.Response('{}', 404)),
        sessionStore: MemorySessionStore()
          ..value = jsonEncode({'site': 'https://example.com/prefix'}),
        trustStore: MemoryTrustStore(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('首次设置站点口令'));
    await tester.pumpAndSettle();
    for (final label in ['新站点口令', '再次输入口令']) {
      final field = find.widgetWithText(TextFormField, label);
      final editable = tester.widget<EditableText>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      );
      expect(editable.obscureText, isTrue, reason: label);
      expect(editable.autocorrect, isFalse, reason: label);
      expect(editable.enableSuggestions, isFalse, reason: label);
    }
  });
}
