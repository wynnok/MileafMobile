# 电光瓷实施票据 VC-00…VC-12

2026-12-17 · 方案已由用户确认（ADR 0024 accepted），VC-00…VC-12 已执行，视觉评审待用户确认。[ADR 0024](../adr/0024-volt-ceramic.md) · [规格 V01–V12](volt-ceramic.md) · [实施说明与状态表](../implementation/volt-ceramic.md)

每次会话领一票。状态与实测结果只写入实施说明。源文件相对 `lib/src/`，测试相对 `test/`。每票均受 V01、V12 和仓库约束，下列测试为定向入口，收口另跑全量。已有守卫不得删除或降低阈值，旧视觉断言随实际绘制组合调整并解释依据。

## 执行顺序

| 阶段 | 票号 | 前置 | 交付边界 |
| --- | --- | --- | --- |
| 设计交接 | VC-00 | 无 | 文档与工作区基线 |
| 基础 | VC-01 → VC-02 → VC-03 | VC-00 | 顺序完成语义、组件、图表。完成前不并行改共享文件 |
| 四页 | VC-04、VC-05、VC-06、VC-07 | VC-03 | 四个独立页面，先用概览核对焦点与环，建议再展开其余三页 |
| 扩展 | VC-08 | VC-04、VC-05 | 行程、地图、车辆历史 |
| 扩展 | VC-09 | VC-06 | 充电详情与费用 |
| 扩展 | VC-10 | VC-07 | 统计专题 |
| 扩展 | VC-11 | VC-03 | 设置、接入与共用状态 |
| 收口 | VC-12 | VC-04…VC-11 | 全量回归、矩阵与评审包 |

页面票只改所列页面与对应测试。多个会话同时工作时，先核对工作区与当前负责人。公共 token、组件、渲染夹具、守卫和总账由一个会话串行合并，冲突先交还归属票。不能用页面裸色、复制组件或放宽测试绕过依赖。未切换页面维持可读的旧组合，不能留下实色底配旧墨字的中间状态。

## VC-00 方案与基线 · V01–V12

- 形成 ADR、增量规格、分包、实施说明与三索引，保留 Prism 的历史事实。
- 逐色核对原型、复算叠色、登记旧工作区诊断与验收差距。不改生产代码，不发布原型。

## VC-01 色值与前景角色 · V02–V04

- 范围 `design/tokens.dart`、`design/semantic.dart`、`design/theme.dart`。先读当前色值消费者及底栏共享项。加入七域五档、状态与分段值、构成环双档。提供成对的焦点前景和背景，避免提前切换未适配的焦点消费者。
- 先写 `design_tokens_test.dart`、`chromatic_hue_token_test.dart`、`chromatic_contrast_guard_test.dart`。分别覆盖普通底、柔底、焦点底和实际玻璃，按压层、状态条、深色选中、底栏解析结果有独立断言。阅读 `optical.dart` 既有守卫失败，登记归属 VC-02。
- 完成条件为两主题 70 个域值逐一匹配、实际组合对比达标、旧页仍可读。报告最小比值及组合，标明修正过的 Prism 假设。

## VC-02 焦点容器与控件 · V04–V06

- 范围 `design/components/` 下 module、hero、metric、icon_badge、button、chip_row、top_bar、page_bar、period_header、optical，及必要的 `design/icons.dart`、`design/typography.dart`。先完成局部主题和页脚隔离，核对有无 hue、整卡/拼接、入口/徽章、顶栏玻璃和减少透明度。保留未迁移调用方可用的中性或旧组合。
- `design_components_test.dart`、`navigation_bar_test.dart`、`liquid_glass_nav_test.dart`、`apple_polish_copy_guard_test.dart`。核对字形度量样本触发的旧文案守卫，保持 CJK 度量和基线只降不升。对照 1.5/1.75 描边，不动底栏。
- 完成条件为浅深、长标题、大字、按压均可读，焦点之外无前景泄漏，无卡片玻璃。记录最终图标尺寸和边界截图。

## VC-03 图表、环与 SOC · V03–V06、V09

- 范围 `design/components/charts.dart`、`battery_arc.dart`、`soc_interval.dart`、`share_ring.dart` 及相应尺寸 token。区分焦点环与普通面进度，复算轨道，检查 0、满值、缺值、反向区间、选点和零点。
- `chart_marks_test.dart`、`chromatic_chart_hue_test.dart`、`chromatic_contrast_guard_test.dart`、`charging_method_section_test.dart`。检查绘制像素、图例顺序、触控与摘要。
- 完成条件为弧段与实际轨道 ≥3∶1，构成两档 ≥1.4∶1，缺测未当零。登记 7/7.5 描边和轨道取值。

## VC-04 A 概览 · V07

- 范围 `overview_page.dart`。先交付 Mint 车况卡、白字入口和电量环，再核对今日与驾驶趋势。能力开关、状态和时间文案保留。
- `a_overview_test.dart`、`overview_visualization_test.dart`、`overview_vehicle_entry_test.dart`、`overview_battery_entry_test.dart`。交付 A 浅深与 200% 对照，含无 SOC、无入口、充电中及离线。验证跳转和返回。

## VC-05 B 行程 · V08

