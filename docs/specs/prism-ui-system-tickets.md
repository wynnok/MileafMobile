# 行笺 Prism 全量 UI 重构实施票据（PR-00…PR-19）

- 日期 2026-12-16；规格 [Prism UI 规格](./prism-ui-system.md)（条款 S01–S18），决定 [ADR 0023](../adr/0023-prism-ui-system.md)，实施记录 [prism-ui-redesign](../implementation/prism-ui-redesign.md)。
- 分包规则：一个票对应一个「可独立验证的视觉切片」，票据之间只通过 Spec 条款与共用组件交接；同一时刻一个会话只做一票。
- 状态口径：**已完成** = 代码 + 测试 + 渲染 + 记录均落；**进行中** = 已有首轮实现但未收口；**待开始** = 尚未动工。状态只在本页表 1 与实施记录同步维护，两份必须一致。
- 【代码事实】标记与 Spec 一致；票内不再重复历史 ADR 条款，需追溯时读对应文档。

## 表 1 票总表

| 票号 | 分包 | 主要条款 | 前置依赖 | 当前状态 |
| --- | --- | --- | --- | --- |
| PR-00 | 文档与索引 | S18.4 / S18.6 | — | 已完成（本轮文档任务） |
| PR-01 | 设计系统基础层 | S01–S05、S09 | PR-00 | 已完成（P01 首轮） |
| PR-02 | 共用控件与表面收口 | S05、S06、S08、S16 | PR-01 | 已完成 |
| PR-03 | 概览 | S11、S02.5 | PR-02 | 已完成（含 200% 大字与三态收口） |
| PR-04 | 行程列表 | S12.1–S12.2 | PR-02 | 已完成 |
| PR-05 | 行程详情与地图 | S12.3–S12.5 | PR-04 | 已完成（底部摘要浮层待复核） |
| PR-06 | 充电列表 | S13.1–S13.2 | PR-02 | 已完成 |
| PR-07 | 充电详情与缺费补录 | S13.3–S13.6 | PR-06 | 已完成（文案守卫已闭环） |
| PR-08 | 统计总览 | S14.1 | PR-02 | 已完成 |
| PR-09 | 统计专题 | S14.2–S14.4 | PR-08 | 已完成 |
| PR-10 | 电量历史 | S15.1 | PR-03 | 已完成 |
| PR-11 | 车况与固件履历 | S15.2–S15.3 | PR-10 | 已完成 |
| PR-12 | 设置 | S15.4 | PR-03 | 已完成 |
| PR-13 | 连接·初始化·登录 | S15.5–S15.6 | PR-02 | 已完成 |
| PR-14 | 状态与空态统一 | S16 | PR-02 | 已完成 |
| PR-15 | 可访问性与大字 | S17.1–S17.4 | PR-03…PR-14 | 已完成 |
| PR-16 | 响应式与宽屏 | S17.5、S04.4–S04.5 | PR-03…PR-14 | 已完成（含 560/700 宽样张；横屏与平板未验） |
| PR-17 | 图表统一 | S10 | PR-02 | 已完成 |
| PR-18 | 动效 | S09 | PR-02 | 已完成 |
| PR-19 | 收口与验收 | S18.1–S18.3 | 全部 | 进行中（图集已重出；最终视觉待用户评审） |

## 文件归属与多会话交接

- 每个票只改「目标页面与组件」列出的文件；跨票需要的公共改动先做进 PR-02 / PR-14 / PR-17 / PR-18，再由页面票消费。
- `lib/src/overview_page.dart` 同时含概览与 `MetaPage`（服务信息）：PR-03 只改概览段，PR-12 只改 `MetaPage` 段，交接时在实施记录写明改动行段。
- `lib/src/design/components/components.dart` 是导出入口：新增组件必须同步导出，且由 PR-02 单独收口，页面票不直接改导出文件。
- 测试文件按页面就近新增，禁止在他人票的测试文件里改断言；共用断言（token/间距/色板）只在 `test/design_tokens_test.dart`。
- 渲染产物按票分目录 `build/prism-implementation-renders/PR-xx-<slug>/`，不入库；需要入库的评审样张按 [render-archive](../implementation/render-archive.md) 政策另议。

---

## PR-00 文档与索引

