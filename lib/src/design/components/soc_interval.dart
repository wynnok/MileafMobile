import 'package:flutter/material.dart';

import '../layout.dart';
import '../semantic.dart';
import '../tokens.dart';
import '../typography.dart';

/// 0–100 % track with the driven segment drawn on top (Spec §9.4).
///
/// The bar is always the full 0–100 scale, so a 68→76 % trip is a short segment
/// near the end — never a 0→76 % progress bar. Unknown bounds draw no segment
/// and print `—`; a real 0 % stays a real 0.
class SocIntervalBar extends StatelessWidget {
  const SocIntervalBar({
    super.key,
    required this.start,
    required this.end,
    this.compact = false,
    this.beginLabel = '出发',
    this.endLabel = '到达',
    this.hue,
  });

  /// 出发电量 (start of the trip/charge) in percent.
  final num? start;

  /// 到达电量 (end of the trip/charge) in percent.
  final num? end;

  /// The containing record supplies vertical padding in compact mode.
  final bool compact;

  /// 端点标签：行程侧保持 2026-11-01 用户裁定的「出发/到达」；充电记录行按
  /// apple-polish 对照表传「开始/结束」（AP10 提案，D-AP10-03）。
  final String beginLabel;
  final String endLabel;

  /// 普通面以 graphic 绘制区间，文字使用 strong。
  final MileafHue? hue;

  static const double _trackHeight = MileafSpace.socBarHeight;

  /// The pair reads 「出发 76% / 到达 68%」 — journey order, `%` glued to the
  /// number so a label never wraps mid-value. (2026-11-01 用户裁定以此顺序为准，
  /// 覆盖 Spec §9.4 原句的「到达 / 出发」。)
  String _value(num? level) =>
      level == null ? '—' : '${level.toStringAsFixed(0)}%';

  String _spoken(num? level) =>
      level == null ? '未知' : '${level.toStringAsFixed(0)} %';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final start = this.start;
    final end = this.end;
    final known = start != null && end != null;
    final low = known ? (start < end ? start : end) : 0;
    final high = known ? (start < end ? end : start) : 0;
    final large = MileafLayout.largeText(context);
    final labelStyle = (large ? type.body : type.footnote).copyWith(
      color: colors.textMuted,
    );
    final startValueStyle = (large ? type.body : type.footnote).copyWith(
      color: colors.text,
      fontWeight: MileafType.weightSemiBold,
    );
    final endValueStyle = (large ? type.body : type.footnote).copyWith(
      color: hue?.strong(colors) ?? colors.accentStrong,
      fontWeight: MileafType.weightSemiBold,
    );
    Widget endpoint(String label, num? level, TextStyle valueStyle) =>
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '$label ', style: labelStyle),
              TextSpan(text: _value(level), style: valueStyle),
            ],
          ),
          maxLines: 1,
        );
    return Semantics(
      container: true,
      excludeSemantics: true,
      label:
          '电量区间，$beginLabel ${_spoken(start)}，$endLabel ${_spoken(end)}，尺度 0 至 100%',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Prism §5.6：端点读数在区间条上方，起点中性、终点取业务色。
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: MileafSpace.s8,
            children: [
              endpoint(beginLabel, start, startValueStyle),
              endpoint(endLabel, end, endValueStyle),
            ],
          ),
          const SizedBox(height: MileafSpace.s8),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return Container(
                height: _trackHeight,
                margin: EdgeInsets.symmetric(
                  vertical: compact ? 0 : MileafSpace.s8,
                ),
                decoration: BoxDecoration(
                  color: colors.segmentTrack,
                  borderRadius: MileafRadius.fullAll,
                ),
                child: known
                    ? Stack(
                        children: [
                          Positioned(
                            left: width * (low / 100).clamp(0, 1),
                            width:
                                width *
                                ((high / 100).clamp(0, 1) -
                                    (low / 100).clamp(0, 1)),
                            top: 0,
                            bottom: 0,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: hue?.solid(colors) ?? colors.accent,
                                borderRadius: MileafRadius.fullAll,
                              ),
                            ),
                          ),
                        ],
                      )
                    : null,
              );
            },
          ),
        ],
      ),
    );
  }
}
