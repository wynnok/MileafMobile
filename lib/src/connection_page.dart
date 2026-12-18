import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'api.dart';
import 'design/brand_mark.dart';
import 'design/components/components.dart';
import 'design/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';

class ConnectionPage extends StatefulWidget {
  const ConnectionPage({
    super.key,
    required this.api,
    this.onConnected,
    this.initialAddress,
  });
  final String? initialAddress;
  final MileafApi api;
  final void Function(SiteAddress)? onConnected;
  @override
  State<ConnectionPage> createState() => _ConnectionPageState();
}

/// P13：每页一个任务，标题常量同时供导航栏与正文 largeTitle 使用（文案一字不差）。
/// S15.5：显式初始化前的连接检查页——品牌区 + 表单卡 + 现状句/重试。
const _pageTitle = '连接你的站点';

class _ConnectionPageState extends State<ConnectionPage> {
  late final _address = TextEditingController(text: widget.initialAddress);
  final _form = GlobalKey<FormState>();
  SiteAddress? _healthySite;
  bool _loading = false;

  /// MG09：区分成功句（文字层强调色）与失败句（状态条 + 重试动作）。
  bool _messageIsSuccess = false;

  /// MG09：失败是否来自「检查连接」，来自检查的失败才有明确的重试动作。
  bool _checkFailed = false;
  bool _loadingTrust = false;
  bool _trusted = false;
  bool _savingTrust = false;

  Future<void> _loadTrust() async {
    _healthySite = null;
    final input = _address.text;
    final site = _site;
    setState(() {
      _trusted = false;
      _message = null;
      _loadingTrust = true;
    });
    bool trusted = false;
    String? failure;
    try {
      if (site?.uri.scheme == 'http') {
        trusted = await widget.api.trustStore.isTrusted(site!);
      }
    } on Exception {
      failure = '无法读取站点授权，请重新确认可信网络';
    }
    if (!mounted || input != _address.text) return;
    setState(() {
      _trusted = trusted;
      _loadingTrust = false;
      _message = failure;
      _messageIsSuccess = false;
      _checkFailed = false;
    });
  }