- **目标**：把本轮决定、条款、票与实施记录落成可只读继续实施的文档体系。
- **前置依赖**：无。
- **Spec 条款**：S18.4、S18.6；ADR 0023 全文。
- **必读文件**：`AGENTS.md`、`docs/README.md`、`docs/adr/README.md`、`docs/implementation/README.md`、`docs/agents/history.md`、`docs/adr/0023-prism-ui-system.md`、`docs/specs/prism-ui-system.md`、本文件。
- **目标页面与组件**：无源码改动。
- **实施范围**：新增 ADR 0023、Spec、Tickets、实施记录与分包目录 README；同步三份索引与 `AGENTS.md` 当前状态；在 history 追加一条 2026-12-16 记录。
- **禁止改变**：不改条款编号；不改历史 ADR 正文；不写「用户已验收」；不动 `lib/`、`test/`、`build/`。
- **验收条件**：新增文件链接全部可达；`docs/README.md` §1/§3 有 Prism 入口；`AGENTS.md` 取色以 0023 为准；history 有当日记录。
- **测试命令**：`grep -rnE "(待办|占位)" docs/adr/0023-prism-ui-system.md docs/specs/prism-ui-system.md docs/specs/prism-ui-system-tickets.md docs/implementation/prism-ui-redesign.md docs/implementation/prism-ui-redesign/README.md` 应无未完成标记；相对链接用脚本逐条解析是否可达。
- **渲染要求**：无（引用 PR-01/PR-03 的既有样张）。
- **接续实施提示词**：> 你是文档负责人。只读 `docs/adr/0023-prism-ui-system.md`、`docs/specs/prism-ui-system.md`、本票与实施记录，按 S18.6 的要求补充「本轮已验证事实」；禁止修改条款编号与源码，禁止写用户已验收。

## PR-01 设计系统基础层

- **目标**：完成 Prism 色板、排版、间距、圆角、动效与基础读数组件的落码与测试基线。
- **前置依赖**：PR-00。
- **Spec 条款**：S01、S02、S03、S04、S05、S09。
- **必读文件**：`lib/src/design/tokens.dart`、`lib/src/design/semantic.dart`、`lib/src/design/typography.dart`、`lib/src/design/layout.dart`、`lib/src/design/motion.dart`、`lib/src/design/components/metric.dart`、`hero.dart`、`module.dart`、`battery_arc.dart`、`charts.dart`、`chip.dart`、`chip_row.dart`、`soc_interval.dart`、`icon_badge.dart`、`test/design_tokens_test.dart`。
- **目标页面与组件**：上述 token 与基础组件；`test/design_tokens_test.dart`。
- **实施范围**：P01 首轮已落：brand `#1D4ED8`、七色相 ramp（含 sand 与 track）、间距 canonical/section 24/cardPad 16、半径 card 22/iconBase 11/tag 8、排版 range/display/metricLg 等、Hero/Module/Metric/Chart/BatteryArc/IconBadge 基线；剩余：核对所有 token 是否被引用、补齐 sheet/button/state_view 依赖的色角色。
- **禁止改变**：`nav_bar.dart` 及 `navigation_*` / `navigationBlur`；既有 token 名称（只增不改，避免破坏 180 个测试文件）；`MileafType` 既有角色语义。
- **验收条件**：`test/design_tokens_test.dart` 通过；`grep -rn "Color(0x" lib/src --include=*.dart` 只命中 `tokens.dart`（与既有 elevation 例外）；无页面直接读 `Theme.colorScheme`。
- **测试命令**：`tool/flutterw test test/design_tokens_test.dart`；`tool/flutterw analyze --no-pub lib test`。
- **渲染要求**：`build/prism-implementation-renders/PR-01-tokens/`，至少 1 张组件拼版（浅/深）用于色板复核。
- **接续实施提示词**：> 先读 Spec S01–S05 与 `tokens.dart` 现状，确认色相出口方法（solid/strong/surface/track）与 `canonical` 间距；只补缺口，不改名。完成后跑 `test/design_tokens_test.dart` 并在实施记录 PR-01 行登记。

## PR-02 共用控件与表面收口

