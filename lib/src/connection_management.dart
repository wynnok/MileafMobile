import 'package:flutter/material.dart';

import 'api.dart';
import 'design/components/components.dart';
import 'design/components/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'session.dart';

/// Business shells reuse this entry point; route owns candidate-only state.
Future<void> openConnectionManagement(
  BuildContext context,
  SessionController session,
) => Navigator.of(context).push<void>(
  MaterialPageRoute(builder: (_) => ConnectionManagementPage(session: session)),
);

/// 站点连接（Prism S15.5）：中性画布 + 两个分组面。
///
/// 「当前连接」展示站点地址与两个动作（更换连接、
/// 重新登录，均为 72 高的中性图标动作行）；「本机访问」承载
/// 退出说明与危险动作。退出用 [MileafGroupRow.destructive]（标题 colors.error），
/// 与普通项分区，不把费用橙当错误色。
class ConnectionManagementPage extends StatefulWidget {
  const ConnectionManagementPage({super.key, required this.session});
  final SessionController session;
  @override
  State<ConnectionManagementPage> createState() =>
      _ConnectionManagementPageState();
}

class _ConnectionManagementPageState extends State<ConnectionManagementPage> {
  late final _address = TextEditingController(
    text: widget.session.site!.uri.toString(),
  );
  final _password = TextEditingController();
  bool _busy = false;
  bool _editing = false;
  bool _trust = false;
  String? _message;

