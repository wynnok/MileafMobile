import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mileaf/src/charging_page.dart';

import 'charging_expansion_test.dart' show chargingStatsV2;
import 'charging_reading_test.dart'
    show LedgerRecord, LedgerSite, openAllRecords, openLedger, ledgerOffset;
import 'charging_test.dart' show jsonResponse;
import 'overview_test.dart' show background, foreground;

/// OX-U05 缺费查找：账目卡次数入口 → 费用未知列表 → 既有单笔补录表单。
///
/// 服务端口径由夹具按 `matching(query)` 重算：`sessions` 只含已结束的
/// 记录（进行中的不计），`cost_known_sessions` 只数非空费用（0 元也算已知）。
class MissingLedger extends LedgerSite {
  MissingLedger({super.version, super.capability, super.pageSize});

  /// 进行中的充电：服务端 `time_basis=ended_at` 不会把它们算进已完成次数，
  /// 缺费列表也不会返回它们。
  final running = <int>{};
  int? patchStatus;
  String? statsTo;
  String? statsBasis;
  int? knownOverride;
  bool patchTimeout = false;

  @override
  List<LedgerRecord> matching(Map<String, String> query) {
    final found = super.matching(query);
    // 服务端只在按结束时间归期时排除进行中的充电。夹具照此门控，
    // 客户端少了 time_basis=ended_at 就会把进行中的记录混进来。
    if (query['time_basis'] != 'ended_at') return found;
    return found.where((record) => !running.contains(record.id)).toList();
  }

  @override
  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (request.method == 'PATCH' && path.endsWith('/cost')) {
      // 基类只登记真正落库的写入；失败分支在这里自己登记，避免重复计数。
      if (patchTimeout) {
        writes.add(request);
        throw TimeoutException('write timed out');
      }
      if (patchStatus != null) {
        writes.add(request);
        return http.Response('', patchStatus!);
      }
      return super.handle(request);
    }
    if (path.endsWith('/stats') &&
        request.url.queryParameters['kind'] == 'charging') {
      // 这一分支在基类登记 reads 之前就返回，缺费统计的读取要自己登记。
      if (request.method == 'GET') reads.add(request);
      if (statsFailures > 0) {
        statsFailures--;
        return http.Response('', 503);
      }
      final found = matching(request.url.queryParameters);
      final body = chargingStatsV2();
      final params = request.url.queryParameters;
      body['query'] = {
        'from': params['from'],
        'to': statsTo ?? params['to'],
        'tz': params['tz'],
        'time_basis': statsBasis ?? 'ended_at',
        'filters': {
          for (final k in [
            'charging_type',
            'cost_status',
            'location_id',
            'query',
          ])
            k: params[k],
        },
      };
      final totals = body['totals'] as Map<String, dynamic>;
      totals['sessions'] = found.length;
      totals['cost_known_sessions'] =
          knownOverride ?? found.where((record) => record.cost != null).length;
      return jsonResponse(
        body,
        headers: {'cache-control': 'max-age=$statsMaxAge'},
      );
    }
    return super.handle(request);
  }
}

Finder ledgerScrollable() => find
    .descendant(
      of: find.byType(ChargingPage),
      matching: find.byType(Scrollable),
    )
    .first;

/// 从账目卡进入缺费列表。
Future<void> openMissingCosts(WidgetTester tester, {int count = 2}) async {
  final entry = find.text('$count 次费用未记录');
  await tester.scrollUntilVisible(entry, 120, scrollable: ledgerScrollable());
  await tester.pumpAndSettle();
  // 窄屏或大字时入口可能只露出一部分，先把它移到可点区域再点按。
  await Scrollable.ensureVisible(tester.element(entry), alignment: 0.4);
  await tester.pumpAndSettle();
  await tester.tap(entry);
  await tester.pumpAndSettle();
}

/// 在缺费列表里走既有单笔表单：填单价后提交。
Future<void> fillRecord(
  WidgetTester tester,
  int id, {
  String price = '1.25',
}) async {
  final row = find.byKey(ValueKey('charge-$id'));
  await tester.scrollUntilVisible(row, 120, scrollable: ledgerScrollable());
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(of: row, matching: find.text('补录费用')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, price);
  await tester.pumpAndSettle();
  await tester.tap(find.text('确认补录'));
  await tester.pumpAndSettle();
}

Future<void> closeSheet(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// 列表会停在补录过的记录处；断言顶部数量前先回到列表顶部。
Future<void> scrollToLedgerTop(WidgetTester tester) async {
  await tester.drag(ledgerScrollable(), const Offset(0, 1200));
  await tester.pumpAndSettle();
}

Future<void> openCostForm(WidgetTester tester, int id) async {
  final row = find.byKey(ValueKey('charge-$id'));
  await tester.scrollUntilVisible(row, 120, scrollable: ledgerScrollable());
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(of: row, matching: find.text('补录费用')));
  await tester.pumpAndSettle();
}