- **目标**：把内容卡、分组卡、弹层、按钮、分段、行、状态块全部切到 Prism 表面与形状，为页面票提供稳定积木。
- **前置依赖**：PR-01。
- **Spec 条款**：S05、S06、S08、S16.6。
- **必读文件**：`lib/src/design/components/module.dart`、`section.dart`、`page_bar.dart`、`top_bar.dart`、`sheet.dart`、`button.dart`、`icon_button.dart`、`chip.dart`、`chip_row.dart`、`period_controls.dart`、`period_header.dart`、`data_row.dart`、`fact_list.dart`、`disclosure.dart`、`selection_list.dart`、`date_range_sheet.dart`、`pull_down.dart`、`glass_surface.dart`、`components.dart`。
- **目标页面与组件**：上述组件；`lib/src/design/components/components.dart` 导出表。
- **实施范围**：`MileafModuleCard`/`MileafGroupCard` 统一 22 圆角 + `colors.surface` + 0.5 `cardBorder` + `MileafElevation.card*`；焦点卡 footer/卡头去玻璃；`MileafSheet` 顶角 28 + 拖拽条；按钮/圆钮命中区；分段选中胶囊去玻璃边（S08.2）；分组行 72 高。
- **禁止改变**：`glass_surface.dart` 的能力与四处玻璃白名单（S06.2）；底栏相关组件；`MileafGroupRow` 既有参数（只增可选参数）。
- **验收条件**：`grep -rn "MileafGlassSurface" lib/src/design/components` 只命中白名单四处；卡片描边 0.5、阴影 blur 10；widget 测试通过。
- **测试命令**：`tool/flutterw test test/design_tokens_test.dart test/navigation_bar_test.dart`；新增组件测试放 `test/` 对应文件。
- **渲染要求**：`build/prism-implementation-renders/PR-02-components/`，浅/深各一张组件拼版。
- **接续实施提示词**：> 只改共用组件，不改页面。严格按 S06 检查每张卡是否有模糊/高光；把 `MileafGlassSurface` 使用点收敛到白名单；改完跑组件测试并在实施记录登记 glass 使用点清单。

## PR-03 概览

- **目标**：把概览首屏按 S11 收口：薄荷焦点卡 + 期间行 + 趋势卡 + 「今天」段，并补齐状态/大字/渲染。
- **前置依赖**：PR-02。
- **Spec 条款**：S11、S02.5、S03.2、S04.2。
- **必读文件**：`lib/src/overview_page.dart`、`lib/src/overview_period.dart`、`lib/src/design/components/hero.dart`、`module.dart`、`metric.dart`、`period_header.dart`、`charts.dart`、`battery_arc.dart`、`test/overview_test.dart`、`test/overview_reading_test.dart`、`test/overview_visualization_test.dart`、`test/chromatic_intensity_render_test.dart`。
- **目标页面与组件**：`OverviewPage`（`overview_page.dart:70`）；页内 `_hero`、`_focusCard`、`_today` 段。
- **实施范围**：首轮已落（详见实施记录 PR-03 行）：焦点卡 metric 16/`energy`、续航 `range` 44、环 92/7、footer 电量历史 + `stateSince`、车况入口、趋势卡 `IconBadge` + 36 号 sky 里程 + ChipRow + 柱图、今天三指标移出焦点卡。剩：空/加载/错误三态与大字重排；`MetaPage` 段不动（归 PR-12）。
- **禁止改变**：概览数据口径、期间联动（`overview_period.dart`）、下钻目标页、`MetaPage`；不得恢复「今天三项」进焦点卡。
- **验收条件**：`test/overview_*_test.dart` 全绿；渲染四档 × 浅深 32 张；大字 200% 下焦点卡不溢出。
- **测试命令**：`tool/flutterw test test/overview_test.dart test/overview_reading_test.dart test/overview_visualization_test.dart test/overview_verification_test.dart`；渲染 `tool/flutterw test test/chromatic_intensity_render_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-03-overview/`，复用 `roots/{360-1,360-2,390-1,390-2}` 结构。
- **接续实施提示词**：> 先 diff 当前 `overview_page.dart` 与实施记录中 PR-03 已落项，不要重写已完成的 hero；只补状态、大字和渲染；改完必须重跑 32 张渲染并登记到记录。

## PR-04 行程列表

- **目标**：行程列表按 S12.1 完成 sky 焦点卡、按天分组与行程卡。
- **前置依赖**：PR-02。
- **Spec 条款**：S12.1、S12.2、S02.5。
- **必读文件**：`lib/src/drives_page.dart`、`lib/src/design/components/module.dart`、`metric.dart`、`period_header.dart`、`icon_badge.dart`、`test/drives_test.dart`、`test/drive_detail_test.dart`（只读参照）。
- **目标页面与组件**：`DrivesPage`（`drives_page.dart:27`）与页内卡片。
- **实施范围**：期间行；焦点卡（IconBadge route + 总里程 36 + 三列）；按天分组标题 18/600；行程卡（时间/里程/起终点竖排 route 图形/三列）；简化卡。
- **禁止改变**：行程排序、分页/加载策略、期间选择逻辑、行程下钻路由；不得把列表改成平铺表格。
- **验收条件**：`drives_test.dart` 通过；390/360 浅深样张；整卡点击命中 ≥72。
- **测试命令**：`tool/flutterw test test/drives_test.dart`；渲染同 PR-03 入口。
- **渲染要求**：`build/prism-implementation-renders/PR-04-drives/`。
- **接续实施提示词**：> 读 S12.1 与当前 `drives_page.dart` 卡片结构，先做焦点卡再改分组卡；保留现有 key 与测试断言，只在必要处新增语义 label。

