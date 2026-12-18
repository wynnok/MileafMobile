# Prism 全量 UI 重构实施记录

本页是 [ADR 0023](../adr/0023-prism-ui-system.md) 与 [Prism 规格](../specs/prism-ui-system.md)（S01–S18）、[实施票据](../specs/prism-ui-system-tickets.md)（PR-00…PR-19）的执行账本。规则：一个分包一行；只记**已发生的事实**；未确认的视觉结论写「待用户评审」，不写「已验收」。

- 起始 2026-12-16；同日收口轮覆盖 PR-01…PR-19；PR-07 文案守卫已闭环、PR-16 含 560/700 宽样张、PR-19 渲染图集已重出，剩余仅 PR-19 最终视觉效果待用户评审，见 §1 与 §9。
- 分包细节记录目录：[prism-ui-redesign/](./prism-ui-redesign/README.md)（命名与写作约定见该 README）。
- 渲染产物：`build/prism-implementation-renders/`（可整目录删，不入库）。
- 证据分级：【代码事实】= 已在工作区实现；【已确认决定】= 用户任务书授权或原型最终评审参数；【未确认建议】= 本轮推导、待评审。

---

## 1. 分包状态总表

| 票号 | 分包 | 状态 | 依据与证据 |
| --- | --- | --- | --- |
| PR-00 | 文档与索引 | 已完成 | ADR 0023、Spec S01–S18、Tickets PR-00…PR-19、本记录、8 份分包记录、三索引 + history + AGENTS 同步（2026-12-16 两轮） |
| PR-01 | 设计系统基础层 | 已完成 | tokens 全量 Prism（色板 / 间距 4..48 / card 22 / iconBase 11 / tag 8 / range44 / display36 / metricMd21 / largeTitle32 / control14 / barMaxWidth10 / barRadius4 / battery 92-7-25）；semantic 六域 hue 映射（journey sky、energy mint、efficiency teal、cost coral、climate sand、dwell mutedPlum）；module 普通卡改 colors.surface + 0.5 描边 + 极轻阴影；新增 icon_badge；chart 网格与圆角柱；chip 选中蓝字去玻璃边；MetricColumn/MetricStrip；period_header leading；pageBar/sheet 标题 title2；状态组件柔和底座；`test/design_tokens_test.dart` 23 例绿；`analyze --no-pub lib` 0 issues |
| PR-02 | 共用控件与表面收口 | 已完成 | MileafIconBadge(32/11/20)、MetricColumn+MetricStrip（三列 + 发丝线 + 大字纵向）、MileafPeriodHeader(leading:)、TimeSeriesChart.showHeading、StemChart.style/showHeading、StatusChip.hue、SocIntervalBar（轨道 hue.track / 满段圆角 / 高 8） |
| PR-03 | 概览 | 已完成 | 薄荷焦点卡（44 续航 + 92/7 电量环，环心百分比 + 电量 labelInside；底部电量历史入口 + 充电始于）；白色驾驶趋势卡（route 徽章 / 期间 / 36 里程 / 同期句 / 五段指标 / 晴空蓝细柱 / 单行读数 / 圆步进）；今日三项独立白卡；200% 大字读数列化 + 环心 FittedBox |
| PR-04 | 行程列表 | 已完成 | journey 焦点汇总卡 + 日期分组白卡记录行；大字时里程另起一行（`_distanceReading`）；[记录](prism-ui-redesign/PR-04-drives.md) |
| PR-05 | 行程详情与地图 | 已完成（一项待复核） | 地图卡高 240、五个按钮换 MileafButton、全屏地图圆角 0、sketch 用 token；底部摘要浮层见子代理回报、待复核；[记录](prism-ui-redesign/PR-05-drive-detail-map.md) |
| PR-06 | 充电列表 | 已完成 | 暖杏费用焦点卡、记录行（薄荷徽章 / AC-DC 胶囊 / SOC 区间条 / 三列）、每日充电图卡圆角柱 + `showHeading:false` + 「查看这一天的充电」；[记录](prism-ui-redesign/PR-06-07-charging.md) |
| PR-07 | 充电详情与缺费补录 | 已完成 | 页面已 Prism 化（暖杏焦点卡、缺费蓝链、legacy 分支与账目格、地点行、在充行）；文案守卫 `charging_detail` 69（基线 82）、`charging_cost` 40（基线 40），基线只降未升；[记录](prism-ui-redesign/PR-06-07-charging.md) |
| PR-08 | 统计总览 | 已完成 | 两段式一体化里程趋势卡（journey 上段 + 内容面下段）+ 2×2 专题入口；[记录](prism-ui-redesign/PR-08-09-statistics.md) |
| PR-09 | 统计专题 | 已完成 | 六个专题各自形态（紫热力 / 青温度分组 / coral 账目 / 中性续航 + 6/12 芯片 / 中性停放正负柱），刻意不复用同一模板；同记录 |
| PR-10 | 电量历史 | 已完成 | mint 焦点读数卡 + 系列胶囊 + 断点不连线曲线；[记录](prism-ui-redesign/PR-10-11-history-vehicle.md) |
| PR-11 | 车况与固件履历 | 已完成 | 车况 mint/sand 图标底座 + 三列 + 温度三列；固件履历记录；本轮渲染 6 张 |
| PR-12 | 设置 | 已完成 | 中性画布 + 两组 MileafGroupCard + 72 高行 + 32 分类底座（地图 sky / 外观 plum / 站点 mint / 币种 coral / 服务 mutedPlum）+ 右值 13 + 发丝线内缩；连接管理两卡 + destructive 退出；车辆弹层 72 行 + check；[记录](prism-ui-redesign/PR-12-13-settings-onboarding.md) |
| PR-13 | 连接·初始化·登录 | 已完成 | 连接根页 32/600 单标题 + 品牌字 + 表单卡 + 卡内错误横幅 + viewInsets 键盘避让；登录/初始化页栏 title2 单标题 + 卡内表单与错误 + 卡外 ghost；`apple_polish_ap13_test.dart` 断言按新结构更新 |
| PR-14 | 状态与空态统一 | 已完成 | StateView 整页空/错态加 80 柔和圆底座；加载/局部失败/过期/离线/分页语义保持；[记录](prism-ui-redesign/PR-14-18-system.md) |
| PR-15 | 可访问性与大字 | 已完成 | 大字列化、电量环环心 FittedBox、MetricStrip 纵向；触控命中不小于 44 |
| PR-16 | 响应式与宽屏 | 已完成 | 360/390 × 字号 1x/2x × 浅深 16 张；560/700 宽 `comparison/` 2 张（700 宽概览浅/深验证 560 内容列居中）；横屏与平板仍未验（外部 gate 不关闭） |
| PR-17 | 图表统一 | 已完成 | 柱 solid 色、选中空心描边点、虚线网格、圆角柱（S10） |
| PR-18 | 动效 | 已完成 | 沿用既有 `lib/src/design/motion.dart`，未新增曲线与时长 |
| PR-19 | 收口与验收 | 进行中 | 渲染图集已重出（字体、目录与张数见 §9 与 [记录](prism-ui-redesign/PR-19-renders.md)）；CL20/CL21/CL22 刻度已按 Prism 改写；最终视觉效果待用户评审 |

