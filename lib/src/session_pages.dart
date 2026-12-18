import 'package:flutter/material.dart';

import 'design/brand_mark.dart';
import 'design/components/components.dart';
import 'design/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'copy/messages.dart' as messages;
import 'session.dart';
import 'setup_page.dart';
import 'connection_page.dart';

/// P13/S15.6：任务标题常量只供页栏使用（二级页正文不重复标题）。
/// S15.6：登录与会话页——品牌区 + 口令表单卡 + 卡内错误横幅。
const _loginTitle = '登录行笺';
const _vehicleTitle = '站点车辆';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.session});
  final SessionController session;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _password = TextEditingController();
  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _login() {
    final value = _password.text;
    _password.clear();
    if (value.isNotEmpty) widget.session.login(value);
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final reduceMotion = MileafLayout.reduceMotion(context);
    return Scaffold(
      appBar: mileafPageBar(context, title: const Text(_loginTitle)),
      body: SafeArea(
        child: MileafContent(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: MileafLayout.pagePadding(context, top: MileafSpace.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: MileafWordmark(markSize: 36),
                ),
                const SizedBox(height: MileafSpace.s20),
                // P13/S15.6：二级页标题由页栏 22/600 承担，正文不再重复
                // 同一文案；品牌区到此为止，下面直接是本页任务（站点 + 口令）。
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    session.site!.uri.toString(),
                    style: context.type.subheadline.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: MileafSpace.s4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: MileafButton(
                    label: '编辑服务地址',
                    kind: MileafButtonKind.ghost,
                    onPressed: session.loading
                        ? null
                        : () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (routeContext) => ConnectionPage(
                                api: session.api,
                                initialAddress: session.site!.uri.toString(),
                                onConnected: (address) {
                                  session.useSite(address);
                                  Navigator.of(routeContext).pop();
                                },
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: MileafSpace.s24),
                // S15.6：口令表单进模块卡（surface 不透明面、圆角 22）。
                MileafModuleCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _password,
                        style: context.inputStyle,
                        obscureText: true,
                        enableSuggestions: false,
                        autocorrect: false,
                        enabled: !session.loading,
                        decoration: const InputDecoration(labelText: '站点访问口令'),
                        onFieldSubmitted: (_) {
                          if (session.canLogin) _login();
                        },
                      ),
                      if (session.message != null) ...[
                        const SizedBox(height: MileafSpace.s16),
                        // MG09 三要素：现状句（含原因）由横幅承载，下一步动作是
                        // 卡内「登录」按钮；取色走受限四档 tone（MG02）。
                        InlineBanner(
                          message: session.message!,
                          tone: BannerTone.error,
                        ),
                      ],
                      if (session.loading && reduceMotion) ...[
                        const SizedBox(height: MileafSpace.s16),
                        const MileafProgressLine(),
                      ],
                      const SizedBox(height: MileafSpace.s24),
                      // R27：主按钮胶囊；处理中保留文字并在尾部加活动指示器。
                      MileafButton(
                        label: '登录',
                        icon: MileafIconName.check,
                        expand: true,
                        loading: session.loading && !reduceMotion,
                        onPressed: session.canLogin ? _login : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: MileafSpace.s8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: MileafButton(
                    label: '首次设置站点口令',
                    kind: MileafButtonKind.ghost,
                    onPressed: session.canLogin
                        ? () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => SetupPage(session: session),
                            ),
                          )
                        : null,
                  ),
                ),
                if (session.retryAfter != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '服务要求等待后再试；不会自动重试。',
                      style: context.type.footnote.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class VehiclePage extends StatelessWidget {
  const VehiclePage({
    super.key,
    required this.session,
    required this.onSettings,
  });
  final SessionController session;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: mileafPageBar(
        context,
        title: const Text(_vehicleTitle),
        actions: [
          MileafIconButton(
            tooltip: '设置',
            icon: MileafIconName.settings,
            onPressed: onSettings,
          ),
          MileafIconButton(
            tooltip: '刷新车辆',
            icon: MileafIconName.refresh,
            fill: MileafIconButtonFill.surface,
            onPressed: session.loading ? null : session.loadVehicles,
          ),
        ],
      ),
      body: SafeArea(
        child: MileafContent(
          child: ListView(
            padding: EdgeInsets.all(MileafLayout.pageInset(context)),
            children: [
              if (session.loading && session.vehicles.isEmpty)
                MileafModuleCard(
                  child: StateView(
                    kind: StateViewKind.loading,
                    compact: true,
                    title: messages.loadingMessage(_vehicleTitle),
                  ),
                )
              else ...[
                if (session.loading) ...[
                  const MileafProgressLine(),
                  const SizedBox(height: MileafSpace.s8),
                  Text(
                    messages.loadingMessage(_vehicleTitle),
                    style: context.type.footnote.copyWith(
                      color: context.colors.textMuted,
                    ),
                  ),
                ],
                if (session.message != null) ...[
                  // MG09：现状句（含原因）由横幅承载，下一步动作是重读车辆。
                  InlineBanner(
                    message: session.message!,
                    tone: BannerTone.error,
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: MileafButton(
                      label: '重试车辆读取',
                      // CL14：重试与刷新是同一动作，同一 refresh 字形（不换图标）。
                      icon: MileafActionIcon.retry,
                      kind: MileafButtonKind.ghost,
                      onPressed: session.loading ? null : session.loadVehicles,
                    ),
                  ),
                ],
                if (!session.loading &&
                    session.message == null &&
                    session.vehicles.isEmpty)
                  // R31：空态用模块内紧凑状态（图形 + 现状句），自然高度。
                  MileafModuleCard(
                    child: StateView(
                      kind: StateViewKind.empty,
                      compact: true,
                      icon: MileafIconName.car,
                      title: '此站点暂无车辆，请检查 TeslaMate 的车辆记录后刷新。',
                    ),
                  ),
                if (session.vehicles.isNotEmpty)
                  MileafGroupCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (index, vehicle) in session.vehicles.indexed)
                          MileafGroupRow(
                            // CL12/CL13：车辆行身份图标 car，与车辆弹层同一字形；
                            // 设置/连接保持中性（映射表 #9 不迁移七彩索引色）。
                            leading: MileafIconName.car,
                            title: vehicleName(vehicle),
                            // 名称缺失时标题回退已携带区分信息，副文置空避免重复。
                            meta: (vehicle.name?.trim().isNotEmpty ?? false)
                                ? vehicleDistinction(vehicle)
                                : null,
                            bottomLine: index != session.vehicles.length - 1,
                          ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
