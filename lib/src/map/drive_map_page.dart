import 'package:flutter/material.dart';

import '../design/components/page_bar.dart';
import '../design/layout.dart';
import '../design/tokens.dart';

import 'map_consent.dart';
import 'map_panel.dart';
import 'map_platform.dart';
import 'map_scene.dart';

class DriveMapPage extends StatelessWidget {
  const DriveMapPage({
    super.key,
    required this.scene,
    required this.consent,
    this.platform,
    this.summaryFooter,
  });
  final MapScene scene;
  final MapConsentController consent;
  final MapPlatform? platform;

  /// S12.4 底部摘要浮层：行程详情页按自己的域色与口径把里程、时长、起终点
  /// 组装成不透明内容面；地图页只负责贴底定位与安全区，不解读数据。
  final Widget Function(BuildContext context)? summaryFooter;

  @override
  Widget build(BuildContext context) {
    final footer = summaryFooter;
    return Scaffold(
      appBar: mileafPageBar(context, title: const Text('行程地图')),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            children: [
              Expanded(
                child: MapPanel(
                  scene: scene,
                  consent: consent,
                  platform: platform,
                  height: double.infinity,
                  borderRadius: BorderRadius.zero,
                  interactive: true,
                  showControls: true,
                ),
              ),
              if (footer != null)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * .65,
                  ),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: MileafLayout.pageInset(context),
                      vertical: MileafSpace.s16,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: MileafBreakpoints.maxContent,
                      ),
                      child: footer(context),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