状态口径与 Tickets 表 1 一致；两处若不一致以本页为准并立即回改票据表。

---

## 2. 基线（2026-12-16 采集）

| 项 | 命令 | 结果 |
| --- | --- | --- |
| analyze（lib+test） | `tool/flutterw analyze --no-pub lib test` | 仅 1 条既有 info：`test/apple_polish_ap10_test.dart:342:48` `prefer_interpolation_to_compose_strings`；命令退出码 1（info 级，既有基线，不算新增） |
| analyze（lib 单目录） | `tool/flutterw analyze --no-pub lib` | `No issues found!` |
| 全量测试 | `tool/flutterw test` | 1537 通过 / 85 跳过 / 0 失败 |
| 渲染 | `tool/flutterw test test/chromatic_intensity_render_test.dart` | 4 个 case 全部通过，产物 32 张（2026-12-16 15:45、15:54 两次） |

基线文件（当时工作稿）：`.dsh-tmp/analyze-baseline.log`、`test-baseline.log`、`render.log`、`render-roots.log`、`analyze-lib.log`。`.dsh-tmp/` 不入库。

---

## 3. P01 设计系统：已完成项（【代码事实】）

### 3.1 色板与语义

- `lib/src/design/tokens.dart`：brand 由 `#0E7C7B` 改为 `#1D4ED8`；新增 `brandSeriesDark #55BCF5`、`brandForegroundDark #7BB8FF`、`brandOnFocusLight #1D4ED8`；中性档新增 `slate1000 #060B12`、`slate900 #151B26`、`slate850 #1B2431`；`canvasLight #F3F6FA`、`canvasDark #0A101A`、`cardLight #FFFFFF`、`cardDark #151B26`；分段新增 `controlTrackDark #212D3E`、`segmentSelectedDark #233048`、`segmentBorderDark #4A5A72`。
- `MileafHueRamp` 由「graphic + foregroundDark」改为「graphicLight/graphicDark + textLight/textDark」，新增 `trackLight/trackDark`；sky/mint/teal/coral/plum/mutedPlum 全部重定并新增 `sand`（暖砂，Climate）。
- `MileafHue` 新增 `sand`；出口方法新增 `surface()`（cardDark/cardLight）、`track()`、`onSurface()`；`solid()` = 深 graphicDark / 浅 graphicLight，`strong()` = 深 textDark / 浅 textLight。
- `MileafDataDomainTone`：energy=mint、efficiency=teal、cost=coral、climate=sand（原 mutedPlum）、dwell=mutedPlum（原 plum）、journey=sky。
- `MileafColors` 焦点面：canvas/surface/hero 取色相 focus 面；`heroText/heroMuted/heroFaint` 改为基础 text 三级（不再用 lightFocusMuted/darkFocusMuted 覆盖）；新增 `cardBorder`（=line）、`cardShadow`（`MileafElevation.cardLight/cardDark`）。

