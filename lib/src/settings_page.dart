import 'package:flutter/material.dart';

import 'appearance.dart';
import 'appearance_sheet.dart';
import 'connection_management.dart';
import 'currency.dart';
import 'design/components/components.dart';
import 'design/icons.dart';
import 'design/layout.dart';
import 'design/semantic.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'map/map_consent.dart';
import 'map/map_key.dart';
import 'map/map_panel.dart';
import 'map/map_platform.dart';
import 'map/map_privacy_page.dart';
import 'session.dart';

/// 设置首页（Prism S15.4）。
///
/// 中性画布 + 分组内容面；无 hero、无数据色。两类分组：「使用偏好」与
/// 「当前站点」。行本身沿用 [MileafGroupCard] 的不透明卡面，行内保留
/// 72pt 触控高度、彩色分类图标底座（[MileafIconBadge]）、右侧当前值与
/// 行尾 Chevron。图标底座色按语义分配：地图=journey、外观=rhythm(plum)、
/// 站点连接=energy(mint)、币种=cost(coral)、服务信息=dwell(mutedPlum)。
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.session,
    required this.currency,
    required this.onServiceInformation,
    this.appearance,
    this.mapConsent,
    this.mapPlatform,
  });

  final SessionController session;
  final CurrencySettings currency;
  final VoidCallback onServiceInformation;
  final AppearanceController? appearance;
  final MapConsentController? mapConsent;
  final MapPlatform? mapPlatform;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  SiteSession? _owner;
  bool _connectionOpen = false;

  @override
  void initState() {
    super.initState();
    _owner = widget.session.current;
    widget.session.addListener(_sessionChanged);
  }

  @override
  void dispose() {
    widget.session.removeListener(_sessionChanged);
    super.dispose();
  }

  void _sessionChanged() {
    if (_connectionOpen || _owner == null || !mounted) return;
    if (widget.session.isCurrent(_owner!)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  Future<void> _openConnection() async {
    _connectionOpen = true;
    await openConnectionManagement(context, widget.session);
    if (!mounted) return;
    _connectionOpen = false;
    _sessionChanged();
  }

  void _openMap() {
    final consent = widget.mapConsent;
    if (consent == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MapPrivacyPage(
          consent: consent,
          providerName:
              (widget.mapPlatform ?? defaultMapPlatform()).providerName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appearance = widget.appearance;
    final mapConsent = widget.mapConsent;
    final stacked = MileafLayout.largeText(context);
    final groupTitle = context.type.footnote.copyWith(
      fontWeight: MileafType.weightSemiBold,
    );
    return Scaffold(
      appBar: mileafPageBar(context, title: const Text('设置')),
      body: SafeArea(
        child: MileafContent(
          child: ListView(
            padding: MileafLayout.pagePadding(
              context,
              top: MileafSpace.s16,
              bottom: MileafSpace.s32,
            ),
            children: [
              MileafGroupHeader(
                title: '使用偏好',
                inset: MileafSpace.cardPad,
                titleStyle: groupTitle,
              ),
              const SizedBox(height: MileafSpace.s8),
              MileafGroupCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (mapConsent != null)
                      _SettingsRow(
                        icon: MileafIconName.mapPin,
                        hue: MileafHue.sky,
                        title: '地图',
                        value: MapKeyScope.maybeOf(context)?.status ?? '未配置',
                        stacked: stacked,
                        bottomLine: appearance != null,
                        onTap: _openMap,
                      ),
                    if (appearance != null)
                      ListenableBuilder(
                        listenable: appearance,
                        builder: (context, _) => _SettingsRow(
                          icon: MileafIconName.moon,
                          hue: MileafHue.plum,
                          title: '外观',
                          value: appearance.mode.label,
                          stacked: stacked,
                          onTap: () => showAppearanceSheet(context, appearance),
                        ),
                      ),
                  ],
                ),
              ),
              if (mapConsent != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: MileafSpace.cardPad,
                    top: MileafSpace.s8,
                  ),
                  child: Text(
                    '未配置地图时显示路线示意。',
                    style: context.type.footnote.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ),
              const SizedBox(height: MileafSpace.s24),
              MileafGroupHeader(
                title: '当前站点',
                inset: MileafSpace.cardPad,
                titleStyle: groupTitle,
              ),
              const SizedBox(height: MileafSpace.s8),
              MileafGroupCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _SettingsRow(
                      icon: MileafIconName.mapPin,
                      hue: MileafHue.mint,
                      title: '站点连接',
                      value: _host(widget.currency.site),
                      stacked: stacked,
                      bottomLine: true,
                      onTap: _openConnection,
                    ),
                    ListenableBuilder(
                      listenable: widget.currency,
                      builder: (context, _) => _SettingsRow(
                        icon: MileafIconName.wallet,
                        hue: MileafHue.coral,
                        title: '币种',
                        value: widget.currency.code ?? '未设置',
                        stacked: stacked,
                        bottomLine: true,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                CurrencyPage(settings: widget.currency),
                          ),
                        ),
                      ),
                    ),
                    _SettingsRow(
                      icon: MileafIconName.info,
                      hue: MileafHue.mutedPlum,
                      title: '服务信息',
                      stacked: stacked,
                      onTap: widget.onServiceInformation,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: MileafSpace.s24),
            ],
          ),
        ),
      ),
    );
  }

  String _host(String site) {
    final host = Uri.tryParse(site)?.host ?? '';
    return host.isEmpty ? site : host;
  }
}

/// P11（Prism S15.4）：设置行 = 72 高 + 32 图标底座 + 17 标题 + 13 右值 + Chevron。
///
/// 设计系统的 [MileafGroupRow] 没有 32 图标底座槽位，且行高为 52/64；
/// 这里在页面内实现同样结构的行，保留 [MileafGroupCard] 的卡面与发丝线分隔，
/// 并沿用 InkWell 的 focus/Enter 激活能力（U10 断言焦点返回原入口）。
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.hue,
    required this.title,
    required this.stacked,
    this.value,
    this.bottomLine = false,
    this.onTap,
  });

  final MileafIconName icon;
  final MileafHue hue;
  final String title;
  final String? value;
  final bool stacked;
  final bool bottomLine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final valueText = value;
    // 语义标签沿用标题（避免为每个设置项重复一条中文字面量）。
    final label = valueText == null ? title : '$title，$valueText';
    // 尾部值最宽占屏宽 45%，超长（如完整站点域名）单行省略，避免行内溢出。
    final trailing = valueText == null || stacked
        ? null
        : ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.45,
            ),
            child: Text(
              valueText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: type.footnote.copyWith(color: colors.textMuted),
            ),
          );
    return Semantics(
      container: true,
      button: onTap != null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        animationDuration: Duration.zero,
        child: InkWell(
          onTap: onTap,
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
                      MileafIconBadge(icon, hue: hue),
                      const SizedBox(width: MileafSpace.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(title, style: type.body),
                            if (stacked && valueText != null)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  top: MileafSpace.inline2,
                                ),
                                child: Text(
                                  valueText,
                                  style: type.footnote.copyWith(
                                    color: colors.textMuted,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (trailing != null) ...[
                        const SizedBox(width: MileafSpace.s8),
                        trailing,
                      ],
                      const SizedBox(width: MileafSpace.s4),
                      MileafIcon(
                        MileafIconName.chevron,
                        size: MileafType.controlSize,
                        stroke: MileafIconMetrics.controlStroke,
                        color: colors.textMuted,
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
