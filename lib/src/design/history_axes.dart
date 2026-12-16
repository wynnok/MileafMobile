import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens.dart';

Size measureHistoryAxis(String text, TextStyle style, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final size = painter.size;
  painter.dispose();
  return size;
}

double historyAxisPad(
  List<String> labels,
  TextStyle style,
  TextScaler scaler,
) =>
    labels
        .map((text) => measureHistoryAxis(text, style, scaler).width)
        .reduce(math.max) +
    MileafSpace.s8;

void paintHistoryAxes(
  Canvas canvas,
  Rect plot,
  TextStyle axisStyle,
  TextScaler textScaler,
  Size axisSize,
  List<String> axisLabels,
  List<String> tickLabels, {
  double bandReserve = 0,
}) {
  void label(String text, Offset anchor, {double align = 0}) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: axisStyle),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();

    painter.paint(
      canvas,
      Offset(anchor.dx - painter.width * align, anchor.dy - painter.height / 2),
    );
    painter.dispose();
  }

  for (var index = 0; index < axisLabels.length; index++) {
    final fraction = index / (axisLabels.length - 1);
    final y = (plot.top + plot.height * fraction).clamp(
      plot.top + axisSize.height / 2,
      plot.bottom - axisSize.height / 2,
    );
    label(axisLabels[index], Offset(plot.right + MileafSpace.s4, y));
  }

  final tickSizes = [
    for (final text in tickLabels)
      measureHistoryAxis(text, axisStyle, textScaler),
  ];
  for (var index = 0; index < tickLabels.length; index++) {
    final align = switch (index) {
      0 => 0.0,
      2 => 1.0,
      _ => .5,
    };
    if (index == 2 &&
        tickSizes[0].width + tickSizes[2].width + MileafSpace.s4 > plot.width) {
      continue;
    }
    if (index == 1) {
      final center = plot.left + plot.width * index / 2;
      final half = tickSizes[1].width / 2;
      if (center - half < tickSizes[0].width + MileafSpace.s4 ||
          center + half > plot.right - tickSizes[2].width - MileafSpace.s4) {
        // 空间只够两端：中间刻度宁可不画，也不与首末刻度叠字。
        continue;
      }
    }
    label(
      tickLabels[index],
      Offset(
        plot.left + plot.width * index / 2,
        plot.bottom + bandReserve + axisSize.height / 2 + MileafSpace.s4,
      ),
      align: align,
    );
  }
}