### 3.2 尺寸与排版

- `MileafSpace`：`section 32→24`、`heroBottom 18→16`、新增 `s40/s48`、`cardGap 12`、`sectionGap 24`、`segmentHeight 40`、`segmentInset 3`、`topCapsuleHeight 36`、`refreshSize 40`、`iconBase 32`、`iconBaseSmall 28`、`ringDiameter 92`、`ringStroke 7`、`socBarHeight 8`；`canonical = [2,4,8,12,16,20,24,32]`。
- `MileafRadius`：`surface 24→22`，新增 `card 22`、`iconBase 11`、`tag 8`（`cardAll/iconBaseAll/tagAll` 常量）。
- `MileafElevation`：新增 `cardLight/cardDark`（offset 0,3、blur 10）。
- `MileafType`：`display 40→36`（SemiBold）；新增 `range 44/50/-0.03`；`metricLg` 改 SemiBold；`metricMd 24→21`、`largeTitle 34→32`、`metricSm 20→19`、`control 15→14`。
- `MileafIconMetrics` 新增 `cardIcon 20`、`stateIcon 22`；`MileafChartMetrics barMaxWidth 16→10`、`barRadius 2→4`；`MileafBatteryMetrics size 88→92`、`largeTextSize 72→76`、`trackOpacity .10→1.0`、`valueSize 22→25`、`valueHeight 24→30`。
- `MileafLayout.pageInset` 恒 16（原 wide 24 / 其他 20）；新增 `heroRangeSize()=>rangeSize`。

### 3.3 组件

- `hero.dart`：`MileafHero` 用 `MileafRadius.cardAll`，删除水平 cardInset 包裹（页面统一 16）。
- `module.dart`：`MileafModuleCard` 改 22 圆角、不透明 `colors.surface`、0.5 `cardBorder`、`cardShadow`，不再 `MileafGlassSurface`；焦点卡 footer 的卡头由玻璃改 `ClipRRect + ColoredBox(focus.surface)`；`MileafGroupCard` 底色统一 surface（hue 只做语义）；半径 lgAll→cardAll。
- `metric.dart`：`MetricValueScale` 增 `range`（range→display→metricLg→metricMd 退阶）；新增 `MetricColumn`（标签 13、值 19、卡内用 `hue.strong`/画布用 `hue.solid`、Semantics 读「标签 值 单位」）与 `MetricStrip`（列间 0.5 发丝线、大字纵向堆叠）。
- `battery_arc.dart`：新增 `stroke`、`labelInside`、`track` 参数；onHero 轨道改 `hue.track`；概览 92/7 直接落薄荷面。
- `charts.dart`：`TimeSeriesChart` 新增 `showHeading`；新增 grid 色与 Y 轴刻度虚线；零线仍实线。
- `chip.dart`：选中前景改 `accentStrong`（白底胶囊 + 蓝字）。
- `chip_row.dart`：选中胶囊去玻璃边缘——浅色无描边、深色保留 0.5 `segmentBorder`；child 改 `DecoratedBox(segmentSelected)`。
- `soc_interval.dart`：轨道可传 `hue.track`，圆角 full，高度 8。
- 新增 `icon_badge.dart`：`MileafIconBadge(icon, hue, size 32, iconSize 20, radius 11)`。
- `page_bar.dart` 标题 headline→title2；`sheet.dart` 标题 headline→title2；`top_bar.dart` `_controlHeight = topCapsuleHeight 36`；`period_header.dart` 期间字号 subheadline→footnote + leading 图标底座。
- `observations.dart`：`stateSince(since, now, {label})` →「充电始于/状态始于 …」。

