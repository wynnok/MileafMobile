import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'battery_history_page_test.dart'
    show BatteryServer, moment, pumpBatteryHistory;
import 'support/render_fonts.dart';
import 'support/render_png.dart';
import 'support/s08_server.dart'
    show S08Server, pumpFirmwareHistory, pumpVehicleDetail;

const output = String.fromEnvironment('MILEAF_RENDER_OUTPUT');
const fontPath = String.fromEnvironment('MILEAF_RENDER_FONT');

/// P16：车况 / 电量历史 / 固件履历的真实 Flutter 渲染。
///
/// 这三页都依赖 workspace 与只读站点夹具，直接复用 S08 与电量历史测试里的
/// 泵入口，避免在渲染里另造一套数据，保证页面走真实数据路径。
void main() {
  setUpAll(() async {
    if (output.isEmpty) return;
    await loadRenderFonts(cjkFontPath: fontPath);
  });

  Future<void> shot(
    WidgetTester tester,
    String folder,
    String name,
    Brightness brightness,
    Future<void> Function(WidgetTester, Brightness, GlobalKey) pump,
  ) async {
    final boundary = GlobalKey();
    await pump(tester, brightness, boundary);
    await saveRenderPng(
      tester,
      find.byKey(boundary),
      '$output/$folder/$name-${brightness.name}.png',
    );
  }

  final serverNow = DateTime.utc(2026, 12, 1, 13);
  for (final brightness in Brightness.values) {
    testWidgets(
      '车况详情${brightness.name}',
      (tester) => shot(
        tester,
        'vehicle',
        '车况详情',
        brightness,
        (t, b, key) => pumpVehicleDetail(
          t,
          S08Server(serverNow),
          brightness: b,
          boundary: key,
        ),
      ),
      skip: output.isEmpty,
    );
    testWidgets(
      '电量历史${brightness.name}',
      (tester) => shot(
        tester,
        'vehicle',
        '电量历史',
        brightness,
        (t, b, key) => pumpBatteryHistory(
          t,
          BatteryServer(moment),
          brightness: b,
          boundary: key,
        ),
      ),
      skip: output.isEmpty,
    );
    testWidgets(
      '固件履历${brightness.name}',
      (tester) => shot(
        tester,
        'vehicle',
        '固件履历',
        brightness,
        (t, b, key) => pumpFirmwareHistory(
          t,
          S08Server(serverNow),
          brightness: b,
          boundary: key,
        ),
      ),
      skip: output.isEmpty,
    );
  }
}