## PR-05 行程详情与地图

- **目标**：行程详情按 S12.3 重排，并把地图卡/地图页切到 Prism 表面。
- **前置依赖**：PR-04。
- **Spec 条款**：S12.3、S12.4、S12.5、S06.1。
- **必读文件**：`lib/src/drive_detail_page.dart`、`lib/src/map/drive_map_page.dart`、`lib/src/design/components/map_frame.dart`、`module.dart`、`fact_list.dart`、`test/drive_detail_test.dart`、`test/drive_detail_reading_test.dart`。
- **目标页面与组件**：`DriveDetailPage`（`drive_detail_page.dart:29`）、`drive_map_page.dart:23`。
- **实施范围**：地图卡 240 + 圆角 22；摘要行；三列指标；曲线；明细表；地图页底部摘要浮层用不透明 surface；无轨迹降级。
- **禁止改变**：地图 provider / 底图来源 / 坐标契约；行程数据字段；地图页路由。
- **验收条件**：`drive_detail_test.dart`、`drive_detail_reading_test.dart` 通过；地图卡浅深样张；无轨迹时不抛异常。
- **测试命令**：`tool/flutterw test test/drive_detail_test.dart test/drive_detail_reading_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-05-drive-detail/`。
- **接续实施提示词**：> 保持地图组件契约不变，只改外壳与浮层材质；明细表用 `MileafFactList` 而不是自绘行；完成跑详情测试并登记。

## PR-06 充电列表

- **目标**：充电列表按 S13.1 完成 coral 费用焦点卡与充电卡。
- **前置依赖**：PR-02。
- **Spec 条款**：S13.1、S13.2、S02.5。
- **必读文件**：`lib/src/charging_page.dart`、`lib/src/design/components/module.dart`、`metric.dart`、`icon_badge.dart`、`soc_interval.dart`、`test/charging_test.dart`、`test/charging_rows_render_test.dart`、`test/charging_reading_test.dart`。
- **目标页面与组件**：`ChargingPage`（`charging_page.dart:74`）。
- **实施范围**：期间行；coral 焦点卡（金额 36 + 「9 次中 8 次」+ footer 已充入 + 缺费动作）；「最近充电」组 + 「查看全部」；充电卡（站名/DC-AC tag/SOC 条/三列）；补录动作。
- **禁止改变**：充电数据聚合、缺费统计口径、排序与分页、补录入口路由。
- **验收条件**：`charging_test.dart` 等通过；缺费卡不显示 ¥0.00；浅深样张。
- **测试命令**：`tool/flutterw test test/charging_test.dart test/charging_reading_test.dart test/charging_rows_render_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-06-charging/`。
- **接续实施提示词**：> 焦点卡金额用 `MileafNumber display` + coral `strong`；tag 用 mint 底；SOC 条复用 `soc_interval.dart`；完成后跑充电三组测试。

## PR-07 充电详情与缺费补录

- **目标**：充电详情与补录表单按 S13.3–S13.5 收口，保持只读边界。
- **前置依赖**：PR-06。
- **Spec 条款**：S13.3、S13.4、S13.5、S13.6。
- **必读文件**：`lib/src/charging_detail.dart`、`lib/src/charging_cost.dart`、`lib/src/currency.dart`、`lib/src/design/components/sheet.dart`、`button.dart`、`test/charging_detail_test.dart`、`test/charging_cost_test.dart`、`test/charging_missing_cost_test.dart`、`test/charging_cost_refresh_test.dart`。
- **目标页面与组件**：`ChargingDetailPage`（`charging_detail.dart:45`）、`_ChargingCostSheet`（`charging_cost.dart:179`）。
- **实施范围**：详情头/SOC 区间/三列/明细；补录弹层（金额、币种、备注、保存）；连续补录；错误就地提示。
- **禁止改变**：补录写入契约与显式启用开关、币种来源、金额校验；不得新增任何其它写入口。
- **验收条件**：`charging_detail_test.dart`、`charging_cost_test.dart`、`charging_missing_cost_test.dart` 通过；补录成功后详情刷新；禁用态无入口。
- **测试命令**：`tool/flutterw test test/charging_detail_test.dart test/charging_cost_test.dart test/charging_missing_cost_test.dart test/charging_cost_refresh_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-07-charging-detail/`（含补录弹层浅/深）。
- **接续实施提示词**：> 先确认写开关的判断位置，任何 UI 改动不得绕过；弹层用 `MileafSheet`；完成后把「缺费→补录→刷新」链路、测试与渲染图登记到记录。

## PR-08 统计总览