### 3.4 测试

- `test/design_tokens_test.dart`：间距断言改为 4..48 列表并确认 `section == s24`；色板与尺寸断言随 P01 更新。

---

## 4. P03 概览：已完成项（【代码事实】，含同日收口）

改动文件：`lib/src/overview_page.dart`（约 2479 行）。

1. 状态焦点卡：`_statusSurface = MileafContent(pageHorizontal: 16) + MileafModuleCard.focused(hue: energy, padding: zero, key: 'overview-status')`；`_hero` 始终渲染该薄荷焦点卡（缺电量也保留主角）。
2. 状态行：状态图标 `stateIcon 22` + 状态文案（subheadline、`heroMuted`）+ 充电功率（subheadline、`heroText`）；删除旧圆点与「·」拼接。
3. 续航读数：`MileafNumber` 用 `range 44` +「$rangeLabel，非实时」+ 记录时间 footnote；电量环 `BatteryArc(hue: energy, onHero: true, labelInside: true, showLabel: false, stroke: 7, size: 92，大字 76)`。
4. 焦点卡 footer：1px 分隔线 + 左「电量历史」动作（clock 16 + 13/500 `accentStrong` + chevron）+ 右 `stateSince` 文案（充电时「充电始于」）；卡头 trailing「车况详情」动作（car 图标，大字 reflow 落到下一行）；卡内边 `cardPad 16`。
5. 今日三项移出焦点卡，改为趋势卡之后的白色 `MileafModuleCard`「今天」段（`groupTitle 13/500 textSecondary` + `MetricBlock metricSm`）。
6. 趋势卡 `_focusCard`：`MileafPeriodHeader(leading: MileafIconBadge(route, journey))` + 36 号 `display` 蓝色里程 + 同期句 + `ChipRow` 五段指标 + `TimeSeriesChart(showHeading: false, hue: journey)` + `readoutBuilder` 单行（日期 footnote `textFaint` + 值 body SemiBold）。
7. 渲染：`tool/flutterw test test/chromatic_intensity_render_test.dart` → `build/prism-implementation-renders/roots/{360-1,360-2,390-1,390-2}/{概览,行程,充电,统计}-{light,dark}.png`（32 张）；2026-12-16 15:45 与 15:54 两次 `All tests passed`。
8. analyze：`tool/flutterw analyze --no-pub lib` → `No issues found!`；`design_tokens_test.dart` 已随 P01 更新。

### 4.1 首轮未做项的同日收口（2026-12-16）

- 概览加载/空/错误三态与骨架粒度（S16）：由 PR-14 的 `StateView` 柔和底座统一，概览页不再单独实现。
- 200% 字号与大字重排（S17.4）：已列化，电量环环心用 `FittedBox` 缩放；`roots/360-2`、`roots/390-2` 样张已取证。
- 焦点卡 360 宽度车况入口 reflow：随大字列化收敛，`roots/360-1`、`roots/360-2` 已出浅深样张。
- `MetaPage`（服务信息）段：归 PR-12 设置/服务信息收口完成。

---

## 5. 原型与评审参数来源

- 本地一次性评审原型：`build/mileaf-prism-renders/prototype.html`（390×844，`?variant=A..D` 对应概览/行程/充电/统计，light+dark 并排），同目录 `overview.png`、`drives.png`、`statistics.png`、`charging.png`。该目录为 `build/` 生成物，不入库、可整目录删。
- 已确认参数（写入 ADR 0023 与 Spec）：间距统一 16；卡片 surface 化；电量环 92/7；柱宽 10；选中胶囊去玻璃边；底部 Tab Bar 冻结；业务硬约束不变。
- 【未确认建议】焦点卡状态行与右侧车况入口在 360 宽度下的换行策略、统计专题卡图标是否加底座、设置页行是否显示副标题——这三项需用户评审确认，实施时按 Spec 默认值执行，评审后回写 Spec 与 ADR 接续记录。
- 原型文件引用 `../ox-s09-renders/capable/...` 的底栏截图仅用于评审对照，不进入实现。

---

## 6. 分包目录与写作约定

目录：[docs/implementation/prism-ui-redesign/](./prism-ui-redesign/README.md)。