/// 账本/缺费列表的首屏读取：同一路径也用于进行中列表（按开始时间归期），
/// 这里只取已完成口径的读取。
http.Request listRead(List<http.Request> reads) => reads.lastWhere(
  (request) =>
      request.url.path.endsWith('/vehicles/1/charging-sessions') &&
      request.url.queryParameters['time_basis'] == 'ended_at',
);

void main() {
  testWidgets('缺费查询冻结统计实际截止，返回恢复原滚动位置', (tester) async {
    final site = MissingLedger()..statsTo = '2026-03-30T09:00:00Z';
    await openLedger(tester, site);
    final entry = find.text('2 次费用未记录');
    await Scrollable.ensureVisible(tester.element(entry), alignment: .12);
    await tester.pumpAndSettle();
    final before = ledgerOffset(tester);
    expect(before, greaterThan(0));
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(
      listRead(site.reads).url.queryParameters['to'],
      '2026-03-30T09:00:00.000Z',
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('2 次费用未记录'), findsOneWidget);
    expect(ledgerOffset(tester), closeTo(before, 1));
  });
  for (final invalid in ['basis', 'count']) {
    testWidgets('缺费统计口径异常不提供入口 $invalid', (tester) async {
      final site = MissingLedger();
      if (invalid == 'basis') site.statsBasis = 'started_at';
      if (invalid == 'count') site.knownOverride = -1;
      await openLedger(tester, site);
      expect(
        find.byKey(const ValueKey('charging-missing-costs')),
        findsNothing,
      );
    });
  }
  testWidgets('账目卡显示缺费次数，点按进入费用未知列表并可返回原视图', (tester) async {
    final site = MissingLedger();
    await openLedger(tester, site);
    expect(find.textContaining('6 次中 4 次有费用'), findsOneWidget);
    expect(find.text('2 次费用未记录'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('charging-missing-costs')),
      findsOneWidget,
    );
    http.Request read(String suffix) =>
        site.reads.lastWhere((request) => request.url.path.endsWith(suffix));
    final ledgerList = read('/vehicles/1/charging-sessions');
    // 概览页也会请求 /stats；账目卡的覆盖数只认充电统计。
    final ledgerStats = site.reads.lastWhere(
      (request) =>
          request.url.path.endsWith('/stats') &&
          request.url.queryParameters['kind'] == 'charging',
    );
    site.reads.clear();
    await openMissingCosts(tester);
    // 进入只换列表条件：一次列表读取，不重取统计（否则账目卡会换口径）。
    expect(site.reads.where((r) => r.url.path.endsWith('/stats')), isEmpty);
    expect(
      site.reads.where(
        (r) => r.url.path.endsWith('/vehicles/1/charging-sessions'),
      ),
      hasLength(1),
    );
    expect(site.reads.last.url.queryParameters['cost_status'], 'unknown');
    final missingList = read('/vehicles/1/charging-sessions');
    // 保留原期间与归期：缺费列表的窗口和账目卡统计完全一致，仍按结束时间归期。
    expect(
      missingList.url.queryParameters['from'],
      ledgerList.url.queryParameters['from'],
    );
    expect(
      missingList.url.queryParameters['to'],
      ledgerList.url.queryParameters['to'],
    );
    expect(missingList.url.queryParameters['time_basis'], 'ended_at');
    expect(
      ledgerStats.url.queryParameters['from'],
      ledgerList.url.queryParameters['from'],
    );
    expect(ledgerStats.url.queryParameters['time_basis'], 'ended_at');
    expect(find.text('费用未记录的充电'), findsOneWidget);
    expect(find.text('全部充电记录'), findsNothing);
    expect(find.text('费用：未知'), findsOneWidget);
    expect(find.text('仍有 2 次费用未记录'), findsOneWidget);
    expect(find.byKey(const ValueKey('charge-9')), findsOneWidget);
    expect(find.byKey(const ValueKey('charge-32')), findsOneWidget);
    expect(find.byKey(const ValueKey('charge-31')), findsNothing);
    // 返回原账本：不重取统计，账目卡与最近充电恢复。
    site.reads.clear();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(site.reads.where((r) => r.url.path.endsWith('/stats')), isEmpty);
    expect(find.text('全部充电记录'), findsNothing);
    expect(find.text('2 次费用未记录'), findsOneWidget);
    expect(find.textContaining('6 次中 4 次有费用'), findsOneWidget);
    expect(find.text('费用：未知'), findsNothing);
    expect(find.text('清除筛选'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('免费充电属于已记录费用，缺费数不把它算进来', (tester) async {
    final site = MissingLedger();
    site.records.firstWhere((r) => r.id == 31).cost = 0;
    await openLedger(tester, site);
    expect(find.textContaining('6 次中 4 次有费用'), findsOneWidget);
    expect(find.text('2 次费用未记录'), findsOneWidget);
    expect(find.text('3 次费用未记录'), findsNothing);
    await openMissingCosts(tester);
    expect(find.byKey(const ValueKey('charge-31')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('进行中的充电不计入缺费次数，也不出现在缺费列表', (tester) async {
    final site = MissingLedger();
    site.records.add(
      LedgerRecord(
        40,
        '2026-03-30T01:00:00Z',
        '2026-03-30T02:00:00Z',
        cost: null,
      ),
    );
    site.running.add(40);
    await openLedger(tester, site);
    expect(find.text('2 次费用未记录'), findsOneWidget);
    await openMissingCosts(tester);
    expect(find.byKey(const ValueKey('charge-40')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('缺费数与可补录数分开：能量无效的记录仍列出但没有补录动作', (tester) async {
    final site = MissingLedger();
    site.records.firstWhere((r) => r.id == 32)
      ..added = 0
      ..used = 0;
    await openLedger(tester, site);
    await openMissingCosts(tester);
    expect(find.byKey(const ValueKey('charge-32')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('charge-32')),
        matching: find.text('补录费用'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('charge-9')),
        matching: find.text('补录费用'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('旧站点仍可查看缺费次数与只读列表，只是没有补录动作', (tester) async {
    final site = MissingLedger(version: '0.3.0');
    await openLedger(tester, site);
    expect(find.text('2 次费用未记录'), findsOneWidget);
    await openMissingCosts(tester);
    expect(find.byKey(const ValueKey('charge-9')), findsOneWidget);
    expect(find.text('补录费用'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('没有可靠统计时不猜缺费数量', (tester) async {
    // 概览页也会读同一份充电统计，所以先让它一直失败，再由「重试」恢复。
    final site = MissingLedger()..statsFailures = 99;
    await openLedger(tester, site);
    expect(find.textContaining('次费用未记录'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(ChargingPage),
        matching: find.textContaining('没能读取充电统计'),
      ),
      findsOneWidget,
    );
    site.statsFailures = 0;
    await tester.tap(
      find.descendant(of: find.byType(ChargingPage), matching: find.text('重试')),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 次费用未记录'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('能力降级到旧契约后不再显示缺费入口', (tester) async {
    final site = MissingLedger();
    await openLedger(tester, site);
    expect(find.text('2 次费用未记录'), findsOneWidget);
    site
      ..version = '0.1.0'
      ..capability = false;
    background(tester);
    foreground(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('次费用未记录'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('服务禁用 403：保留只读查询并说明原因', (tester) async {
    final site = MissingLedger()..patchStatus = 403;
    await openLedger(tester, site);
    await openMissingCosts(tester);
    await fillRecord(tester, 9);
    expect(find.text('站点尚未开启费用补录，请联系管理员'), findsOneWidget);
    expect(site.writes, hasLength(1));
    await closeSheet(tester);
    await scrollToLedgerTop(tester);
    // 403 之后仍可查询：记录还在，数量不变。
    expect(find.byKey(const ValueKey('charge-9')), findsOneWidget);
    expect(find.text('仍有 2 次费用未记录'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('冲突 409：先重读记录再说明状态已变化', (tester) async {
    final site = MissingLedger()..patchStatus = 409;
    await openLedger(tester, site);
    await openMissingCosts(tester);
    await fillRecord(tester, 9);
    expect(find.text('记录状态已变化，暂无法确认是否可补录'), findsOneWidget);
    expect(
      site.reads
          .where((r) => r.url.path.endsWith('/charging-sessions/9'))
          .length,
      greaterThanOrEqualTo(2),
      reason: '409 必须先重读记录再下结论',
    );
    await closeSheet(tester);
    await scrollToLedgerTop(tester);
    expect(find.text('仍有 2 次费用未记录'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('冲突 409 后重读发现已有费用：说明并结束编辑', (tester) async {
    final site = MissingLedger()..patchStatus = 409;
    await openLedger(tester, site);
    await openMissingCosts(tester);
    await openCostForm(tester, 9);
    // 409 之前别处已经补上这笔费用，重读要把结果说清楚。
    site.records.firstWhere((record) => record.id == 9).cost = 12.0;
    await tester.enterText(find.byType(TextField).last, '1.25');
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认补录'));
    await tester.pumpAndSettle();
    expect(find.textContaining('该记录已有费用'), findsOneWidget);
    // 记录已有费用就不再具备补录资格：只剩关闭，不会重复写入。
    expect(find.text('确认补录'), findsNothing);
    expect(find.text('关闭'), findsOneWidget);
    expect(site.writes, hasLength(1));
    await closeSheet(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('提交超时结果不明：先重读确认，再重新提交', (tester) async {
    final site = MissingLedger()..patchTimeout = true;
    await openLedger(tester, site);
    await openMissingCosts(tester);
    await fillRecord(tester, 9);
    expect(find.text('补录结果尚未确认，请先查询最新结果'), findsOneWidget);
    // 结果不明只提示查询：不自动重发，已填单价保留在表单里。
    expect(site.writes, hasLength(1));
    expect(find.text('1.25'), findsOneWidget);
    site.patchTimeout = false;
    await tester.tap(find.text('查询最新结果'));
    await tester.pumpAndSettle();
    expect(site.writes, hasLength(1), reason: '查询最新结果不能触发写入');
    expect(find.textContaining('最新读取仍无费用'), findsOneWidget);
    // 确认未写入后可重新提交，成功后剩余数量随之下降。
    await tester.tap(find.text('确认补录'));
    await tester.pumpAndSettle();
    expect(site.writes, hasLength(2));
    expect(find.textContaining('费用已补录'), findsOneWidget);
    expect(find.byKey(const ValueKey('charge-9')), findsNothing);
    expect(find.text('仍有 1 次费用未记录'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('补录成功后刷新失败提示旧值，重试后数量下降并可继续补下一笔', (tester) async {
    final site = MissingLedger();
    await openLedger(tester, site);
    await openMissingCosts(tester);
    site.statsFailures = 1;
    await fillRecord(tester, 9);
    final patch = site.writes.single;
    expect(patch.method, 'PATCH');
    expect(patch.url.path, endsWith('/charging-sessions/9/cost'));
    // 线格式：金额以字符串小数提交，服务端不接收浮点近似值。
    expect(jsonDecode(patch.body), {'unit_price': '1.25'});
    expect(find.textContaining('费用已补录'), findsOneWidget);
    expect(find.textContaining('部分汇总暂未更新'), findsOneWidget);
    // 记录已刷新，统计仍是旧值：剩余数量保持不变。
    expect(find.byKey(const ValueKey('charge-9')), findsNothing);
    expect(find.byKey(const ValueKey('charge-32')), findsOneWidget);
    expect(find.text('仍有 2 次费用未记录'), findsOneWidget);
    await scrollToLedgerTop(tester);
    await tester.tap(
      find.descendant(of: find.byType(ChargingPage), matching: find.text('重试')),
    );
    await tester.pumpAndSettle();
    expect(find.text('仍有 1 次费用未记录'), findsOneWidget);
    // 继续处理下一笔。
    await fillRecord(tester, 32);
    expect(find.byKey(const ValueKey('charge-32')), findsNothing);
    expect(find.textContaining('次费用未记录'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('最后一笔补录后移除缺费入口', (tester) async {
    final site = MissingLedger();
    site.records.removeWhere((record) => record.id == 9);
    await openLedger(tester, site);
    expect(find.text('1 次费用未记录'), findsOneWidget);
    await openMissingCosts(tester, count: 1);
    expect(find.text('仍有 1 次费用未记录'), findsOneWidget);
    await fillRecord(tester, 32);
    expect(find.byKey(const ValueKey('charge-32')), findsNothing);
    expect(find.textContaining('筛选后没有已完成的充电'), findsOneWidget);
    expect(find.textContaining('次费用未记录'), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('次费用未记录'), findsNothing);
    expect(find.textContaining('5 次中 5 次有费用'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('缺费视图沿用当前期间与地点条件', (tester) async {
    final site = MissingLedger();
    await openLedger(tester, site);
    await openAllRecords(tester);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('charging-search')), '地库');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.textContaining('地点搜索：地库'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    site.reads.clear();
    await openMissingCosts(tester);
    expect(find.textContaining('地点搜索：地库'), findsOneWidget);
    expect(find.text('费用：未知'), findsOneWidget);
    final list = listRead(site.reads);
    expect(list.url.queryParameters['query'], '地库');
    expect(list.url.queryParameters['cost_status'], 'unknown');
    // 视图内换类型仍留在缺费结果里：两个条件同发，标题不变。
    await tester.tap(find.text('全部类型'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AC').last);
    await tester.pumpAndSettle();
    final filtered = listRead(site.reads);
    expect(filtered.url.queryParameters['charging_type'], 'ac');
    expect(filtered.url.queryParameters['cost_status'], 'unknown');
    expect(find.text('费用未记录的充电'), findsOneWidget);
    expect(find.text('类型：AC'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏大字下入口与列表可读，读屏给出完整动作', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final site = MissingLedger();
    await openLedger(tester, site);
    tester.view.physicalSize = const Size(320, 900);
    await tester.pumpAndSettle();
    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('查看 2 次费用未记录的充电'), findsOneWidget);
    await openMissingCosts(tester);
    expect(find.text('费用未记录的充电'), findsOneWidget);
    expect(find.text('仍有 2 次费用未记录'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
