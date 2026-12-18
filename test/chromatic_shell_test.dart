import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mileaf/src/api.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/design/components/icons.dart';
import 'package:mileaf/src/design/semantic.dart';
import 'package:mileaf/src/design/theme.dart';
import 'package:mileaf/src/design/tokens.dart';
import 'package:mileaf/src/map/map_consent.dart';
import 'package:mileaf/src/map/map_key.dart';
import 'package:mileaf/src/map/map_privacy_page.dart';
import 'package:mileaf/src/session.dart';
import 'package:mileaf/src/session_pages.dart';

import 'support/map_key_fixture.dart';
import 'support/session_store.dart';
import 'support/shell_harness.dart';
import 'support/test_trust_store.dart';

/// MC10 票合同测试：工作区 / 设置 / 连接 / 地图的图标接线与「不上彩色」纪律。
///
/// 条款：CL05 + 映射表 #9（这三页不引入数据身份色相）、CL12/CL13/CL14（图标
/// 取色、尺寸、按钮图标在左且复述词义）、CL20（间距档位）。
void main() {
  group('工作区 / 车辆（CL12/CL13/CL14）', () {
    testWidgets('车辆弹层：车行 car 底座、当前车 accentSoft 面，刷新配 refresh', (tester) async {
      await pumpShell(tester);
      await tester.tap(find.text('行笺测试车'));
      await tester.pumpAndSettle();
      expect(find.text('选择车辆'), findsOneWidget);
      final sheet = find.byType(MileafSheetFrame);
      // P11/S15.6：车辆行改为 72 高 + 32 圆角图标底座，不再是 MileafGroupRow。
      expect(
        find.descendant(of: sheet, matching: find.byType(MileafGroupRow)),
        findsNothing,
      );
      final badges = tester
          .widgetList<MileafIconBadge>(
            find.descendant(of: sheet, matching: find.byType(MileafIconBadge)),
          )
          .toList();
      expect(badges.length, 2);
      for (final badge in badges) {
        expect(badge.icon, MileafIconName.car, reason: '车行身份图标 car');
        // 车辆是中性身份：统一 mutedPlum 底座，不借用业务域色相。
        expect(badge.hue, MileafHue.mutedPlum, reason: 'CL03：车辆中性底座');
      }
      // S15.6：行面由行自身 Material 承载，按语义面色反查（ancestor 顺序不保证）。
      Finder rowFace(Finder title, Color color) => find.ancestor(
        of: title,
        matching: find.byWidgetPredicate(
          (widget) => widget is Material && widget.color == color,
        ),
      );
      final selectedFace = rowFace(
        find.text('行笺测试车'),
        const MileafColors.light().accentSoft,
      );
      // 第二辆无名称：行标题即「型号，尾号」（区分信息不再重复第二行）。
      final plainFace = rowFace(
        find.textContaining('尾号 0002'),
        const MileafColors.light().surface,
      );
      expect(selectedFace, findsOneWidget, reason: '当前车辆整行用 accentSoft 面');
      expect(plainFace, findsOneWidget, reason: '非当前车辆是普通 surface 行');
      for (final face in [selectedFace, plainFace]) {
        expect(
          tester.getSize(face).height,
          greaterThanOrEqualTo(MileafSpace.rowMin),
          reason: 'S15.6：设置类行高 ≥ 72（含上下 s12）',
        );
      }
      final checks = tester
          .widgetList<MileafIcon>(
            find.descendant(
              of: sheet,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is MileafIcon && widget.name == MileafIconName.check,
              ),
            ),
          )
          .toList();
      expect(checks.length, 1, reason: '选中标记只在当前车辆行出现');
      expect(checks.single.color, const MileafColors.light().accentStrong);
      final refreshFinder = find.widgetWithText(MileafButton, '刷新车辆列表');
      expect(
        tester.widget<MileafButton>(refreshFinder).icon,
        MileafActionIcon.refresh,
        reason: '刷新配 refresh（图标只复述词义）',
      );
      final icon = find.descendant(
        of: refreshFinder,
        matching: find.byType(MileafIcon),
      );
      expect(icon, findsOneWidget);
      expect(
        tester.getSize(icon),
        Size.square(MileafIconMetrics.inline),
        reason: 'CL13.1：按钮内图标 inline 16',
      );
      expect(
        tester.getCenter(icon).dx,
        lessThan(tester.getCenter(find.text('刷新车辆列表')).dx),
        reason: 'CL14：图标在左',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('车辆页：站点车辆行 leading car，重试车辆读取用同一 refresh 字形', (tester) async {
      final session = SessionController(
        MileafApi(
          MockClient((_) async => http.Response('[]', 200)),
          trustStore: MemoryTrustStore(),
        ),
        MemorySessionStore(),
      );
      addTearDown(session.dispose);
      session.message = '服务返回格式不兼容，请核对 Mileaf Server 版本';
      session.vehicles = [
        Vehicle.fromJson(
          jsonDecode(
            '{"id":1,"name":"命名车辆","model":"3","vin_suffix":"VIN-SYNTH-1234",'
            '"state":null,"battery":null,'
            '"freshness":{"last_position_at":null,"last_state_at":null}}',
          ),
        ),
        Vehicle.fromJson(
          jsonDecode(
            '{"id":2,"name":null,"model":"Y","vin_suffix":"ABCD0002",'
            '"state":null,"battery":null,'
            '"freshness":{"last_position_at":null,"last_state_at":null}}',
          ),
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: mileafTheme(Brightness.light),
          home: VehiclePage(session: session, onSettings: () {}),
        ),
      );
      await tester.pumpAndSettle();
      final rows = tester.widgetList<MileafGroupRow>(
        find.byType(MileafGroupRow),
      );
      expect(rows.length, 2);
      for (final row in rows) {
        expect(row.leading, MileafIconName.car);
        expect(row.hue, isNull);
      }
      expect(
        tester
            .widget<MileafButton>(find.widgetWithText(MileafButton, '重试车辆读取'))
            .icon,
        MileafActionIcon.retry,
        reason: '重试与刷新是同一动作、同一字形',
      );
    });
  });

  group('地图设置页（CL12/CL14）', () {
    testWidgets('保存 Key 配 save，清除 Key 弹层动作配 close', (tester) async {
      final keys = await configuredMapKeys();
      await tester.pumpWidget(
        MaterialApp(
          theme: mileafTheme(Brightness.light),
          home: MapPrivacyPage(
            consent: MapConsentController(),
            providerName: '高德地图',
            keys: keys,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Android 地图 Key'));
      await tester.pumpAndSettle();
      final saveFinder = find.widgetWithText(MileafButton, '保存 Key');
      expect(
        tester.widget<MileafButton>(saveFinder).icon,
        MileafActionIcon.save,
      );
      final saveIcon = find.descendant(
        of: saveFinder,
        matching: find.byType(MileafIcon),
      );
      expect(tester.getSize(saveIcon), Size.square(MileafIconMetrics.inline));
      expect(
        tester.getCenter(saveIcon).dx,
        lessThan(tester.getCenter(find.text('保存 Key')).dx),
        reason: 'CL14：图标在左',
      );
      await tester.tap(find.text('取消更换'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('清除已保存的 Key'));
      await tester.pumpAndSettle();
      final sheet = find.byType(MileafSheetFrame);
      expect(sheet, findsOneWidget, reason: 'S16.6：确认动作使用共享弹层');
      final clearButton = find.widgetWithText(MileafButton, '清除 Key');
      final clearIcon = find.descendant(
        of: clearButton,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is MileafIcon && widget.name == MileafActionIcon.clear,
        ),
      );
      expect(clearIcon, findsOneWidget, reason: '清除配 close');
      expect(
        tester.widget<MileafIcon>(clearIcon).color,
        const MileafColors.light().error,
        reason: 'V11：危险操作使用 error，图标沿用按钮前景色',
      );
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(find.byType(MileafSheetFrame), findsNothing);
    });

    testWidgets('读取失败：重试行 leading refresh，标题与状态句同一起始线', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final keys = MapKeyController(TestKeyStore()..failRead = true);
      await keys.restore();
      await tester.pumpWidget(
        MaterialApp(
          theme: mileafTheme(Brightness.light),
          home: MapPrivacyPage(
            consent: MapConsentController(),
            providerName: '高德地图',
            keys: keys,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final retryRow = find.widgetWithText(MileafGroupRow, '重试读取配置');
      expect(retryRow, findsOneWidget);
      expect(
        tester.widget<MileafGroupRow>(retryRow).leading,
        MileafActionIcon.retry,
      );
      // R24：行首图标 20 落在卡片内边距，于是行标题与状态句同为「图标 + 间距」线。
      final icon = find.descendant(
        of: retryRow,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is MileafIcon && widget.name == MileafActionIcon.retry,
        ),
      );
      expect(tester.getSize(icon), Size.square(MileafIconMetrics.nav));
      expect(
        tester.widget<MileafIcon>(icon).color,
        const MileafColors.light().textSecondary,
        reason: '行首图标中性（不用数据身份色）',
      );
      expect(
        tester.getTopLeft(find.text('重试读取配置')).dx,
        tester.getTopLeft(find.text('地图配置读取失败')).dx,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('不上彩色与间距档位（源级守卫）', () {
    const held = <String>[
      'lib/src/workspace_page.dart',
      'lib/src/session_pages.dart',
      'lib/src/connection_page.dart',
      'lib/src/map/map_privacy_page.dart',
    ];

    test('本组四页不引入数据身份色相与裸色值', () {
      for (final path in held) {
        final source = File(path).readAsStringSync();
        // P11/Prism S15.6：设置类行允许 32 圆角图标底座，但车辆/连接这些中性对象
        // 只能用 mutedPlum 中性相；业务域色相（journey/mint/coral/plum/teal/sky）仍禁止。
        for (final match in RegExp(
          r'MileafHue\.([A-Za-z0-9]+)',
        ).allMatches(source)) {
          expect(
            match.group(1),
            'mutedPlum',
            reason: '$path 用了业务域色相 ${match.group(0)}',
          );
        }
        expect(
          source.contains('MileafDataDomain'),
          isFalse,
          reason: '$path 绑定数据域',
        );
        expect(
          RegExp(r'Color\(0x|0x[0-9A-Fa-f]{8}').hasMatch(source),
          isFalse,
          reason: '$path 出现裸色值',
        );
      }
    });

    test('本组四页的间距只用 CL20 档位', () {
      const tiers = {
        'inline2',
        's4',
        's8',
        's12',
        's16',
        's20',
        's24',
        's32',
        'section',
        'cardPad',
        'cardInset',
        // S15.6：行高 72 与图标底座 32 是 MileafSpace 里的尺寸档位，不是裸值。
        'rowMin',
        'iconBase',
      };
      for (final path in held) {
        final source = File(path).readAsStringSync();
        for (final match in RegExp(
          r'MileafSpace\.([A-Za-z0-9]+)',
        ).allMatches(source)) {
          expect(
            tiers,
            contains(match.group(1)),
            reason: '$path 用了非档位间距 ${match.group(0)}',
          );
        }
        expect(
          RegExp(r'(?:height|width):\s*[1-9][0-9]*(?:\.[0-9]+)?')
              .hasMatch(source),
          isFalse,
          reason: '$path 出现裸间距字面量',
        );
      }
    });
  });
}