- 每个分包一个文件，命名 `<票号>-<slug>.md`，例如 `PR-04-drives.md`；票号两位补齐，slug 用 kebab-case 英文。
- 相邻票可合并为 `<起票号>-<止票号>-<slug>.md`（本目录实际使用 8 份合并记录），首部必须写明覆盖的票号与各自状态。
- 文件首部固定四行：票号、状态（已完成/进行中/待开始）、关联条款（S 编号）、最后更新日期（`YYYY-MM-DD`）。
- 正文固定五节：`## 改动文件`、`## 实施要点`、`## 测试与渲染`、`## 双轴审查`、`## 遗留与下一步`。
- 测试与渲染必须写**实际执行的命令 + 结果**（通过数/失败数/产物路径）；未执行不写。
- 双轴审查分 Standards / Spec 两段，每段列「通过项 / 偏差项 / 处理」；偏差不得隐藏。
- 单文件超过 200 行时按「色彩 / 排版 / 页面」拆子文件，但票号前缀保持一致。
- 本目录只放 Prism 分包的细节记录；跨分包的总账、状态表与基线留在本文（§1–§9），两处不得矛盾。

| 记录 | 覆盖票 | 状态 |
| --- | --- | --- |
| [PR-04-drives.md](prism-ui-redesign/PR-04-drives.md) | PR-04 行程列表 | 已完成 |
| [PR-05-drive-detail-map.md](prism-ui-redesign/PR-05-drive-detail-map.md) | PR-05 行程详情与地图 | 已完成（底部摘要浮层待复核） |
| [PR-06-07-charging.md](prism-ui-redesign/PR-06-07-charging.md) | PR-06 充电列表 / PR-07 充电详情与缺费补录 | 均已完成（文案守卫已闭环） |
| [PR-08-09-statistics.md](prism-ui-redesign/PR-08-09-statistics.md) | PR-08 统计总览 / PR-09 统计专题 | 已完成 |
| [PR-10-11-history-vehicle.md](prism-ui-redesign/PR-10-11-history-vehicle.md) | PR-10 电量历史 / PR-11 车况与固件履历 | 已完成 |
| [PR-12-13-settings-onboarding.md](prism-ui-redesign/PR-12-13-settings-onboarding.md) | PR-12 设置 / PR-13 连接·初始化·登录 | 已完成 |
| [PR-14-18-system.md](prism-ui-redesign/PR-14-18-system.md) | PR-14 状态 / PR-15 可访问性 / PR-16 响应式 / PR-17 图表 / PR-18 动效 | 均已完成（PR-16 含 560/700 样张；横屏与平板仍未验） |
| [PR-19-renders.md](prism-ui-redesign/PR-19-renders.md) | PR-19 收口与验收 | 进行中（图集已重出；最终视觉待用户评审） |

---

## 7. 双轴审查

### 7.1 Standards

- 通过：源文件只改 `lib/src/design/` 与 `lib/src/overview_page.dart`；未引入裸色值到页面；token 名称向后兼容；注释带条款锚点（如「Prism（ADR 0023 §5.4）」）。
- 偏差：`overview_page.dart` 仍保留旧 `_hero` 辅助分支命名，待 PR-03 收口时清理；`lib/src/design/components/glass_surface.dart` 仍被 4 处白名单使用（合规，但需在 PR-02 固化清单）。
- 处理：两项都登记为 PR-02/PR-03 的遗留，不在本轮文档任务改源码。

### 7.2 Spec

- 通过：S01–S05 的色板/排版/间距/半径与代码一致（逐项对照 tokens.dart）；S11 的概览结构与 `overview_page.dart` 一致；S06 的玻璃白名单与 grep 结果一致。
- 偏差：S10.3 电量环 dash 值（68% ≈ 175.18）来自原型静态值，实现按运行时百分比计算，Spec 已写明「按周长比例」，不构成冲突；S15 页面条款首轮为目标设计，收口轮已由 PR-10…PR-13 逐页落地（明细见各分包记录）。
- 处理：无源码回退；在 PR-19 收口时逐条复核 S11–S15。

### 7.3 收口轮（PR-04…PR-19）

- **Standards** 通过：分包改动均在既定文件范围内；新增组件先入 `lib/src/design/components/` 再由页面消费；渲染产物不写入仓库。
- **Standards** 偏差（已消解）：`charging_detail`、`drive_detail` 文案守卫回到基线内（69/82、64/67）；CL20/CL21/CL22 刻度守卫按 Prism 改写；无源码回退。
- **Spec** 通过：S12–S15 的页面条款在 PR-04…PR-13 逐页落地（明细见各分包记录）；S16/S17 由 PR-14/PR-15 覆盖；S10 由 PR-17 覆盖。
- **Spec** 偏差：PR-16 的 560/700 宽样张已出，横屏与平板未验；PR-19 的 S18 最终视觉验收仍待用户评审。