- **目标**：统计总览按 S14.1 完成头部卡与 2×2 专题入口。
- **前置依赖**：PR-02。
- **Spec 条款**：S14.1、S02.5、S10.1。
- **必读文件**：`lib/src/statistics_page.dart`、`lib/src/statistics_period.dart`、`lib/src/design/components/module.dart`、`charts.dart`、`icon_badge.dart`、`test/statistics_test.dart`、`test/statistics_embedded_topic_test.dart`。
- **目标页面与组件**：`StatisticsPage`（`statistics_page.dart:36`）与 `_StatisticsView`。
- **实施范围**：头部卡 `padding: 0` + sky 区；主读数 36；同期比较 + 查看对比明细；内部每日里程 compact 柱图；专题 2×2（plum/teal/mint/mutedPlum）；全部指标入口。
- **禁止改变**：统计期间逻辑、专题路由、`_LegacyStatisticsPage` 删除时机（本轮不删，除非用户另行授权）；不改聚合字段。
- **验收条件**：`statistics_test.dart`、`statistics_embedded_topic_test.dart` 通过；四专题卡不混色；浅深样张。
- **测试命令**：`tool/flutterw test test/statistics_test.dart test/statistics_embedded_topic_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-08-statistics/`。
- **接续实施提示词**：> 头部卡是唯一 `padding: 0` 的内容卡，内部用 16/14 两级内边；专题卡一卡一色相；不要动 `_LegacyStatisticsPage`。

## PR-09 统计专题

- **目标**：六个统计专题页按统一骨架收口，各自单色相。
- **前置依赖**：PR-08。
- **Spec 条款**：S14.2、S14.3、S14.4、S10。
- **必读文件**：`lib/src/statistics_usage_page.dart`、`statistics_charging_page.dart`、`statistics_conditions_page.dart`、`statistics_parking_page.dart`、`statistics_range_page.dart`、`statistics_insights_page.dart`、`test/statistics_usage_test.dart`、`statistics_charging_test.dart`、`statistics_conditions_test.dart`、`statistics_parking_test.dart`、`statistics_range_test.dart`、`statistics_insights_test.dart`、`statistics_all_metrics_layout_test.dart`。
- **目标页面与组件**：上述六个页面及其页内卡。
- **实施范围**：pageBar + 期间行 + 头部卡 + 图 + 明细/排行 + 空态；「全部指标」分段（总览/用车节奏/能耗/长期）与长表。
- **禁止改变**：各专题聚合口径、排序、分页（加载更多）、导出/下钻行为。
- **验收条件**：六组测试通过；每页只出现一个色相；「加载更多」行为不变。
- **测试命令**：`tool/flutterw test test/statistics_usage_test.dart test/statistics_charging_test.dart test/statistics_conditions_test.dart test/statistics_parking_test.dart test/statistics_range_test.dart test/statistics_insights_test.dart test/statistics_all_metrics_layout_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-09-statistics-topics/`，六页浅深至少各 1 张。
- **接续实施提示词**：> 一次只改一页，先统一骨架再上色；分页与排序不动；每页完成即登记，不要把六页并成一次大提交。

## PR-10 电量历史

- **目标**：电量历史页按 S15.1 收口，并与概览入口对齐。
- **前置依赖**：PR-03。
- **Spec 条款**：S15.1、S10.2、S10.4。
- **必读文件**：`lib/src/battery_history_page.dart`、`lib/src/battery_history.dart`、`lib/src/battery_history_chart.dart`、`lib/src/design/components/chip_row.dart`、`charts.dart`、`battery_arc.dart`、`test/battery_history_page_test.dart`、`test/battery_history_test.dart`。
- **目标页面与组件**：`BatteryHistoryPage`（`battery_history_page.dart:74`）。
- **实施范围**：摘要环/大数字；期间行；曲线 160 + 充电区间条；指标 `ChipRow(equalWidth)`；车况与固件入口；坐标轴统一沿用。
- **禁止改变**：电量采样与区间聚合、坐标轴对齐逻辑（已有统一提交）、入口路由。
- **验收条件**：两组测试通过；指标等宽；区间条与曲线对齐；浅深样张。
- **测试命令**：`tool/flutterw test test/battery_history_page_test.dart test/battery_history_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-10-battery-history/`。
- **接续实施提示词**：> 不要重做坐标轴与曲线算法；只改外观与指标排布；完成后核对概览 footer 入口文案与跳转一致。

## PR-11 车况与固件履历

