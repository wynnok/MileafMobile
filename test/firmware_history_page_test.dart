import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/copy/messages.dart' as messages;
import 'package:mileaf/src/design/components/components.dart';

import 'support/owner_fixtures.dart';
import 'support/s08_server.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _card(int id) => find.byKey(ValueKey('firmware-update-$id'));

void main() {
  group('OX-A09 固件履历', () {
    testWidgets('履历不足时不显示没有记录', (tester) async {
      final server = S08Server(DateTime.utc(2026, 12, 2))
        ..softwareStatus = 'insufficient_data';
      await pumpFirmwareHistory(tester, server);
      expect(find.textContaining('数据不足'), findsOneWidget);
      expect(find.text('还没有固件更新记录'), findsNothing);
    });

    testWidgets('首屏显示进行中记录，加载更多后追加已完成记录', (tester) async {
      final server = S08Server(DateTime.utc(2026, 12, 2, 0, 30));
      await pumpFirmwareHistory(tester, server);

      expect(server.softwareQueries, [
        {'limit': '20'},
      ]);
      expect(
        find.byKey(const ValueKey('firmware-history-page')),
        findsOneWidget,
      );
      expect(find.text('已加载 1 条更新记录'), findsOneWidget);

      final ongoing = _card(2);
      expect(ongoing, findsOneWidget);
      expect(
        find.descendant(of: ongoing, matching: find.text('版本未记录')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ongoing, matching: find.text('升级中')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ongoing, matching: find.text('尚未结束')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ongoing, matching: find.text('结束后计算')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ongoing, matching: find.text('11月30日 01:00')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ongoing, matching: find.text('23 小时')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          RegExp(
            '^版本 版本未记录，升级中，开始 12月1日 00:00，结束 尚未结束，'
            '有效耗时 结束后计算，上次完成 11月30日 01:00，更新间隔 23 小时\$',
          ),
        ),
        findsOneWidget,
      );
      expect(_card(1), findsNothing);
      expect(find.text('已显示全部更新记录'), findsNothing);
      final notes = tester.widget<MileafDataNotes>(
        find.byType(MileafDataNotes),
      );
      expect(
        notes.groups.map((group) => group.note),
        contains('年度更新次数需要完整的年度记录或服务端聚合结果，暂不在此页显示。'),
      );
      final categories = notes.groups.map((group) => group.category).toList();
      expect(categories.toSet().length, categories.length);

      await _tap(
        tester,
        find.byKey(const ValueKey('firmware-history-load-more')),
      );

      expect(server.softwareQueries, [
        {'limit': '20'},
        {'limit': '20', 'cursor': 'older'},
      ]);
      expect(find.text('共 2 条更新记录'), findsOneWidget);
      expect(find.text('已显示全部更新记录'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('firmware-history-load-more')),
        findsNothing,
      );

      final completed = _card(1);
      expect(completed, findsOneWidget);
      expect(
        find.descendant(of: completed, matching: find.text('same')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: completed, matching: find.text('已完成')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: completed, matching: find.text('1 小时')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: completed, matching: find.text('没有前驱记录')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: completed, matching: find.text('—')),
        findsOneWidget,
      );
      expect(ongoing, findsOneWidget);
    });

    testWidgets('加载更多保留同版多次、按 id 去重，并呈现服务端跨页前驱与间隔', (tester) async {
      final server = S08Server(DateTime.utc(2026, 12, 2, 0, 30));
      final firstItems = (server.softwareFirst['items'] as List)
          .cast<Map<String, dynamic>>();
      firstItems.first['version'] = '2026.2.3';
      final second = Map<String, dynamic>.from(server.softwareSecond);
      final secondItems = (second['items'] as List)
          .cast<Map<String, dynamic>>();
      final predecessor = Map<String, dynamic>.from(secondItems.first)
        ..['version'] = '2026.2.3'
        ..['previous_completed_at'] = '2026-11-28T00:00:00Z'
        ..['interval_seconds'] = 172800
        ..['coverage'] = {'predecessor_available': true};
      second['items'] = [
        Map<String, dynamic>.from(firstItems.first),
        predecessor,
      ];
      server.softwareSecond = second;

      await pumpFirmwareHistory(tester, server);
      await _tap(
        tester,
        find.byKey(const ValueKey('firmware-history-load-more')),
      );

      expect(find.text('共 2 条更新记录'), findsOneWidget);
      expect(find.text('2026.2.3'), findsNWidgets(2));
      expect(_card(2), findsOneWidget);
      expect(_card(1), findsOneWidget);

      final crossPage = _card(1);
      expect(
        find.descendant(of: crossPage, matching: find.text('2 天')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: crossPage, matching: find.text('11月28日 00:00')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: crossPage, matching: find.text('1 小时')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: crossPage, matching: find.text('没有前驱记录')),
        findsNothing,
      );
      expect(
        find.descendant(of: crossPage, matching: find.text('—')),
        findsNothing,
      );
      final earlier = _card(2);
      expect(
        find.descendant(of: earlier, matching: find.text('23 小时')),
        findsOneWidget,
      );
    });

    testWidgets('加载更多失败保留当前列表，重试仅继续分页', (tester) async {
      final server = S08Server(DateTime.utc(2026, 12, 2, 0, 30));
      await pumpFirmwareHistory(tester, server);
      server.failSoftwareMore = true;

      await _tap(
        tester,
        find.byKey(const ValueKey('firmware-history-load-more')),
      );

      expect(server.softwareCalls, 2);
      expect(server.softwareQueries.last, {'limit': '20', 'cursor': 'older'});
      expect(_card(2), findsOneWidget);
      expect(find.text('已加载 1 条更新记录'), findsOneWidget);
      expect(find.text('没能加载更多固件更新，已保留当前列表'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('firmware-history-load-more')),
        findsOneWidget,
      );

      server.failSoftwareMore = false;
      await _tap(tester, find.text('重试'));

      expect(server.softwareCalls, 3);
      expect(server.softwareQueries.last, {'limit': '20', 'cursor': 'older'});
      expect(find.text('没能加载更多固件更新，已保留当前列表'), findsNothing);
      expect(_card(1), findsOneWidget);
      expect(find.text('共 2 条更新记录'), findsOneWidget);
      expect(find.text('已显示全部更新记录'), findsOneWidget);
    });

    testWidgets('首次读取失败显示错误状态，重试后呈现履历', (tester) async {
      final server = S08Server(DateTime.utc(2026, 12, 2, 0, 30))
        ..failSoftware = true;
      await pumpFirmwareHistory(tester, server);

      expect(server.softwareCalls, 1);
      expect(find.text('没能读取固件履历'), findsOneWidget);
      expect(find.text('确认网络与连接正常后重试。'), findsOneWidget);

      server.failSoftware = false;
      await _tap(tester, find.text('重试'));

      expect(server.softwareCalls, 2);
      expect(find.text('没能读取固件履历'), findsNothing);
      expect(_card(2), findsOneWidget);
      expect(find.text('已加载 1 条更新记录'), findsOneWidget);
    });

    testWidgets('刷新失败保留已加载记录，重试后替换列表', (tester) async {
      final server = S08Server(DateTime.utc(2026, 12, 2, 0, 30));
      await pumpFirmwareHistory(tester, server);
      expect(_card(2), findsOneWidget);
      final stale = messages.staleMessage(
        DateTime.utc(2026, 12, 2, 0, 30),
        server.now,
      );
      expect(stale, '没能更新，显示的是 刚刚 的数据');
      server.failSoftware = true;

      await _tap(tester, find.byTooltip('刷新固件履历'));

      expect(server.softwareCalls, 2);
      expect(_card(2), findsOneWidget);
      expect(find.text(stale), findsOneWidget);

      server.failSoftware = false;
      await _tap(tester, find.text('重试'));

      expect(server.softwareCalls, 3);
      expect(_card(2), findsOneWidget);
      expect(find.text(stale), findsNothing);
      expect(find.text('已加载 1 条更新记录'), findsOneWidget);
    });

    testWidgets('旧站点未声明固件能力时不请求更新并说明不支持', (tester) async {
      final server = S08Server(DateTime.utc(2026, 12, 2, 0, 30))
        ..meta = {'version': '0.3.0'};
      await pumpFirmwareHistory(tester, server);

      expect(server.softwareCalls, 0);
      expect(find.text('当前站点暂不支持固件履历'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('firmware-history-load-more')),
        findsNothing,
      );
    });

    testWidgets('仅声明能力但响应为 unsupported 时降级为不支持', (tester) async {
      final server = S08Server(DateTime.utc(2026, 12, 2, 0, 30))
        ..meta = ownerMeta(features: {'software_updates': true})
        ..softwareStatus = 'unsupported';
      await pumpFirmwareHistory(tester, server);

      expect(server.softwareCalls, 1);
      expect(find.text('当前站点暂不支持固件履历'), findsOneWidget);
      expect(find.text('还没有固件更新记录'), findsNothing);
    });

    testWidgets('没有更新记录时显示空态', (tester) async {
      final server = S08Server(DateTime.utc(2026, 12, 2, 0, 30))
        ..softwareEmpty = true;
      await pumpFirmwareHistory(tester, server);

      expect(server.softwareCalls, 1);
      expect(find.text('还没有固件更新记录'), findsOneWidget);
      expect(find.text('车辆开始或完成软件更新后，这里会出现版本履历。'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('firmware-history-load-more')),
        findsNothing,
      );
    });

    testWidgets('换车时清除旧车记录并按新车重新读取', (tester) async {
      final server = S08Server(DateTime.utc(2026, 12, 2, 0, 30));
      final workspace = await pumpFirmwareHistory(tester, server);
      expect(find.text('已加载 1 条更新记录'), findsOneWidget);

      server.softwareFirst = ownerFirmware();
      server.softwareFirst['items'] = [
        for (final item in ownerFirmware()['items'] as List)
          {...(item as Map<String, dynamic>), 'id': 9, 'version': '2026.3.0'},
      ];
      workspace.select(2);
      await tester.pumpAndSettle();

      expect(server.softwareCalls, 2);
      expect(_card(2), findsNothing);
      expect(_card(9), findsOneWidget);
      expect(find.text('2026.3.0'), findsOneWidget);
      expect(find.text('已加载 1 条更新记录'), findsOneWidget);
    });

    testWidgets('纯空白固件版本按缺失显示并保持语义一致', (tester) async {
      final server = S08Server(DateTime.utc(2026, 12, 2, 0, 30));
      final first =
          (server.softwareFirst['items'] as List).first as Map<String, dynamic>;
      first['version'] = '   ';
      await pumpFirmwareHistory(tester, server);

      final card = _card(2);
      expect(
        find.descendant(of: card, matching: find.text('版本未记录')),
        findsOneWidget,
      );
      expect(find.text('   '), findsNothing);
      expect(find.bySemanticsLabel(RegExp('^版本 版本未记录，升级中，')), findsOneWidget);
    });

    testWidgets('时区读取失败回退 UTC 时显示提示', (tester) async {
      final server = S08Server(DateTime.utc(2026, 12, 2, 0, 30));
      await pumpFirmwareHistory(tester, server, zoneFallback: true);

      expect(find.text(messages.timezoneUnreadableMessage()), findsOneWidget);
      expect(_card(2), findsOneWidget);
    });
  });
}
