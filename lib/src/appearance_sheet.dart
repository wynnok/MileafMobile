import 'package:flutter/material.dart';

import 'appearance.dart';
import 'design/components/components.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';

Future<void> showAppearanceSheet(
  BuildContext context,
  AppearanceController controller,
) => showMileafSheet<void>(
  context: context,
  title: _title,
  // P12/R28：外观是短内容选择类弹层，用浮动样式。
  style: MileafSheetStyle.floating,
  builder: (_) => _AppearanceSheet(controller: controller),
);

const _title = '外观';

class _AppearanceSheet extends StatefulWidget {
  const _AppearanceSheet({required this.controller});
  final AppearanceController controller;
  @override
  State<_AppearanceSheet> createState() => _AppearanceSheetState();
}

class _AppearanceSheetState extends State<_AppearanceSheet> {
  String? error;
  bool _saving = false;

  Future<void> select(MileafAppearance mode) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      error = null;
    });
    try {
      await widget.controller.select(mode);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => error = '外观偏好保存失败，请重试');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // P12 对照表：分组脚注，去掉「默认跟随系统」导语；P11 起脚注用中性
          // textMuted，选择行仍是设计系统的 MileafSelectionList（S15.4）。
          Text(
            '切换后立即生效，只保存在这台设备上。',
            style: type.footnote.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: MileafSpace.s12),
          MileafSelectionList<MileafAppearance>(
            showDividers: true,
            options: [
              for (final mode in MileafAppearance.values)
                MileafSelectionOption(
                  value: mode,
                  label: mode.label,
                  enabled: !_saving,
                ),
            ],
            value: widget.controller.mode,
            onChanged: select,
            semanticLabel: _title,
          ),
          if (_saving) ...[
            const SizedBox(height: MileafSpace.s8),
            const MileafProgressLine(),
          ],
          if (error != null) ...[
            const SizedBox(height: MileafSpace.s8),
            InlineBanner(message: error!, tone: BannerTone.error),
          ],
        ],
      ),
    );
  }
}