- **目标**：车况页与固件履历按 S15.2–S15.3 收口。
- **前置依赖**：PR-10。
- **Spec 条款**：S15.2、S15.3、S02.1（climate）。
- **必读文件**：`lib/src/vehicle_detail_page.dart`、`lib/src/firmware_history_page.dart`、`lib/src/design/components/icon_badge.dart`、`fact_list.dart`、`data_row.dart`、`test/firmware_history_page_test.dart`、`test/overview_vehicle_entry_test.dart`。
- **目标页面与组件**：`VehicleDetailPage`（`vehicle_detail_page.dart:23`）、`FirmwareHistoryPage`（`firmware_history_page.dart:19`）。
- **实施范围**：车况标识行/环境指标（sand 底座）/固件当前版本卡/固件履历入口/只读说明；履历时间线（1.5 线 + 8 点 + 版本 17/600）。
- **禁止改变**：车况字段与胎压单位、固件版本来源、履历排序（最新在上）。
- **验收条件**：`firmware_history_page_test.dart`、`overview_vehicle_entry_test.dart` 通过；胎压异常只染 warning；浅深样张。
- **测试命令**：`tool/flutterw test test/firmware_history_page_test.dart test/overview_vehicle_entry_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-11-vehicle-firmware/`。
- **接续实施提示词**：> 车况页不加 hero，只用分组卡；履历用时间线而不是列表卡堆叠；完成后登记两页样张。

## PR-12 设置

- **目标**：设置页与外观/地图/币种/服务信息子页按 S15.4 统一。
- **前置依赖**：PR-03（`MetaPage` 同文件）。
- **Spec 条款**：S15.4、S08.6、S16.6。
- **必读文件**：`lib/src/settings_page.dart`、`lib/src/appearance_sheet.dart`、`lib/src/map/map_privacy_page.dart`、`lib/src/currency.dart`、`lib/src/overview_page.dart`（`MetaPage` 段 `:2299`）、`test/settings_navigation_test.dart`、`test/settings_render_test.dart`。
- **目标页面与组件**：`SettingsPage`（`settings_page.dart:20`）、`_AppearanceSheet`（`appearance_sheet.dart:22`）、`MapPrivacyPage`（`map_privacy_page.dart:165`）、`CurrencyPage`（`currency.dart:86`）、`MetaPage`。
- **实施范围**：两个分组 + 行 72；外观弹层三选一；地图/币种/服务信息子页 pageBar 与分组卡一致；无 hero 无域色。
- **禁止改变**：偏好存储键与默认值、币种列表、地图隐私设置语义；`MetaPage` 之外概览段不动。
- **验收条件**：`settings_navigation_test.dart`、`settings_render_test.dart` 通过；行高 72；浅深样张。
- **测试命令**：`tool/flutterw test test/settings_navigation_test.dart test/settings_render_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-12-settings/`。
- **接续实施提示词**：> 只改 `MetaPage` 段，避免与 PR-03 冲突；外观弹层用 `MileafSheet`；完成后跑两组设置测试。

## PR-13 连接·初始化·登录

- **目标**：首启链路（初始化/登录/连接管理/工作区）按 S15.5–S15.6 统一形态。
- **前置依赖**：PR-02。
- **Spec 条款**：S15.5、S15.6、S08.5、S08.6。
- **必读文件**：`lib/src/setup_page.dart`、`lib/src/session_pages.dart`、`lib/src/connection_page.dart`、`lib/src/connection_management.dart`、`lib/src/workspace_page.dart`、`test/setup_test.dart`、`test/session_test.dart`、`test/connection_management_test.dart`。
- **目标页面与组件**：`SetupPage`、`LoginPage`/`ConnectionPage`（`session_pages.dart`）、`ConnectionManagementPage`、`WorkspacePage`、`_VehicleSheet`。
- **实施范围**：初始化步进与主按钮；登录表单卡与就地错误；连接管理分组卡与动作；车辆切换弹层。
- **禁止改变**：初始化状态机、会话存储、连接探针逻辑、车辆切换行为；不得新增登录方式。
- **验收条件**：三组测试通过；错误不整页红屏；表单命中 ≥52；浅深样张。
- **测试命令**：`tool/flutterw test test/setup_test.dart test/session_test.dart test/connection_management_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-13-onboarding/`。
- **接续实施提示词**：> 先跑通现有初始化/登录测试再改外观；只改表面与排版，不改状态机；完成后登记样张与测试结果。

## PR-14 状态与空态统一