  @override
  void dispose() {
    _address.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _replace() async {
    final password = _password.text;
    _password.clear();
    if (password.isEmpty) {
      setState(() => _message = '请输入站点访问口令');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    String? failure;
    try {
      final address = SiteAddress.parse(_address.text);
      if (address.uri.scheme == 'http' && _trust) {
        await widget.session.api.trustStore.setTrusted(address, true);
      }
      failure = await widget.session.replaceConnection(address, password);
    } on FormatException catch (error) {
      failure = error.message;
    } on Exception {
      failure = '无法保存站点授权，请检查设备存储后重试';
    }
    if (!mounted) return;
    if (failure == null) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    setState(() {
      _busy = false;
      _message = failure;
    });
  }

  Future<void> _logout() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final failure = await widget.session.logout();
    if (!mounted) return;
    if (failure == null) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    setState(() {
      _busy = false;
      _message = failure;
    });
  }

  void _edit() {
    _password.clear();
    setState(() {
      _address.text = widget.session.site!.uri.toString();
      _trust = false;
      _message = null;
      _editing = true;
    });
  }

  void _cancelEdit() {
    FocusScope.of(context).unfocus();
    _password.clear();
    setState(() {
      _address.text = widget.session.site!.uri.toString();
      _trust = false;
      _message = null;
      _editing = false;
    });
  }

  bool _isHttp(String input) {
    try {
      return SiteAddress.parse(input).uri.scheme == 'http';
    } on FormatException {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: mileafPageBar(context, title: const Text('站点连接')),
    body: SafeArea(
      child: MileafContent(
        child: SingleChildScrollView(
          padding: MileafLayout.pagePadding(
            context,
            top: MileafSpace.s16,
            bottom: MileafSpace.s32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // R24/MG05b：分组标题对齐卡内边距（页面边距 + 16）。
              const MileafGroupHeader(
                title: '当前连接',
                inset: MileafSpace.cardPad,
              ),
              const SizedBox(height: MileafSpace.s8),
              MileafGroupCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(MileafSpace.s16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.session.site!.uri.toString(),
                            style: context.type.body,
                          ),
                          const SizedBox(height: MileafSpace.s4),
                          Text(
                            '车辆与用车记录来自此站点。',
                            style: context.type.footnote.copyWith(
                              color: context.colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!_editing) ...[
                      const Divider(
                        height: MileafStroke.painted,
                        thickness: MileafStroke.painted,
                        indent: MileafSpace.cardPad,
                      ),
                      _ActionRow(
                        icon: MileafIconName.mapPin,
                        title: '更换连接',
                        meta: '连接另一个 Mileaf 站点',
                        enabled: !_busy,
                        bottomLine: true,
                        onTap: _edit,
                      ),
                      _ActionRow(
                        icon: MileafIconName.refresh,
                        title: '重新登录当前站点',
                        meta: '使用站点口令更新本机访问',
                        enabled: !_busy,
                        onTap: _edit,
                      ),
                    ] else
                      ..._editForm(context),
                  ],
                ),
              ),
              if (_editing && _message != null) ...[
                const SizedBox(height: MileafSpace.s8),
                _feedback(context),
              ],
              const SizedBox(height: MileafSpace.section),
              const MileafGroupHeader(
                title: '本机访问',
                inset: MileafSpace.cardPad,
              ),
              const SizedBox(height: MileafSpace.s8),
              MileafGroupCard(
                clip: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(MileafSpace.s16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // CP12 冻结文案：退出此设备说明逐字保留。
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '退出后清除本机访问授权，保留站点地址以便重新连接。其他设备的登录状态不受影响。',
                              style: context.type.body.copyWith(
                                color: context.colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // 危险动作与普通项分区：标题走 colors.error（Prism 语义色），
                    // 不使用费用橙。
                    MileafGroupRow(
                      title: '退出此设备',
                      destructive: true,
                      topLine: true,
                      enabled: !_busy,
                      onTap: _busy ? null : _logout,
                    ),
                  ],
                ),
              ),
              if (!_editing && _message != null) ...[
                const SizedBox(height: MileafSpace.s8),
                _feedback(context),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  /// 编辑态替换「更换连接 / 重新登录当前站点」两个动作行；替换说明为
  /// CP12 冻结文案，只调整排版。
  List<Widget> _editForm(BuildContext context) {
    final reduceMotion = MileafLayout.reduceMotion(context);
    return [
      const Divider(
        height: MileafStroke.painted,
        thickness: MileafStroke.painted,
        indent: MileafSpace.cardPad,
      ),
      Padding(
        padding: const EdgeInsets.all(MileafSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '验证新连接和车辆成功后才替换；失败时保留当前连接。',
                style: context.type.body.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: MileafSpace.s16),
            TextFormField(
              controller: _address,
              enabled: !_busy,
              style: context.inputStyle,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: const InputDecoration(labelText: '服务根地址'),
              onChanged: (_) => setState(() => _trust = false),
            ),
            const SizedBox(height: MileafSpace.s16),
            TextFormField(
              controller: _password,
              enabled: !_busy,
              style: context.inputStyle,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: '站点访问口令'),
            ),
            if (_isHttp(_address.text)) ...[
              const SizedBox(height: MileafSpace.s12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _trust,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _trust = value ?? false),
                title: Text(
                  // CP12 冻结文案：HTTP 信任确认逐字保留。
                  '此确切站点使用可信私网或 VPN；HTTP 会明文传输凭据',
                  style: context.type.body,
                ),
              ),
            ],
            if (_busy && reduceMotion) ...[
              const SizedBox(height: MileafSpace.s16),
              const MileafProgressLine(),
            ],
            const SizedBox(height: MileafSpace.s16),
            // R27：主按钮胶囊；处理中保留文字并在尾部加活动指示器。
            MileafButton(
              label: '验证并替换连接',
              icon: MileafIconName.check,
              expand: true,
              loading: _busy && !reduceMotion,
              onPressed: _busy ? null : _replace,
            ),
            const SizedBox(height: MileafSpace.s4),
            Align(
              alignment: Alignment.centerLeft,
              child: MileafButton(
                label: '取消编辑',
                kind: MileafButtonKind.ghost,
                onPressed: _busy ? null : _cancelEdit,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  /// MG09 三要素：现状句（含原因）由横幅承载；下一步动作是本页
  /// 「验证并替换连接 / 退出此设备」既有按钮，不另设内嵌动作。
  /// 取色走受限四档 tone（MG02，页面不再直接指定 error 色）。
  Widget _feedback(BuildContext context) =>
      InlineBanner(message: _message!, tone: BannerTone.error);
}

/// P11（Prism S15.5/S08.6）：站点连接动作行 = 72 高 + 32 图标槽 + 17 标题
/// + 13 副标题 + 行尾 Chevron。
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.meta,
    required this.enabled,
    required this.onTap,
    this.bottomLine = false,
  });

  final MileafIconName icon;
  final String title;
  final String meta;
  final bool enabled;
  final VoidCallback? onTap;
  final bool bottomLine;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final titleColor = enabled ? colors.text : colors.textFaint;
    final metaColor = enabled ? colors.textMuted : colors.textFaint;

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: '$title，$meta',
      onTap: enabled ? onTap : null,
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        animationDuration: Duration.zero,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: MileafSpace.cardPad,
                  end: MileafSpace.cardPad,
                  top: MileafSpace.s12,
                  bottom: MileafSpace.s12,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: MileafSpace.rowMin - 2 * MileafSpace.s12,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: MileafSpace.iconBase,
                        child: Center(
                          child: MileafIcon(
                            icon,
                            size: MileafIconMetrics.badge,
                            color: metaColor,
                            stroke: MileafIconMetrics.controlStroke,
                          ),
                        ),
                      ),
                      const SizedBox(width: MileafSpace.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              title,
                              style: type.body.copyWith(color: titleColor),
                            ),
                            const SizedBox(height: MileafSpace.inline2),
                            Text(
                              meta,
                              style: type.footnote.copyWith(color: metaColor),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: MileafSpace.s8),
                      MileafIcon(
                        MileafIconName.chevron,
                        size: MileafIconMetrics.inline,
                        color: metaColor,
                        stroke: MileafIconMetrics.controlStroke,
                      ),
                    ],
                  ),
                ),
              ),
              if (bottomLine)
                PositionedDirectional(
                  start:
                      MileafSpace.cardPad +
                      MileafSpace.iconBase +
                      MileafSpace.s12,
                  end: 0,
                  bottom: 0,
                  child: Container(
                    height: MileafStroke.painted,
                    color: colors.line,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