- 范围 `drives_page.dart`。重绘 Sky 汇总、日期组、中性行程卡和路线标记。保留期间、按日筛选、分页与返回定位。
- `a_drives_test.dart`、`drives_test.dart`、`owner_drill_test.dart`。交付 B 浅深、长地址、大数字、空日与跨日样张，确认终点及单位在窄屏可见。

## VC-06 C 充电 · V09

- 范围 `charging_page.dart`。覆盖扩展和旧版费用头、无费用中性回退、分类与 SOC、趋势与构成、最近及全部记录。标签 AC/Teal、DC/Mint，图例与环按 V09 同步。
- `a_charging_test.dart`、`charging_missing_cost_test.dart`、`charging_method_section_test.dart`、`charging_reading_test.dart`。交付 C 浅深、含零费用、部分/全部缺费、未知方式及无写权限样张。确认缺费查询和返回路径。

## VC-07 D 统计总览 · V10

- 范围 `statistics_insights_page.dart`、`statistics_page.dart`。用同卡 Sky 头与中性页脚，四类入口改中性底。保留旧版与嵌入路径。
- `statistics_insights_test.dart`、`a_statistics_test.dart`、`statistics_embedded_topic_test.dart`。交付 D 浅深、不可比、选日、无数据和 200% 单列样张，核对图表区文字未反白，当天下钻和专题可返回。

## VC-08 行程详情、地图与车辆 · V11

- 范围 `drive_detail_page.dart`、`map/drive_map_page.dart`、`map/map_panel.dart`、`battery_history_page.dart`、`vehicle_detail_page.dart`、`firmware_history_page.dart`。核对摘要、地图浮层、时间线、断点、胎压、固件卡和入口。
- `drive_detail_test.dart`、`map_platform_test.dart`、`battery_history_page_test.dart`、`vehicle_detail_page_test.dart`、`firmware_history_page_test.dart`。逐页浅深样张，地图另验无底图和折叠。不得将草图结果计为真实底图验收。

## VC-09 充电详情与补录 · V09、V11

- 范围 `charging_detail.dart`、`charging_cost.dart`。核对能量、费用、缺失、输入焦点、错误、按钮与弹层键盘。不得改变 ADR 0007 资格、写入或刷新行为。
- `charging_detail_test.dart`、`charging_cost_test.dart`、`charging_cost_refresh_test.dart`。交付详情、可写与不可写、校验失败和重试样张，测试用模拟服务。

## VC-10 统计专题 · V10–V11

- 范围 `statistics_{usage,conditions,charging,range,parking}_page.dart` 及现有专题分支。先从入口追踪全部专题，跨总览文件修改与 VC-07 串行交接。检查长表、空区间、多系列、筛选和返回。
- 对应 `statistics_*_test.dart`、`statistics_all_metrics_layout_test.dart`。逐专题登记路由和浅深样张，保留来源、观察与限制说明。

## VC-11 设置、接入与状态 · V04–V05、V11

- 范围 `settings_page.dart`、`appearance_sheet.dart`、地图设置、`connection_management.dart`、`connection_page.dart`、`setup_page.dart`、`session_pages.dart`、`design/components/state_view.dart` 与 `sheet.dart`。核对浅深切换、错误提示、输入与弹层。
- `settings_navigation_test.dart`、`appearance_shell_test.dart`、`connection_management_test.dart`、`setup_test.dart`、`full_flow_test.dart`。交付设置、初始化、登录、会话失效、加载/空/错/重试、键盘与大字样张。不得在证据中放真实凭据。

## VC-12 集成、回归与评审 · V01–V12

- 检索全部 `MileafModuleCard.focused`、显式前景、旧色常量与残余迁移分支，逐项核实后收束。检查底栏源码与最终解析值，做四根页滚动对照。复核共享改动的跨页影响，缺陷归原票修复后重测。
- 按[实施说明](../implementation/volt-ceramic.md)执行全量检查与渲染，补 `chromatic_scale_guard_test.dart`、`days_migration_motion_test.dart`、底栏与文案守卫。逐页列出文件、样张、偏差、风险和 Standards / Spec 结论。
- 交付四页对照、二级页和状态证据，分别标注工程验证、待用户评审、外部待验。不得自行宣布视觉验收或关闭外部事项。

## 多会话提示词

将下段的票号替换为上面的任意实施票，具体范围、前置、测试与完成条件直接取对应票。新会话无需读取旧聊天。

```text
请在 MileafMobile 只实施电光瓷 VC-04。先读 AGENTS.md、docs/adr/0024-volt-ceramic.md、
docs/implementation/volt-ceramic.md 和 docs/specs/volt-ceramic-tickets.md 中的本票。
核对 pwd、git status --short、前置票证据及 docs/specs/volt-ceramic.md 中本票条款和 V01/V12。
对照 build/mileaf-volt-ceramic-renders/ 对应样本，若目录已清理则以规格为准。
先复现现有问题并写针对性测试，再做最小实现。冻结底栏及共享解析值，保留业务、权限和用户改动。
按本票验证并出图，复核 Standards 与 Spec，更新实施说明的本票行、逐页记录和 docs/agents/history.md。
报告已改文件、实测结果、样张、偏差、未验项和下一张可领票。未授权不提交、不推送、不跨票修改。
```

### VC-10 补充 · V11.1

从概览嵌入和统计下钻分别进入「长期」，核对同页双专题、单焦点、页尾分组、单能力与无能力、切换标签和返回。沿用 VC-10 浅深、窄屏大字渲染。