- **目标**：把状态四要素、骨架、空态、错误/离线、缺失中性色统一成组件与文案。
- **前置依赖**：PR-02。
- **Spec 条款**：S16、S01.7、S02.4。
- **必读文件**：`lib/src/design/components/state_view.dart`、`pull_down.dart`、`sheet.dart`、`lib/src/copy/`（文案）、`lib/src/design/semantic.dart`（`MileafStatusTone`）、`test/render_fonts_test.dart`。
- **目标页面与组件**：`MileafStateView`、`InlineBanner`、`MileafPullDown`、`MileafSheet` 及文案键。
- **实施范围**：四要素布局；骨架块色；错误/离线/空态变体；动作链接；文案键补齐（中文）。
- **禁止改变**：MG09 三要素语义与 `MileafStatusTone` 映射；既有文案守卫基线只许下降。
- **验收条件**：组件测试覆盖四变体；`test/render_fonts_test.dart` 通过；缺失态无彩色。
- **测试命令**：`tool/flutterw test test/render_fonts_test.dart`（新增组件测试放 `test/state_view_test.dart`）。
- **渲染要求**：`build/prism-implementation-renders/PR-14-states/`，四态浅深 8 张。
- **接续实施提示词**：> 先把四变体做成组件再让页面消费；文案必须是「为什么空 + 下一步」；不要在组件里写页面专属文案。

## PR-15 可访问性与大字

- **目标**：全站触控、语义、对比度与 200% 字号达标。
- **前置依赖**：PR-03…PR-14。
- **Spec 条款**：S17.1–S17.4、S03.4、S04.5。
- **必读文件**：`lib/src/design/layout.dart`、`lib/src/design/components/metric.dart`、`icon_button.dart`、`battery_arc.dart`、`test/a_accessibility*`（若有）、`test/overview_*`、`test/drive_detail_*`。
- **目标页面与组件**：全站可点元素与语义 label；`MileafMetricColumn`/`MetricStrip`、`BatteryArc`、图标按钮。
- **实施范围**：命中区审计；`Semantics` 增补；大字重排触发；对比度修正（只调 token 的 faint/muted 使用位置，不改色值）。
- **禁止改变**：既有语义测试断言、底栏标签 1.35 封顶、色板值。
- **验收条件**：200% 字号下四主页 + 详情页无溢出；语义测试通过；触控命中审计清单为空。
- **测试命令**：`tool/flutterw test test/overview_reading_test.dart test/drive_detail_reading_test.dart test/charging_reading_test.dart test/render_fonts_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-15-a11y/`，200% 字号样张 ≥4 张（浅深各 2）。
- **接续实施提示词**：> 先用渲染矩阵找溢出（200% 字号），再改组件；语义 label 用中文完整句；不要通过缩小字号规避溢出。

## PR-16 响应式与宽屏

- **目标**：320/360/390/560 四档布局稳定，宽屏内容居中。
- **前置依赖**：PR-03…PR-14。
- **Spec 条款**：S17.5、S04.4、S04.5。
- **必读文件**：`lib/src/design/layout.dart`、`lib/src/design/tokens.dart`（breakpoints）、`lib/src/overview_page.dart`、`statistics_page.dart`、`test/chromatic_intensity_render_test.dart`。
- **目标页面与组件**：`MileafBreakpoints`、`MileafLayout`、页面级 reflow 逻辑。
- **实施范围**：compact 下三列改堆叠；maxContent 居中；横屏单列；底栏净空随宽度不变。
- **禁止改变**：断点数值（compact 320/base 360/wide 390/maxContent 560）、卡片内部结构。
- **验收条件**：320/360/390 渲染无溢出；560 宽度内容居中；浅深样张。
- **测试命令**：`tool/flutterw test test/chromatic_intensity_render_test.dart`；`tool/flutterw test`。
- **渲染要求**：`build/prism-implementation-renders/PR-16-responsive/`。
- **接续实施提示词**：> 用渲染矩阵驱动，不要靠猜测加断点；每次只引入一个新档位验证；登记 320/560 样张。

## PR-17 图表统一

- **目标**：柱、线、环、区间、构成环与坐标轴在 Prism 参数下统一。
- **前置依赖**：PR-02。
- **Spec 条款**：S10、S01.5（色相出口）。
- **必读文件**：`lib/src/design/components/charts.dart`、`battery_arc.dart`、`soc_interval.dart`、`category_bars.dart`、`share_ring.dart`、`composition_bar.dart`、`lib/src/design/history_axes.dart`、`lib/src/design/tokens.dart`（`MileafChartMetrics`）。
- **目标页面与组件**：上述图表组件与坐标轴工具。
- **实施范围**：柱宽 10/圆角 4/槽位 0.6；线 2.6/点 4；环 92/7/track；区间条 8；坐标轴 3 刻度 + 4/4 虚线；选中柱 1.25 线 + 4.5 点；`showHeading` 生效。
- **禁止改变**：数据缩放与坐标轴算法、图表可点区域语义。
- **验收条件**：图表测试（`test/chart_marks*`、`test/chart_context_row*`）通过；`barMaxWidth==10`、`ringDiameter==92` 有断言。
- **测试命令**：`tool/flutterw test test/chart_marks_test.dart test/chart_context_row_test.dart`（文件不存在时以 `ls test | grep chart` 为准）。
- **渲染要求**：`build/prism-implementation-renders/PR-17-charts/`，柱/线/环/区间各浅深 1 张。
- **接续实施提示词**：> 参数只从 `MileafChartMetrics` 读取；不要在页面里传字号/线宽；完成后把四个组件的样张登记。

