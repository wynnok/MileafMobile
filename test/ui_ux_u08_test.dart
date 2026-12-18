import 'dart:convert';
import 'dart:io';

import 'package:mileaf/main.dart';
import 'package:mileaf/src/appearance.dart';
import 'package:mileaf/src/design/components/module.dart';
import 'package:mileaf/src/design/components/nav_bar.dart';
import 'package:mileaf/src/design/components/top_bar.dart';
import 'package:mileaf/src/design/tokens.dart';
import 'package:mileaf/src/workspace.dart';

import 'support/a_gallery_fixture.dart';
import 'support/c_fixture.dart';
import 'support/session_store.dart';
import 'support/vehicle_preferences.dart';
import 'support/render_fonts.dart';
import 'support/render_png.dart';
import 'support/test_trust_store.dart' show MemoryTrustStore;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'statistics_range_test.dart' show rangeResponse;
import 'statistics_parking_test.dart' show parkingResponse;
import 'statistics_insights_test.dart' show comparisonClient;
import 'statistics_test.dart' show openStats, fixture;
import 'support/statistics_insights_fixture.dart';

void main() {
  testWidgets('长期直接展示双专题，说明统一置底，进入前不预取', (tester) async {
    final reads = <String>[];
    final client = MockClient((r) async {
      reads.add(r.url.toString());
      if (r.url.path.endsWith('/vehicles')) return fixture('vehicles');
      if (r.url.path.endsWith('/summary')) return fixture('summary');
      if (r.url.path.endsWith('/meta')) {
        return http.Response(
          jsonEncode(
            statisticsInsightsMeta(
              features: {
                'driving_coverage': true,
                'range_observations': true,
                'parking_observations': true,
              },
            ),
          ),
          200,
        );
      }
      if (r.url.path.endsWith('/range-observations')) {
        return http.Response(jsonEncode(rangeResponse()), 200);
      }
      if (r.url.path.endsWith('/parking-observations')) {
        return http.Response(jsonEncode(parkingResponse(r.url)), 200);
      }
      if (r.url.queryParameters['kind'] == 'charging') {
        return fixture('charging-stats');
      }
      if (r.url.path.endsWith('/stats')) {
        return http.Response(jsonEncode(statisticsInsightsFixture(r.url)), 200);
      }
      return http.Response('{}', 503);
    });
    await openStats(
      tester,
      client,
      () => DateTime.utc(2026, 10, 28, 11),
      () => 'Asia/Shanghai',
      statisticsInsights: true,
    );
    await tester.scrollUntilVisible(
      find.text('长期'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    Iterable<String> observations() =>
        reads.where((url) => url.contains('-observations'));
    expect(observations(), isEmpty);
    await tester.tap(find.text('长期'));
    await tester.pumpAndSettle();
    expect(observations(), hasLength(2));
    expect(find.text('展开长期续航'), findsNothing);
    expect(find.text('展开停放观察'), findsNothing);
    final range = find.byTooltip('刷新续航观察');
    final parking = find.byTooltip('刷新停放观察');
    for (final button in [range, parking]) {
      expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
    }
    expect(
      tester.getTopLeft(range).dy,
      lessThan(tester.getTopLeft(parking).dy),
    );
    expect(
      find.byWidgetPredicate((w) => w is MileafModuleCard && w.solid),
      findsOneWidget,
    );
    expect(find.text('数据说明'), findsNothing);
    final notes = find.text('关于这些数据');
    expect(notes, findsOneWidget);
    expect(
      tester.getTopLeft(notes).dy,
      greaterThan(
        tester.getBottomLeft(find.byKey(const Key('parking-trend-chart'))).dy,
      ),
    );
    await tester.ensureVisible(find.text('时间与时区'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('时间与时区'));
    await tester.pumpAndSettle();
    expect(find.textContaining('独立本地月'), findsWidgets);
    expect(find.textContaining('Asia/Shanghai'), findsOneWidget);
  });

  testWidgets('主图读值带真实参照区间和差值，摘要各行独立', (tester) async {
    await openStats(
      tester,
      comparisonClient(),
      () => DateTime.utc(2026, 10, 28, 11),
      () => 'Asia/Shanghai',
      statisticsInsights: true,
    );
    // P06：主图改紧凑读数行，参照与差值由图表语法写成一句（R29/CP03）。
    expect(
      find.bySemanticsLabel(RegExp(r'上月同期 9月1日–28日 20 km，持平')),
      findsOneWidget,
      reason: '朗读句给出真实参照区间与差值',
    );
    // 读数头日期行按 CP04 DF1（M月D日）：夹具唯一桶是本月首日。
    expect(find.text('10月1日'), findsOneWidget);
    // 可见处同一参照以图例名称出现（CP02 用真实名称 + DF3 区间）。
    expect(find.text('上月同期 9月1日–28日'), findsOneWidget);
    // 结论卡一句比较（CP03：多/少/持平写进句子）。
    expect(find.text('与上月同期持平'), findsOneWidget);
    // Spec mobile-v1 §11：电耗整数（原值 187.5 提供，上屏 188）。
    await tester.scrollUntilVisible(
      find.text('188 Wh/km'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('188 Wh/km'), findsOneWidget);
    // 专题卡各自独立：能耗与补能（费用记录覆盖）不互相依赖。
    expect(find.byKey(const ValueKey('statistics-topic-能耗')), findsOneWidget);
    expect(find.textContaining('次有费用'), findsWidgets);
  });
  testWidgets('全部指标保留驾驶与充电原始指标入口', (tester) async {
    await openStats(
      tester,
      comparisonClient(),
      () => DateTime.utc(2026, 10, 28, 11),
      () => 'Asia/Shanghai',
      statisticsInsights: true,
    );
    await tester.scrollUntilVisible(
      find.widgetWithText(TextButton, '全部指标').hitTestable(),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.widgetWithText(TextButton, '全部指标'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('原始统计指标'));
    await tester.pumpAndSettle();
    expect(find.text('驾驶统计'), findsOneWidget);
    expect(find.text('充电统计'), findsOneWidget);
  });

  const output = String.fromEnvironment('MILEAF_U08_RENDER_OUTPUT');
  const font = String.fromEnvironment('MILEAF_RENDER_FONT');
  testWidgets('U08 正式 Flutter 页面矩阵与完整滚动', (tester) async {
    await loadRenderFonts(cjkFontPath: font);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetPadding();
      tester.view.resetViewPadding();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final files = <String>[];
    final measurements = <Map<String, Object?>>[];
    for (final size in [
      const Size(360, 800),
      const Size(320, 568),
      const Size(390, 844),
      const Size(768, 1024),
    ]) {
      tester.view.physicalSize = size;
      for (final scenario in ['normal', 'empty', 'missing', 'legacy', 'long']) {
        if (size.width != 360 && scenario != 'normal') continue;
        for (final dark in [false, true]) {
          for (final scale
              in size.width == 360
                  ? [
                      1.0,
                      if (scenario == 'normal') ...[1.3, 1.5],
                      2.0,
                    ]
                  : [size.width == 390 ? 1.0 : 2.0]) {
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            final appearance = AppearanceController(
              _Appearance(dark ? 'dark' : 'light'),
            );
            await appearance.restore();
            final session = MemorySessionStore()
              ..value = jsonEncode({
                'site': cSite,
                'token': 'test',
                'expires_at': '2099-01-01T00:00:00Z',
              });
            final client = aGalleryClient(
              scenario: ['legacy', 'long'].contains(scenario)
                  ? 'normal'
                  : scenario,
              longFields: scenario == 'long',
              vehicleName: scenario == 'long' ? '上海至杭州通勤与周末旅行的行笺长名称车辆' : null,
            );
            final boundary = GlobalKey();
            final name =
                'u08-statistics-$scenario-${dark ? 'dark' : 'light'}-${size.width.toInt()}-${(scale * 100).round()}';
            await tester.pumpWidget(
              RepaintBoundary(
                key: boundary,
                child: MileafApp(
                  key: ValueKey(name),
                  client: MockClient((r) async {
                    if (scenario == 'legacy' && r.url.path.endsWith('/meta')) {
                      return fixture('meta');
                    }
                    final forwarded = http.Request(r.method, r.url)
                      ..headers.addAll(r.headers)
                      ..bodyBytes = r.bodyBytes;
                    return http.Response.fromStream(
                      await client.send(forwarded),
                    );
                  }),
                  sessionStore: session,
                  trustStore: MemoryTrustStore(),
                  vehiclePreferences: MemoryVehiclePreferences(),
                  appearance: appearance,
                  now: () => cNow,
                  calendar: () async => CalendarContext('Asia/Shanghai'),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('统计').last);
            await tester.pumpAndSettle();
            Future<void> save(String camera) async {
              final path = '$output/$name-$camera.png';
              await saveRenderPng(tester, find.byKey(boundary), path);
              files.add(path);
            }

            await save('top');
            if (scenario == 'normal' && size.width == 360 && scale == 1) {
              final first = tester.getRect(
                find.byKey(const ValueKey('statistics-topic-节奏')),
              );
              final second = tester.getRect(
                find.byKey(const ValueKey('statistics-topic-能耗')),
              );
              final bottom = tester.getTopLeft(find.byType(MileafNavBar)).dy;
              expect(first.bottom, lessThanOrEqualTo(bottom));
              expect(second.bottom, lessThanOrEqualTo(bottom));
              measurements.add({
                'name': name,
                'firstRowBottom': first.bottom,
                'secondCellBottom': second.bottom,
                'bodyBottom': bottom,
              });
            }
            final list = find.byType(Scrollable).last;
            var step = 0;
            while (tester.state<ScrollableState>(list).position.extentAfter >
                    0 &&
                step < 40) {
              await tester.drag(list, Offset(0, -size.height * .7));
              await tester.pumpAndSettle();
              await save('scroll${++step}');
            }
            expect(tester.state<ScrollableState>(list).position.extentAfter, 0);
            if (scenario == 'normal' && scale == 2 && size.width == 768) {
              await tester.drag(list, const Offset(0, 10000));
              await tester.pumpAndSettle();
              await tester.scrollUntilVisible(
                find.widgetWithText(TextButton, '全部指标').hitTestable(),
                200,
                scrollable: list,
              );
              await tester.tap(find.widgetWithText(TextButton, '全部指标'));
              await tester.pumpAndSettle();
              expect(
                tester.getSize(find.byType(ListView).last).width,
                lessThanOrEqualTo(560),
              );
              await save('all-metrics');
              await tester.tap(find.text('原始统计指标'));
              await tester.pumpAndSettle();
              expect(
                tester.getSize(find.byType(ListView).last).width,
                lessThanOrEqualTo(560),
              );
              await save('raw-metrics');
              await tester.tap(find.byType(BackButton));
              await tester.pumpAndSettle();
            }
            if (scenario == 'normal' &&
                scale == 2 &&
                (size.width == 320 || size.width == 768)) {
              await tester.drag(list, const Offset(0, 10000));
              await tester.pumpAndSettle();
              const longTopic = ValueKey('statistics-topic-长期');
              await tester.scrollUntilVisible(
                find.byKey(longTopic),
                120,
                scrollable: list,
              );
              await Scrollable.ensureVisible(
                tester.element(find.byKey(longTopic)),
                alignment: .5,
              );
              await tester.pumpAndSettle();
              final topicRect = tester.getRect(find.byKey(longTopic));
              final chromeTop = tester
                  .getBottomLeft(find.byType(MileafTopBar))
                  .dy;
              final chromeBottom = tester
                  .getTopLeft(find.byType(MileafNavBar))
                  .dy;
              final exposedY = topicRect.center.dy.clamp(
                chromeTop + MileafSpace.s8,
                chromeBottom - MileafSpace.s8,
              );
              expect(
                exposedY,
                inInclusiveRange(topicRect.top, topicRect.bottom),
              );
              await tester.tapAt(Offset(topicRect.center.dx, exposedY));
              await tester.pumpAndSettle();
              await save('long');
              expect(find.text('展开长期续航'), findsNothing);
              expect(find.text('展开停放观察'), findsNothing);
              expect(
                tester.getSize(find.byType(SingleChildScrollView).first).width,
                lessThanOrEqualTo(560),
              );
            }
          }
        }
      }
    }
    await tester.runAsync(() async {
      await File('$output/u08-manifest.json').writeAsString(
        const JsonEncoder.withIndent('  ')
            .convert({'files': files, 'measurements': measurements}),
      );
    });
  }, skip: output.isEmpty);
}

class _Appearance implements AppearancePreferenceStore {
  _Appearance(this.value);
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? next) async => value = next;
}