  Future<void> _setTrust(bool value) async {
    final site = _site!;
    setState(() {
      _loadingTrust = true;
      _savingTrust = true;
      _message = null;
    });
    try {
      await widget.api.trustStore.setTrusted(site, value);
      if (mounted) {
        setState(() {
          _trusted = value;
        });
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _trusted = false;
          _message = '无法保存站点授权，请重试';
          _messageIsSuccess = false;
          _checkFailed = false;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loadingTrust = false;
          _savingTrust = false;
        });
      }
    }
  }

  SiteAddress? get _site {
    try {
      return SiteAddress.parse(_address.text);
    } on FormatException {
      return null;
    }
  }

  String? _message;
  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _message = null;
    });
    String result;
    var failed = false;
    try {
      final version = await widget.api.health(SiteAddress.parse(_address.text));
      result = '服务正常，版本 $version';
      _healthySite = SiteAddress.parse(_address.text);
    } on ApiFailure catch (error) {
      failed = true;
      result = error.message;
    } on TimeoutException {
      failed = true;
      result = '请求超时，请检查网络后重试';
    } on HandshakeException {
      failed = true;
      result = '证书校验失败，请检查服务证书；不会忽略证书错误';
    } on FormatException {
      failed = true;
      result = '服务返回格式不兼容，请核对 Mileaf Server 版本';
    } on Exception {
      failed = true;
      result = '服务不可达，请检查地址与网络后重试。若连接局域网站点，请在系统设置中检查行笺的局域网权限，允许后回到此处重试；也可改用仍可访问的 HTTPS 地址。';
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _message = result;
      _messageIsSuccess = !failed;
      _checkFailed = failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    // S08.7/P13：根页（应用入口）用正文大标题充当页面标题，不再叠一条
    // 同名导航标题；作为推入页（登录页「编辑服务地址」）时才有页栏，此时
    // 标题由页栏 22/600 承担，避免同一文案在一屏里出现两次。
    final pushed = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final reduceMotion = MileafLayout.reduceMotion(context);
    return Scaffold(
      appBar: pushed
          ? mileafPageBar(context, title: const Text(_pageTitle))
          : null,
      body: SafeArea(
        child: MileafContent(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: MileafLayout.pagePadding(context, top: MileafSpace.s12),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: MileafWordmark(markSize: 36),
                  ),
                  const SizedBox(height: MileafSpace.s20),
                  // P13/S15.5：根页任务标题 largeTitle（34/600，S08.7 大标题页）；
                  // 推入页由页栏 22/600 承担标题，正文不再重复同一文案。
                  if (!pushed) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(_pageTitle, style: context.type.largeTitle),
                    ),
                    const SizedBox(height: MileafSpace.s8),
                  ],
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '输入自托管 Mileaf Server 的服务根地址，阅读 TeslaMate 记录。',
                      style: context.type.body.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: MileafSpace.s24),
                  // S15.5：表单进模块卡（surface 不透明面、0.5 描边、圆角 22）。
                  MileafModuleCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _address,
                          style: context.inputStyle,
                          enabled: !_loading && !_savingTrust,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            errorMaxLines: 4,
                            labelText: '服务根地址',
                            hintText: 'https://example.com/mileaf',
                          ),
                          validator: (value) {
                            try {
                              SiteAddress.parse(value ?? '');
                              return null;
                            } on FormatException catch (error) {
                              return error.message;
                            }
                          },
                          onChanged: (_) => _loadTrust(),
                          onFieldSubmitted: (_) {
                            if (!_loading && !_loadingTrust) _check();
                          },
                        ),
                        const SizedBox(height: MileafSpace.s12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            // 对照表标注需用户确认，本轮保留原文（CP12 邻接范围外）。
                            '推荐 HTTPS 安全连接。请保留端口和反向代理路径前缀。',
                            style: context.type.footnote.copyWith(
                              color: context.colors.textSecondary,
                            ),
                          ),
                        ),
                        if (_site?.uri.scheme == 'http') ...[
                          const SizedBox(height: MileafSpace.s16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              MileafIcon(
                                MileafIconName.info,
                                size: MileafIconMetrics.inline,
                                color: context.colors.warningGraphic,
                              ),
                              const SizedBox(width: MileafSpace.s8),
                              Expanded(
                                child: Text(
                                  // CP12 冻结文案：HTTP 信任确认逐字保留。
                                  'HTTP 会明文传输口令、token 和车辆数据。仅在你信任的私网或 VPN 使用；App 无法验证 VPN 或网络是否安全。',
                                  style: context.type.footnote.copyWith(
                                    color: context.colors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: const Text('我确认此站点使用可信网络'),
                            subtitle: Text(_site!.uri.toString()),
                            value: _trusted,
                            onChanged: _loading || _loadingTrust
                                ? null
                                : (value) => _setTrust(value ?? false),
                          ),
                        ],
                        if (_message != null && !_messageIsSuccess) ...[
                          const SizedBox(height: MileafSpace.s16),
                          // MG09 三要素：现状句（含原因）+ 重试动作，紧贴主按钮
                          // 上方，与登录/初始化页同构；取色走受限四档 tone
                          // （MG02，页面不再直接指定 error 色）。
                          InlineBanner(
                            message: _message!,
                            tone: BannerTone.error,
                            actionLabel: _checkFailed ? '重试' : null,
                            actionSemanticLabel: _checkFailed ? '重试检查连接' : null,
                            onAction: _checkFailed
                                ? (_loading || _loadingTrust ? null : _check)
                                : null,
                          ),
                        ],
                        if (_loading && reduceMotion) ...[
                          const SizedBox(height: MileafSpace.s16),
                          const MileafProgressLine(),
                        ],
                        const SizedBox(height: MileafSpace.s24),
                        // R27：主按钮胶囊；处理中保留文字并在尾部加活动指示器。
                        MileafButton(
                          label: '检查连接',
                          icon: MileafIconName.check,
                          expand: true,
                          loading: _loading && !reduceMotion,
                          onPressed: _loading || _loadingTrust ? null : _check,
                        ),
                      ],
                    ),
                  ),
                  if (_message != null && _messageIsSuccess) ...[
                    const SizedBox(height: MileafSpace.s12),
                    _CheckResult(message: _message!),
                  ],
                  if (_healthySite != null && widget.onConnected != null)
                    Padding(
                      padding: const EdgeInsets.only(top: MileafSpace.s8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: MileafButton(
                          label: '登录此站点',
                          kind: MileafButtonKind.ghost,
                          onPressed: () => widget.onConnected!(_healthySite!),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// MG09：检查成功的现状句——勾形图形 + 正文，句意逐字不变。
class _CheckResult extends StatelessWidget {
  const _CheckResult({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      liveRegion: true,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MileafIcon(
              MileafIconName.check,
              size: MileafIconMetrics.inline,
              color: colors.textMuted,
            ),
            const SizedBox(width: MileafSpace.s8),
            Flexible(child: Text(message, style: context.type.body)),
          ],
        ),
      ),
    );
  }
}