## PR-18 动效

- **目标**：按压、选中、折叠、弹层动效统一到 `MileafMotion`，并正确响应减少动效。
- **前置依赖**：PR-02。
- **Spec 条款**：S09、S17.6。
- **必读文件**：`lib/src/design/motion.dart`、`chip_row.dart`、`nav_bar.dart`（只读，冻结）、`sheet.dart`、`button.dart`、`pull_down.dart`。
- **目标页面与组件**：按压/选中/折叠/弹层的动效调用点。
- **实施范围**：统一时长曲线；按压 0.97；选中 1.04；减少动效归零；删除残余 `MileafPageEnter` 调用点。
- **禁止改变**：底栏镜片动效（1.06、navigationBlur），页面入场动画不得恢复。
- **验收条件**：reduceMotion 测试通过；无遗留 `MileafPageEnter` 使用（除定义处）。
- **测试命令**：`tool/flutterw test test/navigation_bar_test.dart test/liquid_glass_nav_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-18-motion/`，录制或关键帧截图 ≥4 张。
- **接续实施提示词**：> 只改动效参数与调用点；底栏文件只读；完成后 grep 确认无 `MileafPageEnter(` 调用。

## PR-19 收口与验收

- **目标**：全量回归、渲染矩阵、双轴审查与文档收口。
- **前置依赖**：全部。
- **Spec 条款**：S18.1–S18.3、S17.7。
- **必读文件**：`docs/implementation/prism-ui-redesign.md`、`docs/implementation/render-archive.md`、`docs/agents/history.md`、`test/chromatic_intensity_render_test.dart`、`tool/flutterw`。
- **目标页面与组件**：无新增页面；只做收口与记录。
- **实施范围**：`analyze`/全量 `test`/`format`/渲染矩阵；双轴审查（Standards + Spec）；实施记录与索引同步；history 追加。
- **禁止改变**：不得为通过而删除/跳过测试；不得改动底栏与业务硬约束。
- **验收条件**：analyze 无新增诊断（基线 1 条既有 info）；全量 0 失败；format 无变更；渲染图集齐全（roots/details/settings/authentication/statistics/sheets/vehicle/comparison，含 200% 字号与 560/700 宽样张）；记录与索引一致。
- **测试命令**：`tool/flutterw analyze --no-pub lib test`；`tool/flutterw test`；`tool/flutterw dart format lib test`；`tool/flutterw test test/chromatic_intensity_render_test.dart`。
- **渲染要求**：`build/prism-implementation-renders/PR-19-final/`，与 PR-03 首轮样张对比留档；三个 opt-in 入口：`test/chromatic_intensity_render_test.dart`、`test/prism_render_test.dart`、`test/prism_surfaces_render_test.dart`。
- **接续实施提示词**：> 先跑全量测试拿到基线，再做双轴审查；报告必须区分【代码事实】【已确认决定】【未确认建议】，并明确「最终视觉效果待用户评审」。

## 复用的会话提示词

> 你是 Prism 重构分包实施 Agent。开工前按顺序读：`AGENTS.md` → `docs/adr/0023-prism-ui-system.md` → `docs/specs/prism-ui-system.md` 的对应条款 → 本票 → `docs/implementation/prism-ui-redesign.md` 的票行。只改本票「目标页面与组件」列出的文件，公共改动交给 PR-02/14/17/18。收口三件事：`tool/flutterw analyze --no-pub lib test` 无新增、对应测试全绿、渲染样张入 `build/prism-implementation-renders/PR-xx-*/`，然后在实施记录登记状态与证据。禁止修改 `nav_bar.dart`、业务契约、`test/` 中他人票的断言。

## 交付规则

1. 一票一记录：在 [实施记录](../implementation/prism-ui-redesign.md) 对应行写状态、改动文件、测试结果、渲染目录、遗留项。
2. 命令入口只走 `tool/flutterw`；不绕过探针、不改 HOME/全局配置/原版 SDK。
3. 双轴审查：Standards（仓库规范、token 使用、命名）+ Spec（条款逐条对照）分开报告。
4. 样张必须覆盖 360/390、浅/深；新增 200% 字号覆盖要求见 PR-15。
5. 外部验收（真机/站点/底图/性能/整机）与本轮渲染互不替代；文档不得写「用户已验收」。
