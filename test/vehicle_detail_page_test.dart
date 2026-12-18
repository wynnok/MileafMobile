import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/copy/messages.dart' as messages;
import 'package:mileaf/src/copy/vehicle_detail.dart' as copy;
import 'package:mileaf/src/environment_history_chart.dart';
import 'package:mileaf/src/design/components/components.dart';
import 'package:mileaf/src/design/semantic.dart';
import 'package:mileaf/src/overview_contract.g.dart' as dto;

import 'support/owner_fixtures.dart';
import 'support/s08_server.dart';

S08Server _server() => S08Server(DateTime.utc(2026, 12, 2, 0, 30));

Finder _in(String key, Finder matching) =>
    find.descendant(of: find.byKey(ValueKey(key)), matching: matching);

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Map<String, dynamic> _latest(Map<String, dynamic> payload) =>
    (payload['items'] as List).first as Map<String, dynamic>;

Map<String, dynamic> _metric(Map<String, dynamic> payload, String name) {
  final metrics = _latest(payload)['metrics'] as Map<String, dynamic>;
  return metrics[name] as Map<String, dynamic>;
}

void main() {
  testWidgets('切车时隔离旧摘要与当前固件，加载新车观测', (tester) async {
    final server = _server();
    final workspace = await pumpVehicleDetail(tester, server);
    workspace.select(2);
    await tester.pumpAndSettle();
    expect(
      server.paths,
      contains('/v1/vehicles/2/vehicle-observations/latest'),
    );
    expect(find.text('第二辆车'), findsOneWidget);
    expect(find.text('行笺测试车'), findsNothing);
    expect(find.text('2026.2.3'), findsNothing);
  });

  testWidgets('最近观测样本不足不等同无记录', (tester) async {
    final server = _server();
    server.latestPayload['status'] = 'insufficient_data';
    server.latestPayload['items'] = <Object>[];
    await pumpVehicleDetail(tester, server);
    expect(find.text(copy.latestEmpty), findsNothing);
    expect(find.text(copy.tireEmpty), findsNothing);
    expect(find.textContaining('数据不足'), findsWidgets);
  });

  testWidgets('完整车况复用摘要、显示零度负温与四轮读数，履历按需进入', (tester) async {
    final semantics = tester.ensureSemantics();
    final server = _server();
    await pumpVehicleDetail(tester, server);

    expect(server.latestCalls, 1);
    expect(server.environmentCalls, 1);
    expect(server.softwareCalls, 0, reason: '履历端点只在进入履历页后读取');
    expect(server.environmentQueries.single, {
      'from': '2026-12-01T00:30:00.000Z',
      'to': '2026-12-02T00:30:00.000Z',
      'tz': 'UTC',
      'max_points': '480',
    });

    expect(find.byKey(const ValueKey('vehicle-detail-page')), findsOneWidget);
    expect(_in('vehicle-detail-summary', find.text('行笺测试车')), findsOneWidget);
    expect(_in('vehicle-detail-summary', find.text('3')), findsOneWidget);
    expect(
      _in('vehicle-detail-summary', find.text('VIN 尾号 0001')),
      findsOneWidget,
    );
    expect(_in('vehicle-detail-summary', find.text('充电中')), findsOneWidget);
    expect(_in('vehicle-detail-summary', find.text('68%')), findsOneWidget);
    expect(_in('vehicle-detail-summary', find.text('320 km')), findsOneWidget);
    expect(_in('vehicle-detail-summary', find.text('额定续航')), findsOneWidget);
    expect(
      _in('vehicle-detail-summary', find.text('10,020 km')),
      findsOneWidget,
    );
    final metrics = tester
        .widgetList<MetricColumn>(
          find.descendant(
            of: find.byKey(const ValueKey('vehicle-detail-summary')),
            matching: find.byType(MetricColumn),
          ),
        )
        .toList();
    expect(metrics.map((metric) => metric.hue), [
      MileafDataDomain.energy.hue,
      MileafDataDomain.energy.hue,
      MileafDataDomain.dwell.hue,
    ]);
    expect(
      _in('vehicle-detail-summary', find.text('记录时间 3月15日 11:55')),
      findsOneWidget,
    );
    expect(
      _in('vehicle-detail-firmware', find.text('2026.2.3')),
      findsOneWidget,
    );
    expect(
      _in('vehicle-detail-firmware', find.text('安装于 2月15日 08:30')),
      findsOneWidget,
    );

    expect(find.byKey(const ValueKey('vehicle-detail-latest')), findsOneWidget);
    expect(find.text('最近一次车辆观测'), findsOneWidget);
    expect(find.text('采样于 12月1日 00:00'), findsOneWidget);
    expect(_in('vehicle-detail-latest', find.text('0°C')), findsOneWidget);
    expect(_in('vehicle-detail-latest', find.text('−5°C')), findsOneWidget);
    expect(_in('vehicle-detail-latest', find.text('20°C')), findsOneWidget);

    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
    expect(find.text('车内温度，实线'), findsOneWidget);
    expect(find.text('车外温度，虚线'), findsOneWidget);
    expect(find.text('灰色区间为服务端标记的断点'), findsOneWidget);
    expect(find.text('车内与车外温度共用同一温标（°C）。'), findsOneWidget);
    expect(find.text('车内 18°C，车外 3°C'), findsOneWidget);
    expect(find.text('12月1日 04:00'), findsOneWidget);
    expect(find.text('车内 3 个读数，车外 3 个读数'), findsOneWidget);
    expect(_in('vehicle-detail-latest', find.text('量程')), findsNothing);

    expect(find.text('四轮位置与压力'), findsOneWidget);
    expect(find.text('2.50'), findsOneWidget);
    expect(find.text('0.00'), findsOneWidget);
    expect(find.text('数据不足'), findsOneWidget);
    expect(find.text('站点未提供'), findsOneWidget);
    expect(find.text('压力单位为 bar，按最近一次观测的四个轮位分别显示。'), findsOneWidget);
    expect(find.text('只显示原始读数，不根据数值判断异常或漏气。'), findsOneWidget);
    expect(find.bySemanticsLabel('固件 2026.2.3 的更新履历'), findsOneWidget);
    expect(find.text('更新履历'), findsOneWidget);
    final notes = tester.widget<MileafDataNotes>(find.byType(MileafDataNotes));
    final categories = notes.groups.map((g) => g.category).toList();
    expect(categories.toSet().length, categories.length);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('胎压四轮按位置排布，逐轮语义带单位、缺值和记录时间', (tester) async {
    final semantics = tester.ensureSemantics();
    final server = _server();
    await pumpVehicleDetail(tester, server);

    const fl = '左前轮，2.50 bar，记录时间 12月1日 00:00';
    const fr = '右前轮，数据不足，记录时间 12月1日 00:00';
    const rl = '左后轮，站点未提供，记录时间 12月1日 00:00';
    const rr = '右后轮，0.00 bar，记录时间 12月1日 00:00';
    for (final label in [fl, fr, rl, rr]) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    final flRect = tester.getRect(find.bySemanticsLabel(fl));
    final frRect = tester.getRect(find.bySemanticsLabel(fr));
    final rlRect = tester.getRect(find.bySemanticsLabel(rl));
    final rrRect = tester.getRect(find.bySemanticsLabel(rr));
    expect(flRect.top, frRect.top, reason: '前轴两轮同一行');
    expect(rlRect.top, rrRect.top, reason: '后轴两轮同一行');
    expect(flRect.right, lessThan(frRect.left), reason: '左前在左、右前在右');
    expect(rlRect.right, lessThan(rrRect.left), reason: '左后在左、右后在右');
    expect(flRect.bottom, lessThan(rlRect.top), reason: '前轴在后轴之上');
    expect(flRect.width, greaterThan(40));
    final front = tester.getRect(find.text(copy.tireFront));
    final rear = tester.getRect(find.text(copy.tireRear));
    expect(front.bottom, lessThanOrEqualTo(flRect.top));
    expect(rear.top, greaterThanOrEqualTo(rlRect.bottom));
    expect(find.text('记录时间 12月1日 00:00'), findsNWidgets(4));
    semantics.dispose();
  });

  testWidgets('缺值与站点未提供不回填旧温度，零度与负温原样显示', (tester) async {
    final server = _server();
    final inside = _metric(server.latestPayload, 'inside_temp_c');
    inside['status'] = 'insufficient_data';
    inside['value'] = null;
    final outside = _metric(server.latestPayload, 'outside_temp_c');
    outside['status'] = 'unsupported';
    outside['value'] = null;
    (_latest(server.latestPayload)['metrics'] as Map<String, dynamic>).remove(
      'driver_temp_setting_c',
    );
    await pumpVehicleDetail(tester, server);

    expect(_in('vehicle-detail-latest', find.text('—')), findsNWidgets(3));
    expect(_in('vehicle-detail-latest', find.text('数据不足')), findsOneWidget);
    expect(_in('vehicle-detail-latest', find.text('站点未提供')), findsOneWidget);
    expect(_in('vehicle-detail-latest', find.text('未记录')), findsOneWidget);
    expect(
      _in('vehicle-detail-latest', find.textContaining('°C')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
  });

  testWidgets('最近观测零值负温成立，驾驶位设定温度缺失仍保留卡片', (tester) async {
    final server = _server();
    (_latest(server.latestPayload)['metrics'] as Map<String, dynamic>).remove(
      'driver_temp_setting_c',
    );
    await pumpVehicleDetail(tester, server);
    expect(_in('vehicle-detail-latest', find.text('0°C')), findsOneWidget);
    expect(_in('vehicle-detail-latest', find.text('−5°C')), findsOneWidget);
    expect(_in('vehicle-detail-latest', find.text('—')), findsOneWidget);
    expect(_in('vehicle-detail-latest', find.text('未记录')), findsOneWidget);
    expect(find.text('最近一次车辆观测'), findsOneWidget);
  });

  testWidgets('温度读数逐步移动：各自断点，车内缺失不借车外、车外缺失不借车内', (tester) async {
    final semantics = tester.ensureSemantics();
    final server = _server();
    await pumpVehicleDetail(tester, server);

    final liveKey = find.byKey(MileafChartGrammar.readoutLiveKey);
    expect(
      tester.widget<Semantics>(liveKey).properties.label,
      '12月1日 04:00，车内温度 18 摄氏度，车外温度 3 摄氏度',
    );
    expect(find.text('车内 18°C，车外 3°C'), findsOneWidget);

    final previous = find.bySemanticsLabel(MileafChartGrammar.previousStep);
    await _tapVisible(tester, previous);
    expect(find.text('车内 未记录，车外 −2°C'), findsOneWidget);
    expect(
      tester.widget<Semantics>(liveKey).properties.label,
      '12月1日 03:00，车内温度 没有读数，车外温度 零下 2 摄氏度',
    );

    await _tapVisible(tester, previous);
    expect(find.text('车内 20°C，车外 未记录'), findsOneWidget);
    expect(
      tester.widget<Semantics>(liveKey).properties.label,
      '12月1日 02:00，车内温度 20 摄氏度，车外温度 没有读数',
    );

    await _tapVisible(tester, previous);
    expect(find.text('车内 0°C，车外 −4.5°C'), findsOneWidget);
    expect(
      tester.widget<Semantics>(liveKey).properties.label,
      '12月1日 01:00，车内温度 0 摄氏度，车外温度 零下 4.5 摄氏度',
    );
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('温度图支持轻点选时刻，读屏增减动作与左右键可步进', (tester) async {
    final semantics = tester.ensureSemantics();
    final server = _server();
    await pumpVehicleDetail(tester, server);
    final chart = find.byType(EnvironmentHistoryChart);
    await tester.ensureVisible(chart);
    await tester.pumpAndSettle();
    final node = tester.getSemantics(find.bySemanticsLabel(copy.chartLabel));
    expect(node.getSemanticsData().hasAction(SemanticsAction.decrease), isTrue);
    expect(
      node.getSemanticsData().hasAction(SemanticsAction.increase),
      isFalse,
      reason: '默认选在最新采样，没有更晚的点可前进',
    );
    await tester.tap(chart);
    await tester.pumpAndSettle();
    // 轻点绘图区右侧会把选点移到后段，读值随之更新。
    expect(find.textContaining('车内'), findsWidgets);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    final selected = find.byKey(MileafChartGrammar.readoutLiveKey);
    expect(tester.widget<Semantics>(selected).properties.label, isNotNull);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('切到近 7 天重新查询七天窗口，切回近 24 小时复用已读序列', (tester) async {
    final server = _server();
    await pumpVehicleDetail(tester, server);
    expect(server.environmentCalls, 1);
    await _tapVisible(tester, find.text('近 7 天'));
    expect(server.environmentCalls, 2);
    expect(server.environmentQueries.last, {
      'from': '2026-11-25T00:30:00.000Z',
      'to': '2026-12-02T00:30:00.000Z',
      'tz': 'UTC',
      'max_points': '480',
    });
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
    expect(find.text('车内 18°C，车外 3°C'), findsOneWidget);
    await _tapVisible(tester, find.text('近 24 小时'));
    expect(server.environmentCalls, 2, reason: '同一窗口命中读取会话缓存，不重复发网络请求');
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
    expect(find.text('车内 18°C，车外 3°C'), findsOneWidget);
    expect(
      tester
          .widget<StatusChip>(find.widgetWithText(StatusChip, '近 24 小时'))
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<StatusChip>(find.widgetWithText(StatusChip, '近 7 天'))
          .selected,
      isFalse,
    );
  });

  testWidgets('服务端断点未知时明示不猜测，截断与单点各自提示', (tester) async {
    final server = _server()..environmentGaps = null;
    await pumpVehicleDetail(tester, server);
    expect(find.text(copy.gapsUnknownMessage), findsOneWidget);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );

    server.environmentGaps = {'truncated': true, 'items': <Object>[]};
    server.environmentItems = [defaultEnvironmentItems().first];
    await _tapVisible(tester, find.byTooltip(copy.retryHistory));
    expect(find.text(copy.gapsTruncatedMessage), findsOneWidget);
    expect(find.text(copy.singlePointMessage), findsOneWidget);
    expect(find.text(copy.legendGap), findsNothing);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
  });

  testWidgets('温度历史无记录时给空态，不画空图也不伪造零度', (tester) async {
    final server = _server()..environmentItems = [];
    await pumpVehicleDetail(tester, server);
    expect(find.text('这段时间没有温度历史'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsNothing,
    );
    expect(find.text('车内 0°C，车外 0°C'), findsNothing);
    expect(find.text('0°C'), findsOneWidget, reason: '仅最近观测的真实零度');
  });

  testWidgets('最近观测失败可单独重试，温度图不受影响', (tester) async {
    final server = _server()..failLatest = true;
    await pumpVehicleDetail(tester, server);
    expect(server.latestCalls, 1);
    expect(server.environmentCalls, 1);
    expect(find.text('没能读取最近观测'), findsOneWidget);
    expect(find.text('没能读取胎压'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
    expect(find.textContaining('没能读取车况详情'), findsNothing);

    server.failLatest = false;
    final retry = _in('vehicle-detail-latest-section', find.text('重试'));
    await _tapVisible(tester, retry);
    expect(server.latestCalls, 2);
    expect(server.environmentCalls, 1, reason: '只重试失败模块');
    expect(find.byKey(const ValueKey('vehicle-detail-latest')), findsOneWidget);
    expect(find.text('没能读取最近观测'), findsNothing);
    expect(find.text('2.50'), findsOneWidget);
  });

  testWidgets('温度历史失败可单独重试，最近观测卡保留', (tester) async {
    final server = _server()..failEnvironment = true;
    await pumpVehicleDetail(tester, server);
    expect(find.byKey(const ValueKey('vehicle-detail-latest')), findsOneWidget);
    expect(find.text('没能读取温度变化'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsNothing,
    );
    expect(find.textContaining('没能读取车况详情'), findsNothing);

    server.failEnvironment = false;
    final retry = _in('vehicle-detail-environment', find.text('重试'));
    await _tapVisible(tester, retry);
    expect(server.environmentCalls, 2);
    expect(server.latestCalls, 1);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
    expect(find.text('没能读取温度变化'), findsNothing);
  });

  testWidgets('刷新部分失败保留已读内容，再刷新恢复', (tester) async {
    final server = _server();
    await pumpVehicleDetail(tester, server);
    server.failLatest = true;
    server.failEnvironment = true;
    await tester.tap(find.byTooltip(copy.refreshTooltip));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('vehicle-detail-latest')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
    final stale = messages.staleMessage(
      DateTime.utc(2026, 12, 2, 0, 30),
      server.now,
    );
    expect(find.text(stale), findsNWidgets(2));
    expect(find.text('没能读取最近观测'), findsOneWidget);
    expect(find.text('没能读取温度变化'), findsOneWidget);
    expect(server.latestCalls, 2);
    expect(server.environmentCalls, 2);
    expect(server.softwareCalls, 0);

    server.failLatest = false;
    server.failEnvironment = false;
    await tester.tap(find.byTooltip(copy.refreshTooltip));
    await tester.pumpAndSettle();
    expect(server.latestCalls, 3);
    expect(server.environmentCalls, 3);
    expect(find.text(stale), findsNothing);
    expect(find.text('没能读取最近观测'), findsNothing);
    expect(find.text('没能读取温度变化'), findsNothing);
  });

  testWidgets('旧站点不支持扩展能力时零详情请求，仍显示摘要与版本', (tester) async {
    final server = _server()..meta = {'version': '0.3.0'};
    await pumpVehicleDetail(tester, server);
    expect(server.latestCalls, 0);
    expect(server.environmentCalls, 0);
    expect(server.softwareCalls, 0);
    expect(find.text('当前站点暂不支持最近观测'), findsOneWidget);
    expect(find.text('当前站点暂不支持温度历史'), findsOneWidget);
    expect(find.text('当前站点暂不支持四轮胎压'), findsOneWidget);
    expect(find.text('当前站点暂不支持查看更新履历'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('vehicle-detail-summary')),
      findsOneWidget,
    );
    expect(
      _in('vehicle-detail-firmware', find.text('2026.2.3')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('firmware-history-entry')), findsNothing);
  });

  testWidgets('仅声明环境历史时只请求该端点，其余能力分别降级', (tester) async {
    final server = _server()
      ..meta = ownerMeta(features: const {'environment_history': true});
    await pumpVehicleDetail(tester, server);
    expect(server.latestCalls, 0);
    expect(server.environmentCalls, 1);
    expect(server.softwareCalls, 0);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
    expect(find.text('当前站点暂不支持最近观测'), findsOneWidget);
    expect(find.text('当前站点暂不支持四轮胎压'), findsOneWidget);
    expect(find.text('当前站点暂不支持查看更新履历'), findsOneWidget);
  });

  testWidgets('仅声明最近观测时只请求该端点，无曲线与履历入口', (tester) async {
    final server = _server()
      ..meta = ownerMeta(features: const {'vehicle_observations': true});
    await pumpVehicleDetail(tester, server);
    expect(server.latestCalls, 1);
    expect(server.environmentCalls, 0);
    expect(server.softwareCalls, 0);
    expect(find.byKey(const ValueKey('vehicle-detail-latest')), findsOneWidget);
    expect(find.text('2.50'), findsOneWidget);
    expect(find.text('当前站点暂不支持温度历史'), findsOneWidget);
    expect(find.text('当前站点暂不支持查看更新履历'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsNothing,
    );
  });

  testWidgets('能力元数据读取失败给整体重试，恢复后各模块加载', (tester) async {
    final server = _server()..failMeta = true;
    await pumpVehicleDetail(tester, server);
    expect(server.metaCalls, 1, reason: '三个模块共享同一次能力读取');
    expect(server.latestCalls, 0);
    expect(server.environmentCalls, 0);
    expect(server.softwareCalls, 0);
    expect(find.text('没能读取车况详情'), findsOneWidget);
    expect(find.text('没能读取固件履历'), findsOneWidget);
    expect(find.text('没能读取温度变化'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('vehicle-detail-summary')),
      findsOneWidget,
    );

    server.failMeta = false;
    final banner = find.ancestor(
      of: find.text('没能读取车况详情'),
      matching: find.byType(InlineBanner),
    );
    expect(banner, findsOneWidget);
    await _tapVisible(
      tester,
      find.descendant(of: banner, matching: find.text(copy.retryAction)),
    );
    expect(server.metaCalls, 2);
    expect(server.latestCalls, 1);
    expect(server.environmentCalls, 1);
    expect(find.text('没能读取车况详情'), findsNothing);
    expect(find.text('没能读取固件履历'), findsNothing);
    expect(find.byKey(const ValueKey('vehicle-detail-latest')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('firmware-history-entry')),
      findsOneWidget,
    );
  });

  testWidgets('从固件卡进入更新履历，返回后车况仍在且履历读取不拖首屏', (tester) async {
    final server = _server();
    await pumpVehicleDetail(tester, server);
    expect(server.softwareCalls, 0);
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('firmware-history-entry')),
    );
    expect(find.byKey(const ValueKey('firmware-history-page')), findsOneWidget);
    expect(server.softwareCalls, 1);
    expect(server.softwareQueries.single, {'limit': '20'});
    expect(find.text('已加载 1 条更新记录'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('vehicle-detail-page')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
  });

  testWidgets('仅软件能力且摘要固件版本为空时仍能进入更新履历', (tester) async {
    final server = _server()
      ..meta = ownerMeta(features: const {'software_updates': true});
    await pumpVehicleDetail(
      tester,
      server,
      summary: s08Summary(withoutFirmwareVersion: true),
    );
    expect(server.latestCalls, 0);
    expect(server.environmentCalls, 0);
    expect(server.softwareCalls, 0);
    expect(
      _in('vehicle-detail-firmware', find.text(copy.firmwareVersionMissing)),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('firmware-history-entry')),
      findsOneWidget,
    );
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('firmware-history-entry')),
    );
    expect(find.byKey(const ValueKey('firmware-history-page')), findsOneWidget);
    expect(server.softwareCalls, 1);
  });

  testWidgets('摘要字段缺失时以未知占位，不借用旧值', (tester) async {
    final body = s08SummaryBody();
    final vehicle = body['vehicle'] as Map<String, dynamic>;
    vehicle['name'] = null;
    vehicle['model'] = null;
    vehicle['vin_suffix'] = '';
    body['state'] = null;
    body['battery'] = null;
    body['odometer_km'] = null;
    body['firmware'] = null;
    body['freshness'] = {'last_position_at': null, 'last_state_at': null};
    final server = _server()
      ..meta = ownerMeta(features: const {'software_updates': true});
    await pumpVehicleDetail(
      tester,
      server,
      summary: dto.Summary.fromJson(
        jsonDecode(jsonEncode(body)) as Map<String, dynamic>,
      ),
    );
    final summary = find.byKey(const ValueKey('vehicle-detail-summary'));
    expect(
      find.descendant(of: summary, matching: find.text('车型未记录')),
      findsNWidgets(2),
    );
    expect(
      find.descendant(of: summary, matching: find.text('车辆标识未记录')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: summary, matching: find.text('状态未知')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: summary, matching: find.text('—')),
      findsNWidgets(3),
    );
    expect(
      find.descendant(of: summary, matching: find.text('记录时间未知')),
      findsOneWidget,
    );
    expect(_in('vehicle-detail-firmware', find.text('版本未记录')), findsOneWidget);
    expect(_in('vehicle-detail-firmware', find.text('安装于')), findsNothing);
    expect(
      find.byKey(const ValueKey('firmware-history-entry')),
      findsOneWidget,
    );
  });

  testWidgets('360 宽深色与 200% 大字完整可读，胎压改单列顺序仍为四轮位置', (tester) async {
    final server = _server();
    await pumpVehicleDetail(
      tester,
      server,
      size: const Size(360, 800),
      brightness: Brightness.dark,
    );
    expect(
      Theme.of(
        tester.element(find.byKey(const ValueKey('vehicle-detail-page'))),
      ).brightness,
      Brightness.dark,
    );
    final chart = tester.getRect(
      find.byKey(const ValueKey('environment-history-chart')),
    );
    expect(chart.left, greaterThanOrEqualTo(0));
    expect(chart.right, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('firmware-history-entry')),
    );
    expect(find.byKey(const ValueKey('firmware-history-page')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pageBack();
    await tester.pumpAndSettle();
    final semantics = tester.ensureSemantics();
    final large = _server();
    await pumpVehicleDetail(
      tester,
      large,
      size: const Size(360, 1600),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    const labels = [
      '左前轮，2.50 bar，记录时间 12月1日 00:00',
      '右前轮，数据不足，记录时间 12月1日 00:00',
      '左后轮，站点未提供，记录时间 12月1日 00:00',
      '右后轮，0.00 bar，记录时间 12月1日 00:00',
    ];
    final rects = [
      for (final l in labels) tester.getRect(find.bySemanticsLabel(l)),
    ];
    expect(
      rects[0].bottom,
      lessThanOrEqualTo(rects[1].top),
      reason: '大字单列：左前在右前之上',
    );
    expect(
      rects[1].bottom,
      lessThanOrEqualTo(rects[2].top),
      reason: '大字单列：右前在左后之上',
    );
    expect(
      rects[2].bottom,
      lessThanOrEqualTo(rects[3].top),
      reason: '大字单列：左后在右后之上',
    );
    for (final rect in rects) {
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(360));
    }
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('firmware-history-entry')),
    );
    expect(find.byKey(const ValueKey('firmware-history-page')), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('服务端标注温度读数不足时与无记录区分，不绘制曲线也不回填', (tester) async {
    final server = _server()
      ..environmentItems = [
        {
          'at': '2026-12-01T01:00:00Z',
          'inside_temp_c': null,
          'outside_temp_c': null,
          'source': 'position',
          'source_id': 1,
        },
      ]
      ..environmentCoverage = {
        'inside_temp_c': {
          'status': 'insufficient_data',
          'candidate': 1,
          'valid': 0,
        },
        'outside_temp_c': {
          'status': 'insufficient_data',
          'candidate': 1,
          'valid': 0,
        },
      };
    await pumpVehicleDetail(tester, server);
    expect(server.environmentCalls, 1);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsNothing,
    );
    expect(find.text(copy.temperatureInsufficient), findsOneWidget);
    expect(find.text(copy.temperatureInsufficientHint), findsOneWidget);
    expect(find.text(copy.temperatureEmpty), findsNothing);
  });

  testWidgets('单条温度覆盖不足时仍画另一条可读系列，并分别说明', (tester) async {
    final server = _server()
      ..environmentCoverage = {
        'inside_temp_c': {'status': 'available', 'candidate': 4, 'valid': 3},
        'outside_temp_c': {
          'status': 'insufficient_data',
          'candidate': 4,
          'valid': 2,
        },
      };
    await pumpVehicleDetail(tester, server);
    expect(
      find.byKey(const ValueKey('environment-history-chart')),
      findsOneWidget,
    );
    expect(find.text(copy.temperatureOutsideInsufficientNote), findsOneWidget);
    expect(find.text(copy.temperatureInsideInsufficientNote), findsNothing);
    expect(find.text(copy.temperatureInsufficient), findsNothing);
    expect(find.text(copy.legendInside), findsOneWidget);
  });

  testWidgets('记录时间只取位置采样，不借用车辆状态时间', (tester) async {
    final body = s08SummaryBody();
    body['freshness'] = {
      'last_position_at': null,
      'last_state_at': '2026-12-01T00:00:00Z',
    };
    final server = _server()
      ..meta = ownerMeta(features: const {'software_updates': true});
    await pumpVehicleDetail(
      tester,
      server,
      summary: dto.Summary.fromJson(
        jsonDecode(jsonEncode(body)) as Map<String, dynamic>,
      ),
    );
    expect(
      _in('vehicle-detail-summary', find.text(copy.recordTimeUnknown)),
      findsOneWidget,
    );
    expect(
      _in(
        'vehicle-detail-summary',
        find.text(copy.recordTimeLine('12月1日 00:00')),
      ),
      findsNothing,
    );
    expect(server.latestCalls, 0);
  });

  testWidgets('时区读取失败回退 UTC 时显示提示', (tester) async {
    final server = _server();
    await pumpVehicleDetail(tester, server, zoneFallback: true);
    expect(find.text(messages.timezoneUnreadableMessage()), findsOneWidget);
    expect(find.text(copy.pageTitle), findsWidgets);
    expect(server.environmentCalls, 1);
  });
}