---

## 8. 遗留与下一步

1. `prism-details` 已闭环：CL20/CL21/CL22 刻度、`charging_detail`/`drive_detail` 文案守卫（基线未抬升）、PR-05 底部摘要浮层复核。
2. 收口复跑：`analyze --no-pub lib` 与全量 `test` 数字见 §9；PR-07 / PR-16 已置已完成，PR-19 保持进行中直至用户视觉评审，回写本文 §1 与[票据表 1](../specs/prism-ui-system-tickets.md#表-1-票总表)。
3. PR-16：横屏与平板未验；560/700 宽样张仅验证内容列居中，按用户评审结论决定是否补做。
4. 最终视觉效果待用户评审（整个 Prism 体系），评审前任何文档不得写「已验收」。
5. 外部 gate 不因本轮渲染关闭：真机、真实站点、真实底图（#11）、设备性能（#16）、整机与 Grafana 复核（#17）。
6. `test/design_tokens_test.dart` 是唯一的 token 断言入口；后续新增 token 必须同步断言。
7. 文档同步：Spec 条款 → ADR 接续记录 → 本记录 → 分包记录 → 三索引；两处状态表必须一致。


---

## 9. 2026-12-16 收口轮验证事实（补记）

| 项 | 已执行的事实 | 出处 |
| --- | --- | --- |
| analyze（lib） | `tool/flutterw analyze --no-pub lib` → `No issues found!` | 收口轮 |
| token 断言 | `test/design_tokens_test.dart` 23 例绿 | 收口轮 |
| 刻度守卫 | CL20/CL21/CL22 已按 Prism 刻度改写 | `chromatic_scale_guard` |
| 对比度守卫 | 分段镜片与充电弧段改 Prism 口径 | `chromatic_contrast_guard` |
| 强度守卫 | 专题入口改内容卡面口径 | `chromatic_intensity_guard` |
| 文案守卫 | `tool/flutterw test --no-pub test/apple_polish_copy_guard_test.dart` → 2 tests All tests passed；`git diff test/apple_polish_copy_guard_test.dart` 为空（基线未抬高）；实测 `charging_detail` 69（基线 82）、`drive_detail_page` 64（67）、`charging_cost` 40（40）、`drive_map_page` 1（1），基线只降未升 | 收口轮 |
| 渲染字体 | 测试机无多字重 CJK，本轮从 `/System/Library/Fonts/Hiragino Sans GB.ttc` 提取 W3/W6 两个 face 为 `build/prism-render-fonts/PingFangStyle-Regular.otf` 与 `-Bold.otf`；`test/support/render_fonts.dart` 的 `loadRenderFonts({cjkFontPath, cjkHeavierPaths})` 按 OS/2 字重匹配注册，避免单一字重被合成粗体（此前「量」字在 600/700 下糊成黑块）。渲染图中文形态由该字体决定，真机走系统 CJK 字体。 | 收口轮 |
| 渲染资产 | `roots/` 16 张（360/390 × 100%/200% × 浅/深 × 概览/行程/充电/统计），另有充电-扩展、统计-扩展 4 张；`details/` 4；`settings/` 12；`authentication/` 2；`statistics/` 8；`sheets/` 6；`vehicle/` 6；`comparison/` 2（700 宽概览浅/深，验证 560 内容列居中）。`build/mileaf-prism-renders/` 原型目录未被覆盖。 | 收口轮 |
| 渲染入口 | 三个 opt-in 测试：`test/chromatic_intensity_render_test.dart`（根页面矩阵，`MILEAF_ROOT_MATRIX=true`）、`test/prism_render_test.dart`（详情/设置/认证/专题/弹层/广屏）、`test/prism_surfaces_render_test.dart`（车况/电量历史/固件履历） | 收口轮 |
| 未执行 | 收口轮全量 `tool/flutterw test` 数字未在本表预填；以收口复跑记录为准 | — |

- 本表只登记已执行的命令与结果；未跑的不填数字，避免把估计写成事实。
- 本轮文档改动范围为 `docs/` 与 `AGENTS.md`，未改 `lib/`、`test/`、`build/`。

---

## 10. 规范审查处置（2026-12-16）

review-spec 报告共 12 条。处置原则：**用户硬约束 > 原型 > 本轮规范 > 历史规范**；实现与原型一致而条文不符时，改条文不改实现；不把审查通过写成视觉验收。

| 条目 | 结论 | 处置与落点 |
| --- | --- | --- |
| A1 | 事实已由代码核实解决 | 不新增改动 |
| A2 | 详情图形尺寸不统一（曲线 160 vs S04.3 详情 200） | 按 S04.3 收敛：`lib/src/drive_detail_page.dart` 两处曲线 `MileafSpace.chartHeight(160)` → `MileafSpace.detailChartHeight(200)`，`test/apple_polish_ap09_test.dart` 断言同步为 `detailChartHeight`；`charging_detail` 地图 180→240、地图卡圆角 `lg`→`card(22)`；`chip_row` 内缩 2→3、选中片 34；图标圆钮视觉 36→40；`battery_arc` 删除无调用的 glass 分支与旧 88px 注释；`icon_badge` 删除冗余分支。Spec S12.3 曲线高由 160 改为 200（详情图高，S04.3） |
| A3 / A5 / A6 | 按实装与代码事实修订 spec | 对应页面条款已改（明细见 §9 与 Spec 修订） |
| A4 | 广屏样张缺失 | 已补 `comparison/` 2 张（700 宽概览浅/深） |
| B1 | 设置分类彩色底座与旧条文冲突 | 判定为**规范条文偏差**而非代码偏差：与原型 `settings` 图逐项比对后保留实现，修订 S15.4 / S02.5 / S15.7，并注明任务书 4.3 与 P11 优先级 |
| B1 补充（底栏冻结） | 底栏描边与按压高光需与 HEAD 逐值一致 | 底栏冻结描边改用专属色 `MileafPalette.navigationBorderLight = 0x1A0E1319`（= Prism 前 `lineLight`）、`navigationBorderDark = 0x24F2F4F7`（= Prism 前 `lineStrongDark`）；`pressOverlay` 回退到 Prism 前 `0x0AF2F4F7` / `0x0F0E1319`，使底栏按压高光与选中描边同 HEAD 逐值一致 |
| C1 / C2 | 行程、充电焦点卡用裸 `MileafIcon` 而非 `MileafIconBadge` | 与原型 `drives.png` / `charging.png` 比对后保留实现，修订 S12.1 / S13.1，写明「同色相焦点面 + 徽章会丢失轮廓」 |
| C3 | 行程记录行字号与徽章尺寸 | 按实装修订 S12.1 / S12.2（时刻 17/600、里程 22/600、徽章 32），旧 13/17 号与 32/36 徽章写法作废 |
| C4 | 统计「全部指标」头部卡形态 | 与原型 `statistics.png` 比对后保留实现，修订 S14.2 为「概览卡 + 指标分组跳转行」 |

- 上述 B1、C1–C4 的处置均**不构成用户视觉验收**；最终观感仍待用户真机体验后评审。
- 审查中未发现需要回退源码的条目；本轮文档任务不改 `lib/`、`test/`。
### 10.1 收口轮补充（状态视觉）

- 渲染复核发现整页空/错状态沿用 R31 的 80 圆盘 + 48 图标，在薄荷焦点卡里读成「重圆盘 + 红点」，与 Prism 轻量底座语言冲突。`StateView` 整页态改为底座 56、圆角 16、图标 28；概览焦点卡空态与趋势卡内图表占位改用 `compact`（裸图标 24），不再在卡内画圆盘。
- 对应条款：S16.3 已写明尺寸；`test/apple_polish_ap04_test.dart` 的整页图形断言由 48 改为 28，并补图形盒尺寸断言。

---

## 11. 视觉对齐轮（2026-12-16 至 12-17）

触发：用户对已交付框架的细节提出三条——①新增图标与同行文字的高度不协调；②不同区块的排版不在同一水平线；③元素间隔不一致。处置方式：以 `build/mileaf-prism-renders/prototype.html` 的 CSS 与四张原型图为权威，对 Flutter 实渲染做逐项像素测量后改代码，再重渲染复核。

### 11.1 测量方法

- 原型图为 1704×1784 双面板（390×844@2x），左面板 crop `(48,48,828,1736)`；面板顶部含 44pt 假状态栏，对照时先减 88px。
- 竖列扫描取卡片真实上下沿（x=400 避开 22 圆角），横向扫描取某一行的最左墨迹，判断元素是否同缘。
- Flutter 样张为 780×1688（390×844@2x）；渲染字体 `build/prism-render-fonts/PingFangStyle-Regular.otf`（同级 `-Bold` 自动注册，避免单字重合成粗体把「量」糊成黑块）。

### 11.2 代码改动

| 位置 | 改动 | 依据 |
| --- | --- | --- |
| `lib/src/overview_page.dart` 车况卡 | 状态图标 22→20；卡内边距 `all(16)`→`fromLTRB(16,8,16,12)`；头→主体 12→4、主体→发丝线 12→8、线→尾部 8→4；续航说明与记录时间之间补 2 | 原型 mint 卡高 219.5pt，改后 220 左右（两行文字入口各带 44 命中区，视觉高度仍以命中区为准） |
| `lib/src/overview_page.dart` 驾驶卡 | 里程 `display(36)`→`metricLg(32)`；删除数字与指标分段之间的 `s8`（图表 chrome 自带 12） | 原型驾驶卡 `.num` 被行内覆盖为 32，数字→分段 13 |
| `lib/src/design/components/charts.dart` | `stepVisual 36→32`、`stepIcon 20→16`，命中区保持 44 | 原型 `.steps .round` 32、图标 16；命中区按 S17.1 不退让 |
| `lib/src/design/components/chip.dart` | `compact` 标签 12/600 + 圆角 8 | 原型 `.tag` |
| `lib/src/design/components/metric.dart` | 单位档重排：range/display/metricLg 16/500、metricMd 13/500、metricSm 12/400；`%` 前不再留空格 | 原型 `.num small` 16/500、`.grid span` 12、`.topics .num small` 13 |
| `lib/src/design/components/battery_arc.dart` | 焦点卡弧色改用 `hue.solid`；`%` 16/600；「电量」13/400 | 原型 `--arc #059669 / #48D6A3`、环心 b 25 + % 16 + 电量 13 |
| `lib/src/design/components/soc_interval.dart` | 轨道 `segmentTrack`、填充 `hue.solid` | 原型 `.soc` 轨道 wash、填充 arc |
| `lib/src/design/components/state_view.dart` | `InlineBanner` 由通栏上下发丝线改为 16 圆角状态卡（柔和同色底 + 0.5 边界 + 12/8 内边距 + 下外距 12），消息 15/21 | Prism 卡片语言；通栏条与内容卡并列时读成旧体系 |
| `lib/src/design/tokens.dart` + `components/chip.dart` | `segmentSelectedDark #233048`→`#36475F`；深色选中文字 → `text` | 原型 `.dark .chosen{background:#36475f;color:#f1f7ff}` |
| `lib/src/drives_page.dart`、`lib/src/drive_detail_page.dart` | 卡片左右内边距统一 16（节奏卡 12→16、电量变化卡 12→16、对比卡 12→16、过程卡 `all(8)`→`horizontal 16 / vertical 12`） | 原型所有卡 `padding:16`；同屏卡片标题必须同一条左缘 |
| `lib/src/statistics_insights_page.dart` | 趋势卡头「N 趟」改 13/600 + 行程蓝 | 原型卡头右端趟数是蓝色强调读数，不是灰色辅助字 |

### 11.3 新增条款

- S01.3 / S08.2：深色选中胶囊 `#36475F`、深色选中文字 `text`。
- S04.3 / S04.9：四个根页趋势图绘图区 92（含轴约 124）；卡片左右内边距全站 16，紧凑卡只收垂直。
- S16.5：`InlineBanner` 形态为状态卡。

### 11.4 验证与样张

- `tool/flutterw analyze --no-pub lib test`：仅 1 条既有 info（`test/apple_polish_ap10_test.dart` 的 `prefer_interpolation_to_compose_strings`）。
- 重渲染：`test/chromatic_intensity_render_test.dart`（`MILEAF_ROOT_MATRIX=true`，4 例）与 `test/prism_render_test.dart`（36 例）全绿；根页 360/390 × 100%/200% × 浅/深 覆盖，详情/设置/认证/专题/弹层/车况样张重出。
- 复核结论：概览 mint 卡与驾驶卡、行程汇总卡、统计趋势卡与专题入口在浅深两套下与原型同一节奏；行程详情的「行程摘要」「行驶过程」「电量变化」「与近 30 天相比」四张卡标题同一条左缘。
- 已知差异（保留并记录）：文字入口的 44 命中区使概览 mint 卡比原型高 3–5pt；步进圆钮视觉 32 但命中区 44，两枚相邻间距 12（原型 5）；差距换来触控可达性，不在本轮退回。

- 本节记录的是**代码与样张事实**，不构成用户视觉验收；最终观感仍以用户真机体感为准。
