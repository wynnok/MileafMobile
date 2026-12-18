import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 同行的 13/18 与 17/24 要对齐字形基线，各自行框顶边不同。
void expectTextBaseline(WidgetTester tester, String first, String second) {
  double baseline(String text) {
    final finder = find.text(text);
    final box = tester.renderObject<RenderBox>(finder);
    final dy = box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!;
    return tester.getTopLeft(finder).dy + dy;
  }

  expect(baseline(first), closeTo(baseline(second), .01));
}
