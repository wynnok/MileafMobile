# 电光瓷实施说明与记录

2026-12-17 · [ADR 0024](../adr/0024-volt-ceramic.md) → [规格 V01–V12](../specs/volt-ceramic.md) → [分包与多会话提示词](../specs/volt-ceramic-tickets.md)

**VC-00…VC-12 已实施，工程回归通过，Flutter 图集已生成，待用户视觉评审。** 外部验收仍开放。底部 Tab Bar 冻结。最终工作区结果见文末 VC-12，前票记录保留当时的基线。

## 原型定位

关联会话「应用UI重构设计方案」`01a27d0d-88ba-7a33-b474-f8a1f2de6ac9`。在仓库根目录下打开 `build/mileaf-volt-ceramic-renders/prototype.html`，用左右键或 `?variant=S` 切换。每张页面图左浅右深。该目录和裁片依赖 `build/ox-s09-renders/capable/390-1/` 都是本机生成物，勿覆盖或入库。缺失时按规格实施，并注明无法与原图并排复核。

| 样本 | 文件 | 对照重点 |
| --- | --- | --- |
| S | `palette-board.png` | 基底、动作和七域，额外的焦点亮图形见 V03 |
| A | `overview.png` | 车况、续航、电量环、反白入口、今日与趋势的分层 |
| B | `drives.png` | 区间与里程、三列、路线与长地址 |
| C | `charging.png` | 费用覆盖、缺费、分类标签与 SOC |
| D | `statistics.png` | 同卡头尾、读数与选点、专题入口 |

## 状态表

| 票号 | 范围 | 状态 | 证据或先决条件 |
| --- | --- | --- | --- |
| VC-00 | 文档与现状核查 | 已完成（方案已确认） | ADR 0024 accepted；见下方自检与验证记录 |
| VC-01 | 色板与语义 | 已实施、已渲染，待评审 | VC-00 已核对，70/70 域值匹配，见下方 VC-01 记录 |
| VC-02 | 焦点、图标、控件 | 已实施、已渲染，待评审 | 已核对 VC-01 色板与全量日志。组件、四页和滚动样张见下 |
| VC-03 | 图表、环与 SOC | 已实施、已渲染，待评审 | 复核 VC-02、两项 SOC 失败及实绘像素，见下 |
| VC-04 | 概览 A | 已实施、已渲染，待评审 | 复核 VC-03 组件板与旧根页，见 VC-04 记录 |
| VC-05 | 行程 B | 已实施、已渲染，待评审 | 已核对 VC-03、VC-04 行程旧样张与全量基线，见 VC-05 记录 |
| VC-06 | 充电 C | 已实施、已渲染，待评审 | 已复核 VC-03、原型 C 与 VC-05 失败基线，见 VC-06 记录 |
| VC-07 | 统计 D | 已实施、已渲染，待评审 | 已核对 VC-03、原型 D 与 VC-06 基线，见 VC-07 记录 |
| VC-08 | 行程详情、地图、车辆与历史 | 已实施、已渲染，待评审 | 已核对 VC-04、VC-05 与 V11，见 VC-08 记录 |
| VC-09 | 充电详情与补录 | 已复核、已重出样张，待评审 | 已核对 VC-06、充电原型 C、V09/V11 与 V03–V06，见 VC-09 记录 |
| VC-10 | 统计专题 | 已实施、已渲染，待评审 | 已核对 VC-07、V10–V11、V04–V06 与五个专题页，见 VC-10 记录 |
| VC-11 | 设置、接入、状态 | 已实施、已渲染，待评审 | 已核对 VC-03、V04–V05、V11 与 S15–S16，见 VC-11 记录 |
| VC-12 | 集成、回归与评审 | 工程通过、已渲染，待用户评审 | 核心 32 张，完整图集 441 张，见文末 |

## VC-00 设计自检与交接

【代码事实】`design/semantic.dart` 的 `focused` 把普通文字带入焦点，`design/components/module.dart` 已能隔离 header 和 footer。先查所有 `MileafModuleCard.focused` 调用，特别检查在外层 context 已算好的颜色。概览有独立今日区，充电有缺费中性分支，统计总览主要在 `statistics_insights_page.dart`。底栏除了 navigation 系列还使用 `pressOverlay`，须检查共享值。上述路径相对 `lib/src/`。

【已确认决定】用户已确认电光瓷配色与焦点卡方案（ADR 0024 状态升级为 accepted），本轮仅完成 ADR/Spec/票据/索引同步，不进入 Flutter 代码实施。四页对应目标、浅深色值、图标、间距、材质、减少动效、禁用装饰与底栏边界已列入 V01–V12。底栏原型使用截图片段，不能证明 Flutter 滚动、取样和偏好回退正确。

### 色板复算

按 `test/support/color_math.dart` 的 sRGB 相对亮度公式，用 HTML 变量逐域计算。半透明前景先与实底合成，通道四舍五入到 8 位。表中是比值（对 1），仅展示两位小数，达标用未舍入数判断。控件线及双档取自同轮校验脚本。

| 组合 | 浅色 | 深色 | 判定 |
| --- | --- | --- | --- |
| 七域白字 / 实色焦点最小值 | 5.39 | 9.81 | ≥4.5 |
| 七域次文 / 实色焦点最小值 | 4.64 | 7.47 | ≥4.5 |
| 白字 / 焦点胶囊最小值 | 7.02 | 6.66 | ≥4.5 |
| 域文字 / 同域柔底最小值 | 5.14 | 8.00 | ≥4.5 |
| 图形 / 同域柔底最小值 | 3.44 | 5.80 | ≥3 |
| 控件边界 / wash | 3.27 | 3.74 | ≥3 |
| AC / DC 构成环两档 | 2.07 | 1.84 | ≥1.4，环另有文字与图例 |
| Mint 亮弧 / 原型轨道 | 2.80 | 3.96 | 浅色待修正 |

【未确认建议】V04 的浅色轨道白 16% 和提示条正文改用 text 属于工程修正建议。原型的浅色 24% 白轨道与亮弧对比不足，浅色状态字直接放在同色 10% 提示底上也不足。复核实际像素后在 VC-03、VC-11 分别记录最终选择。原型以外的二级页、横屏、200% 和动画仍待验证。

### 工作区检查（2026-12-17）

进入时 `main` 已有大量未提交的 Prism 代码、测试与文档。本轮仅改 Markdown。以下是当前工作区复测，不能沿用上轮全绿记录，也不能据此判断电光瓷实现质量。

| 检查 | 实测结果 |
| --- | --- |
| `tool/flutterw analyze --no-pub lib test` | 1 条既有 info，`test/apple_polish_ap10_test.dart:351:48`，退出 1 |
| 定向对比度和文案守卫 | 61 通过、2 失败。分段选中组合为 4.226∶1，`optical.dart` 含未登记 CJK 度量样本 |
| `tool/flutterw test --no-pub --reporter expanded` | 1521 通过、137 跳过、26 失败。包含上述两项，另涉及行程布局、充电兼容、统计大字、SOC 色、裸值守卫等 |
| 只读格式检查 | 330 文件，`design/components/chip.dart`、`design/components/state_view.dart`、`design/tokens.dart` 有格式差异（相对 `lib/src/`），未回写 |

各票开工先复跑相关失败，区分历史断言、代码缺陷和本票回归。业务异常单独记录，不能用视觉调整改变契约或扩大写权限。未达到零失败时不得标记工程收口。

**Standards**　新增 ADR 0024、规格、票据和本记录，更新三索引、AGENTS 与历史。沿用原型目录，不入库渲染物。**Spec**　按最后版本核对色板和四根页，原型值与适配建议分列。未改 Flutter，未出新图，未完成用户或外部验收。

## 实施验证与交接

先确认仓库根目录，定向测试按票据选择，收口执行以下检查。只格式化本票所有的改动，避免改写其他会话文件。

```sh
pwd
git status --short
tool/flutterw analyze --no-pub lib test
tool/flutterw test --no-pub test/chromatic_contrast_guard_test.dart test/apple_polish_copy_guard_test.dart
tool/flutterw test --no-pub
tool/flutterw dart format --output=none --set-exit-if-changed lib test
```

四页矩阵示例。先检查 CJK 字体与兄弟字重，缺失时参照 [PR-19 记录](prism-ui-redesign/PR-19-renders.md)。每票使用独立输出路径，opt-in 测试被跳过不能记为已渲染。

```sh
tool/flutterw test --no-pub \
  --dart-define=MILEAF_ROOT_MATRIX=true \
  --dart-define=MILEAF_RENDER_OUTPUT=build/volt-ceramic-implementation-renders/VC-12/roots \
  --dart-define=MILEAF_RENDER_FONT=build/prism-render-fonts/PingFangStyle-Regular.otf \
  test/chromatic_intensity_render_test.dart
```

二级页和状态按需复用 `test/prism_render_test.dart`、`test/prism_surfaces_render_test.dart`、`test/prism_states_render_test.dart` 和 `test/prism_p07_map_overlay_render_test.dart`，检查各入口实际开关。输出目录见 [归档政策](render-archive.md)。另外验证 320、560/700、横屏、长文本、滚动取样与辅助功能。单独登记 #11、#16、#17、真机、真实站点与上架状态。

后续在本页逐票追加记录，每个页面单列一行。票号、状态与上表同步，最后更新 `docs/agents/history.md`。

| 票号与页面 | 条款与改动文件 | 定向测试、全量结果与样张路径 | Standards（规范与守卫） | Spec（视觉与行为） | 偏差、阻塞、下一票 |
| --- | --- | --- | --- | --- | --- |
| VC-01 概览 | V02–V04，共享三文件见下 | 色阶与对比，`roots/*/概览-*.png` | 底栏和玻璃回退测试通过 | Mint 柔底，入口可见 | 实色容器 VC-02，弧轨 VC-03，页面 VC-04 |
| VC-01 行程 | 同上 | 分段与导航，`roots/*/行程-*.png` | 无页面裸色增量 | Sky 柔底、日期和三列保留 | 长地址和期间布局 VC-05 |
| VC-01 充电 | 同上 | Mint 双档，`roots/*/充电-*.png` | 未改 ADR 0007 资格或写入 | Coral 柔底，旧站点提示可见 | SOC 与兼容分支 VC-03/06 |
| VC-01 统计 | 同上 | 状态条与动作，`roots/*/统计-*.png` | 中性图表未继承焦点前景 | Sky 柔底头，失败说明和重试保留 | 大字与拼接卡 VC-02/07 |
| VC-02 概览 | V04–V06，hero、module、top_bar | 车况双入口、按压和滚动，`controls/light-390.png`、`scroll/概览-滚动玻璃-light.png` | 透明命中区和滚动后点击回归通过 | 组件板 Mint 实色，根页仍保留柔底与电量环 | VC-03 环、VC-04 页面 |
| VC-02 行程 | V04–V05，period_header、optical、icon_badge | 360/390 期间基线，`roots/360-1/行程-light.png` | 保留日期整段、右沿和朗读断言 | 记录图标 32/10/19，旧汇总仍用柔底 | VC-05 切换汇总、复核地址 |
| VC-02 充电 | V04–V05，chip、chip_row、icon_badge | 充电记录与地点图标，`roots/390-1/充电-dark.png` | 仅更新视觉断言，权限和补录不变 | AC、未知费用及旧站点提示保留 | VC-03 SOC、VC-06 费用分支 |
| VC-02 统计 | V04–V06，module、metric、period_header | 卡头、页脚、弹层、长标题，`controls/dark-390.png`、`roots/360-2/统计-light.png` | 中性页脚和弹层恢复卡外前景 | 拼接实色头在组件板验证，页面保留失败说明及重试 | VC-07 接入实色头并复核大字 |
| VC-03 概览 | V04、V06，battery_arc、charts、tokens | 亮弧与描边，charts/light-390.png | 实测弧轨达标 | 旧根页仍用柔底 | VC-04 切实色 |
| VC-03 行程 | V06，soc_interval | 82→18 与读屏，charts/dark-320.png | 端点不颠倒 | 详情复用，列表无改动 | VC-05/08 |
| VC-03 充电 | V06、V09，share_ring、soc_interval | 图例筛选及 roots/390-1/充电-dark.png | 权限不变 | 未知不画区间，构成按 AC/DC 排列 | VC-06/09 |
| VC-03 统计 | V06，charts | 末点、键盘、零与断线，charts/dark-390.png | 步进外沿可点 | 普通面钴蓝选点 | VC-07 接卡头 |
| VC-04 概览 | V07、V04–06，overview_page、hero | 264 定向通过，见 review.png、large-review.png、states-review.png、today.png | 入口、对比、文案与底栏通过 | Mint 实色、今日独立、五项切换 | 全量仍有 10 项既有失败，下一票 VC-05 |
| VC-05 行程 | V08、V04–05、V12，drives_page | 245 项定向通过，见 VC-05/review.png、states-review.png、states/zero-light.png | 横滑与分页隔离，底栏、文案与对比守卫通过 | Sky 实色、独立记录卡、长地址与跨日重排 | 组标题依 HTML 17，下一票 VC-06 |
| VC-06 充电账目 | V04–06、V09、V12，charging_page | 定向 271 通过，VC-06/states/{partial,zero,missing,composition}-*.png | 对比、文案、导航、动效守卫通过 | Coral 主值、覆盖、趋势、Mint 双档及已知分母 | 保留真实模块顺序，下一票 VC-07 |
| VC-06 最近、全部与缺费记录 | V09、S13、S17，charging_page | 同上，states/{partial-records,all-records,unknown,readonly-records,denied}-*.png 和缺费列表 | 查询截止、返回定位、单笔资格、403 与横滑不翻页通过 | 独立记录卡、SOC、方式与中性未知状态 | 表单本身交 VC-09，未验真实写权限 |
| VC-07 统计总览 | V04–06、V10、V12，statistics_insights_page | VC-07/states/{normal,incomparable,empty,zero,selected}-*.png，结果见下 | 对比度、文案、动效、底栏通过 | Sky 头与中性图表隔离，选日与下钻返回保留 | 参照图例增加高度，下一票 VC-08 |
| VC-07 专题入口 | V10、S14、S17，statistics_insights_page | states/selected-节奏-*.png、large-{节奏,补能}-*.png | 21 号读数，充入量与单位不拆，整卡可点 | 中性同行等高，150% 起单列，旧版和嵌入回归通过 | 保留费用覆盖与脚注，专题内页交 VC-10 |
| VC-08 行程详情 | V11，drive_detail_page、activity_timeline_section | 定向 197 通过、12 跳过，drive/details/行程详情-{light,dark}.png | Sky 实色只在里程存在时启用，缺里程回中性；底栏未改 | 里程 36、地图 240/降级 120、路线时间线与过程分段保留 | 无专属原型，按 V11 推导，下一票 VC-09 |
| VC-08 全屏地图 | V11，map/map_panel、drive_map_page | map/prism-p07-map-overlay-*.png 与 map/{card,full}-*.png 共 15 张 | 地图浮控为中性实底，无玻璃；四枚圆钮、归属与隐私路径通过 | 浮层、长地名、320×200%、速写、同意、失败、空轨迹均保留 | 样张使用模拟底图或路线速写，不计真实底图验收 |
| VC-08 电量历史 | V11，battery_history_page、activity_timeline_section | 定向 197 通过、12 跳过，vehicle/vehicle/电量历史-{light,dark}.png | 真实 0% 为有效 Mint，缺值回中性；断点、事件与返回定位通过 | 选中读数、四项系列、160/240 图表及离线中性标注保留 | 来源与时间口径未改变 |
| VC-08 车况与胎压 | V11，vehicle_detail_page | 同上，vehicle/vehicle/车况详情-{light,dark}.png | 电量/续航 Mint，气温胎压 Sand，里程与固件 Slate；无页面裸色 | 中性摘要、最近观测、环境历史、胎压图与来源说明保留 | 真机读屏与设备性能仍归 #16/#17 |
| VC-08 固件履历 | V11，vehicle_detail_page、firmware_history_page | 同上，vehicle/vehicle/固件履历-{light,dark}.png | Slate 分类徽章，进行中保留 Mint 状态语义；分页与返回不拖首屏 | 版本、时间、有效耗时、加载更多与数据说明保留 | 未改 API、权限、查询顺序或分页行为 |
| VC-09 充电详情 | V03–06、V09、V11–12、S13.3、S16–17，charging_detail.dart | 见下方复核，VC-09/detail/ 22 张 | 360 首屏功率图 ≥120、跨年长值、双入口、独立加载及重试回归 | Mint 电量、Coral 费用、未知中性、普通面钴蓝动作，横屏操作条与内容对齐 | C 仅提供记录卡参照，详情按 V11 推导 |
| VC-09 补录弹层 | V11–12、S08.6、S13.4–6、P14，charging_cost.dart | VC-09/sheet/ 16 张，form-matrix/ 116 张 | 测量输入边框、焦点与校验，模拟服务验证预检、单次写入、关闭和返回刷新 | 计费电量 Mint、预估金额 Coral、校验 error，键盘只避让一次 | ADR 0007 仅允许补单价，真实键盘与站点未验。下一票 VC-10 |

### VC-01 色值与前景角色 · 2026-12-17

【代码事实】接续已有未提交实现。核对 VC-00、原型 S/A/B/C/D、HTML、既有 16 张样张和本地测试记录。票内共享文件为 `lib/src/design/{tokens,semantic,theme}.dart`。沿用已有七域五档、Mint 构成双档、独立顶栏 lens、底栏专用色和 `focusCard(hue)`。本次补齐主按钮成对换档、深分段白 12% 描边、复选框必要边界及状态条文字动作反馈。测试沿用 `test/{chromatic_hue_token,chromatic_chart_hue,days_migration_color_guard}_test.dart`，补强 `test/{design_tokens,chromatic_contrast_guard}_test.dart`。

【已确认决定】VC-01 只提供角色。13 处页面焦点调用仍经过 `focused(hue)` 解析柔底和普通墨色，浅色链接沿用旧深蓝，避免一并切换外层预先计算的文字。VC-02 使用 `focusCard` 的 fill、text、muted、divider、rim、capsule、heroAccent，显式隔离无域、页脚及弹层。普通图标继续用 graphic。浅色警告图形用 #B35900，其在 canvas 上仅 4.438，旧页小字 `warning` 保留 #8A5C00（5.35）。状态条当前正文为 textSecondary。顶栏实际仍用 surface 玻璃，lens 留给 VC-02。底栏沿用原按压层、实色回退、玻璃与镜片，不参与这些调整。

#### 实测最低对比度

用 `test/support/color_math.dart` 对 Flutter 实际语义值逐层合成，按未舍入值判断。数值为相对 1 的比值，按域取各主题最低值。玻璃为文字区合成模型，覆盖黑白、动作色、七域实色背景及不透明回退。

| 组合 | 浅色 | 深色 |
| --- | --- | --- |
| 白字 / 实色 | Coral 5.393 | Mint 9.814 |
| 次文 / 实色 | Coral 4.642 | Mint 7.470 |
| 白字 / 胶囊，静态、按压 | Coral 7.019、7.564 | Sand 6.656、Mint 6.089 |
| 亮图形 / 实色 | Sky 3.808 | Coral 5.375 |
| 域文字 / 柔底 | Coral 5.142 | Coral 7.996 |
| graphic / 柔底 | Mint 3.437 | Plum 5.798 |
| 旧焦点链接 / 按压柔底 | Plum 5.057 | Teal 5.042 |
| 主按钮静态、按压（图文和底同时叠色） | 5.692、5.457 | 7.383、7.130 |
| 仅主按钮底叠色 | 6.164 | 7.639 |
| 状态条重试 / 按压、聚焦、悬停 | error 4.637 | warning 5.118 |
| 次文 / 按压玻璃 | 黑底上沿 5.589 | 白底受光 5.402 |
| 分段选中字 / 实底 | 钴蓝 5.692 | text 11.674 |
| controlBorder / wash | 3.266 | 3.739 |
| Mint 构成环 AC / DC | 2.067 | 1.843 |

原分段守卫把深色选中字按动作色计算（4.226），改验实际正文和实底，描边合成后 1.447，阈值仍为 1.4。日历按实际三种底验算，去除已停用的 72% 热力格假设。无域图表副色适配钴蓝后主次比为 1.443 / 1.480。新增测试复现浅转深 t=0.10 主按钮 4.280，改为按明暗同步取前景和底色，双向各 21 个采样点通过。状态条默认动作层在浅信息底按压仅 4.332，改用 4% 动作叠色。上述切换测试针对语义解析，未逐帧采集设备动画。

输出目录 `build/volt-ceramic-implementation-renders/VC-01/`。`focus.png` 为 Flutter 七域色样，演示成对颜色。`roots/` 为 360/390 × 100%/200% × 浅深四页 32 张，`scroll/` 为 390 首屏、滚动和车辆选择 16 张。已查看浅深、窄屏大字、滚动及选择器样本。样例数据、能力与原型不同，200% 下内容下移，保留滚动。未覆盖全套横屏、长文、二级页和设备动态取样。浅色环轨白 16% 仍待 VC-03 实绘。#11、#16、#17、真机、真实站点、上架及视觉评审未关闭。

#### VC-01 验证与双轴审查

- 核心三文件 95 通过。连同 chromatic_intensity_guard、days_migration_color_guard、navigation_bar、liquid_glass_nav、appearance_shell、chromatic_scale_guard 共 194 通过。对比度与文案合跑 66 通过、1 既有失败，`optical.dart` 的「行笺Ag」为中英度量样本，交 VC-02，未增加基线。
- 全量 1528 通过、137 跳过、25 失败。以 VC-00 同工作区全量日志按文件和测试名逐项比较，原 26 项仅分段对比失败消失，无新增失败。剩余含深色选中字旧断言、期间布局与度量（VC-02）、SOC 两项（VC-03）、概览间距、行程、充电兼容与切车、统计大字、车况、电量历史及裸值守卫。业务失败独立跟踪，不以改色修复。analyze 仅既有 `apple_polish_ap10_test.dart:351:48` info。只读 format 330 文件，既有 `chip.dart`、`state_view.dart` 仍有差异，票内文件已齐。
- **Standards**　复核后修复状态条按压对比度，补底栏玻璃边缘和按压值断言。改动限三份设计源文件、相关测试与记录，无新增诊断、测试失败或文案基线。工程未收口。
- **Spec**　V02–V04 票内角色通过，70/70 域值与规格匹配。实色焦点未应用到旧页面，正式组件、图表及各页留给后续票。下一票 VC-02，先核对深色选中字两处历史断言和度量守卫。

### VC-02 焦点容器与控件 · 2026-12-17

【代码事实】核对本地 S/A/B/C/D 和 HTML、VC-01 的七域角色、样张及 25 项失败。13 个页面调用仍有外层预先取色的路径。本票提供 `MileafModuleCard.focused(solid: true, hue: …)`。迁移时在卡内重新解析显式样式，说明用 `context.colors.textMuted`，图形用 `accentHero`，入口和状态分别用 `MileafFocusPill.action`、`.badge`。无域回退普通面，未迁移调用保留柔底。任意外层传入的 TextStyle 仍需页面票逐个核对。

- `lib/src/design/components/{module,hero,metric,period_header,optical}.dart` 负责局部主题、拼接、读数和度量。独立焦点 22 圆角、1 内边，普通面 0.5 内边，拼接只投一次普通影。插槽 footer 在主题外，路由捕获主题时恢复卡外值。大字读数降档，实色内最窄档仍超宽时可横滚。复用 `design/brand_mark.dart` 的产品名保留「行笺Ag」混排样本，度量合并实际继承样式。
- `components/{button,chip,chip_row,icon_button,icon_badge}.dart` 与 `design/{icons,tokens}.dart` 实现 48 主次按钮、40/3 分段、40 刷新、32 步进、22 标签与投影。焦点入口 15/13/13，间隔 5，横纵 10/5。徽章 13/600、10/4。控件按压缩至 0.97，减动效保留即时反馈。分段选中 180ms，同步切换明暗配色。分段读屏可点击。
- `components/{top_bar,page_bar,glass_surface,pull_down}.dart` 仅为两枚顶栏控件和下拉菜单使用 lens、模糊 18、0.5 lineStrong。顶栏滚动用 surface 遮罩，减少透明度、高对比或偏好未知用不透明面。共享滤镜入口的默认值、底栏调用与导航色保持原状。
- 测试修改 `test/{design_components,drives,a_charging,apple_polish_ap02,apple_polish_ap03,apple_polish_ap04,appearance_shell,chromatic_material}_test.dart`。新增 `test/support/text_baseline.dart` 和 `test/volt_controls_render_test.dart`。按 RenderBox 的实际约束和字体基线检查异字号同行。保留旧菜单的取样次数、回退和交互校验，材质断言按 V05 检查。

【实施选择与偏差】对照组件板中的路线、钱包、时钟、叶片、闪电、电池两排。1.75 描边配 19 图形在浅深模式下端点和内线更清楚，采用 32 底座、10 圆角、19 图形及 1.75 描边。新控件显式传值，导航和其余默认字形保留 1.5。视觉小控件外留 44/48 命中区，入口换行时卡高可超过 HTML。图板并列多个示例，业务页面按后续票分别接入。

样张在 `build/volt-ceramic-implementation-renders/VC-02/`。组件板开启真实阴影，使用 Inter 与本机 PingFangStyle Regular/Bold 回落。以实施验证命令的字体参数、输出目录 `VC-02/controls` 运行 `test/volt_controls_render_test.dart`。共 14 张，含 390 常态、按压、实色回退，320 双倍长标题、560/700 和 844×390 横屏。原四页夹具设置输出为 `VC-02/roots`，打开矩阵得 32 张，关闭矩阵另存 `VC-02/scroll` 得 16 张。已抽看两主题、四页、窄屏大字、宽屏、横屏、滚动与选车。长车名保留既有省略和长按查看。原型未覆盖这些适配状态。

#### VC-02 验证与双轴审查

- 最终 21 个定向文件 397 通过，含文案、对比度、材质、动效、尺寸、底栏、偏好、行程、充电图标及选车下钻。复现并处理了此前的 7 项失败，分别为期间头 3 项、深色选中文字 2 项、单位档位 1 项及 CJK 文案守卫 1 项。文案基线文件未改。
- 首轮全量发现滚动遮罩挡点击、独立分段选中动画归零、充电图标仍验旧规格。修正为遮罩忽略指针、仅在明暗切换时重建胶囊，按 19/1.75 和 graphic 校验充电记录与地点图标。复跑全量 1539 通过、139 跳过、18 失败。按文件与用例名对照 VC-01，新增失败 0。VC-01 本地日志末行为 1527 通过，与上方记录相差 1，通过数不作为归因依据。新增两个跳过项为另行执行的浅深组件渲染。
- 剩余 18 项均有历史记录。裸值守卫 3、概览 3、充电兼容与切车及账目 7、SOC 2、统计大字 1、车况与电量历史 2。充电切车用例仍有“时间与时区”点击未命中的历史警告。analyze 仅既有 `test/apple_polish_ap10_test.dart:351:48` info，只读 format 共 332 文件，余 `lib/src/design/components/state_view.dart` 一处既有差异。本票文件格式通过。
- **Standards**　独立审查发现主按钮和顶栏缩放影响命中范围，已将缩放限于视觉层，主按钮按下命中高度由 46.56 恢复为 48。基线测试改读实际渲染盒，并修正继承样式导致的 0.5 偏差。无新增诊断或守卫失败，底栏默认图标、材质、按压与偏好路径保持原值。仓库工程收口仍开放。
- **Spec**　独立审查发现中性控件继承反白及通用步进钮尺寸两项，已修正并补测。V04–V06 组件范围通过，图表内步进命中、电量环与 SOC 交 VC-03。业务页实色迁移和用户视觉验收待后续，未做设备逐帧、性能、真实站点、真实底图或上架验证，#11、#16、#17 保持开放。

#### VC-02 评审修正 · 车况详情

按原型 HTML 的 car 路径修正 `icons.dart` 的控件车形，车顶至轮底从 y=10.2–18.2 改为 y=5–19，保留入口 15 图标框和 1.75 描边。顶栏与 `overview_page.dart` 车况入口同步，底栏仍用原 1.5 路径。`hero.dart` 的焦点胶囊使用 1.45 行高，尾箭头按原型向文字收近 2，保留外层命中区。重出浅深样张，组件、车况入口、导航、玻璃和文案定向 93 项通过，三文件分析及格式通过。本次小修未重跑全量。

### VC-03 图表、环与 SOC · 2026-12-17

【代码事实】复核 ADR 0024、V03–V06、V09、Prism S10/S17、本地 A/C/D 和 HTML。沿用 VC-02 的 onSolid 边界，避免旧概览和充电详情误取亮弧。修改 lib/src/design/components 下 charts、battery_arc、soc_interval、share_ring 和 design/tokens.dart。柱线和图例取 graphic，选柱、1.25 竖线和 4.5 半径、2.5 描边空心点用钴蓝。非零网格 3/3，零线实线，参考线保留 1.5 与 4/4 或短横。三档刻度在高度不足时仅留两端。保留原面积填充并限制到 16%。步进视觉 32，命中按平台 44/48。区间两端分别限界，大字可换行。构成环小占比限制留缝，避免负扫角，图例同时朗读占比与操作。

【实施选择】组件板左 7、右 7.5，后者圆端更清楚，采用 92 盒、半径 40.5、描边 7.5，读数 25、单位 15、说明 12。大字优先完整百分比，说明放不下时由语义补充。浅色原型白 24% 合成 2.80，改白 16%，深色保留白 20%。Flutter 2× 实心像素取样并用 color_math 按未舍入值判断。浅深亮弧对轨道 #2E8B72 / #3B7163 为 3.266 / 3.957，Mint 对 wash 为 3.197 / 9.276，AC/DC 为 2.067 / 1.843，两档各对普通面均 ≥3。

样张位于 build/volt-ceramic-implementation-renders/VC-03/。volt_charts_render_test 使用上述字体和输出参数，charts/ 4 张覆盖 390 常态、320 双倍与浅深，实际查看后按充电页大字上下排重出。roots/ 四页矩阵 32 张，抽看四页。原型 30 天与夹具数据不同，柱宽按槽宽 60% 且上限 10。旧 a_overview_render_test 找不到「每日里程」，中止后使用现行矩阵，旧夹具单张不计入。未新增横屏、宽屏、设备读屏或逐帧验收。

- 修正 chromatic_chart_hue_test 的两条旧 SOC 预期，补反向、零、满值、缺测、极小占比与朗读。测试另含 chromatic_contrast_guard、charging_method_section、chart_marks、apple_polish_ap05、design_components、ui_ux_u03 和新增 volt_charts_render。首轮全量发现旧 76 环盒与灰色末点竖线断言两处，按 92 和钴蓝重验。定向 265 通过、1 跳过，含文案、底栏、动效和对比。全量 1547 通过、139 跳过、16 失败。与 VC-02 记录相比消除 SOC 2 项，余裸值 3、概览 3、充电 7、统计 1、车况与电量历史 2，未见新增。分析仅既有 apple_polish_ap10_test.dart:351:48 info。只读格式 333 文件仅 state_view.dart 有既有差异，票内 13 文件无差异。
- **Standards** 独立审查未发现本票新增违规。未改业务、底栏、文案基线或写入边界。工程未收口。
- **Spec** 独立审查未发现本票缺项，组件范围通过。根页实色接入、视觉评审和真机、真实站点、底图、性能、上架及 #11/#16/#17 保持开放。

### VC-04 概览 A · 2026-12-17

【代码事实】核对 ADR 0024、V07、Prism S03/S04/S10/S11/S17、原型 A 和 HTML、VC-03 组件板及旧根页。在 lib/src/overview_page.dart 有摘要时启用 Mint 实色局部主题，加载和失败保留原分支。车况与电量历史用公共反白入口，未知电量命中区补足平台高度。lib/src/design/components/hero.dart 仅为只读徽章增加可换行的次文，功率沿用 charging 且非空判断。大字在时间前换行，读屏保留原句。续航 44，电量环 92/7.5。驾驶里程沿用 Sky 32，比较句居中，卡头到读数 12。今天仍是趋势后独立中性卡。

【验证】test/ 下修改 a_overview、chromatic_overview、days_migration_spacing、apple_polish_ap07、apple_polish_ap08、overview_battery_entry、chromatic_intensity_render 七个 _test.dart。先复现概览三项旧失败，路线图标按 graphic、驾驶读数按 32 检验，实测卡头间距从 8 修到 12。入口左缘不变，图标内缩 10、文图间距 5。初跑发现窄屏大字时间旧断言失败，分别验证可见换行和完整语义。定向 14 文件 264 通过，含四个票据入口、五项切换、文案、对比、底栏、动效。最终全量 1553 通过、139 跳过、10 失败。余充电兼容、账目及切车 7，统计大字 1，车况和电量历史 2，均属 VC-03 已列问题。前次裸值守卫 3 项本次未复现，未改守卫，不归为本票修复。分析仅既有 apple_polish_ap10_test.dart:351:48 info，只读格式 333 文件仅 state_view.dart 有既有差异，票内 9 文件格式通过。

【样张与偏差】build/volt-ceramic-implementation-renders/VC-04/ 下 roots 四页矩阵 32 张，scroll 常态与滚动 16 张。上述命令输出改为本票 states，矩阵开关换为 --dart-define=MILEAF_OVERVIEW_STATES=true，11 组通过共 26 张。最后单独调整今天截图滚动位置并复跑状态和夹具分析。另有 6 张拼图，已查看 review（浅原型、浅实现、深原型、深实现）、states-review、large-review、today、layout、landscape。390 常态焦点约 358×225，占视口约 24.5%。双入口保留 44/48 命中，浅轨沿用 VC-03 白 16%。历史使用既有时钟字形。样例期间、记录时间、比较缺失及查看当天全部行程导致图表和首屏与原型不同。真实 Flutter 底栏、无系统状态栏的测试视口与 HTML 裁片不同。320/390 双倍纵排，560/700 与横屏居中，长日期可换行。

**Standards** 票内通过。未改底栏及共享色值、业务、权限、导航、ADR 0007 或文案基线。全仓尚未收口。**Spec** V07 本地实现和样张复核通过，待用户评审。未做设备读屏、动态逐帧、真实站点、底图、性能及上架验证，#11、#16、#17 保持开放。

### VC-05 行程 B · 2026-12-17

【代码事实】复核 VC-03 公共组件、VC-04 行程旧样张、原型 B 和 HTML。生产只改 `lib/src/drives_page.dart`。有统计总计时用 Sky 实色局部主题，期间徽章、日期、36 里程、单位与分隔线在卡内取色。统计不可用时保留中性缺失态和重试。按出发日分组，同日每趟独立中性卡，间隔 12，整卡可点。时刻 17、里程 22，跨日沿用站点日历且完整显示结束日期。地址不限行，空心圆与方块对齐各自首行，虚线随起点增高。电耗 Teal，时长和估算耗电中性。

【验证】改前 `a_drives`、`drives`、`owner_drill` 共 51 项通过。新增用例先复现汇总非实色和 320 宽跨日大里程溢出 9 像素。首轮全量 1550 通过、139 跳过、14 失败。其中 4 项为新增横滚区后，详情和地图测试查到多个滚动区。修改 `test/drive_detail_test.dart` 与 `test/prism_p07_map_overlay_render_test.dart` 的行程列表滚动定位，未改二级页。另复现横滑读数误触分页，已将加载更多限定到纵向滚动。修改 `test/{a_drives,drives,apple_polish_ap07}_test.dart`，保留首屏预算，按徽章中心、卡片内边和全卡命中检查。17 文件 243 通过，地图入口另 2 通过，含期间、日筛选、跨页返回位置、分页、动效、底栏、裸值、文案及对比。分析仅既有 `apple_polish_ap10_test.dart:351:48` info，只读格式 333 文件仅 `state_view.dart` 有既有差异，票内 7 个 Dart 文件格式通过。

【全量复跑】1554 通过、139 跳过、10 失败。首轮行程相关 4 项均消除，余充电切车、兼容与账目 7、统计大字 1、车况及电量历史 2，与 VC-04 记录一致，未见新增失败。工程尚未收口。

【样张与偏差】`build/volt-ceramic-implementation-renders/VC-05/` 下 `roots` 四页矩阵 32 张、`scroll` 常态与滚动 16 张。复用 `test/chromatic_intensity_render_test.dart`，上述矩阵参数换成 `--dart-define=MILEAF_DRIVE_STATES=true`，输出到 `VC-05/states`，10 组浅深共 20 张。已查看常态、长地址、大数字、跨日、空日、320 双倍、560/700、横屏和滚动，另有两张拼图。zero 是图表选中零行程日，无下钻。empty 模拟统计快照有值而按日请求返回空列表，保留「返回完整区间」。夹具为布局样本，汇总和列表独立提供，不作数据核账。

390 常态汇总约 358×184，占视口 20%。沿用公共路线字形和徽章，组标题按 HTML h3 17/600，较 Prism S12.1 的 18 小一档。保留耗电两位小数及每趟完整指标，未按原型省略昨天的明细。320/360 遵循 S17.5 优先两列，宽屏三列按可用宽度和读数实际宽度判断，150% 起单列，极宽读数可横滚。使用 Flutter 实际底栏，测试视口没有原型系统状态栏。

**Standards** 独立审查未发现硬性违规。已校准缺失读数的量宽档位，保留 S17.5 窄屏重排。未改共享 token、底栏、权限、接口、ADR 0007 或守卫基线。**Spec** V08 本地实现与样张复核通过，日期标题差异见上。待用户评审，未验真机读屏、真实站点、底图、设备性能或上架，#11、#16、#17 保持开放。

### VC-06 充电 C · 2026-12-17

【代码事实】核对 ADR 0024、V09、Prism S03/S04/S10/S13/S17、原型 charging.png 与 HTML、VC-03 实绘证据和 VC-05 旧站点样张。生产仅改 `lib/src/charging_page.dart`。扩展统计费用非空且有覆盖时、旧统计费用非空时启用 Coral 实色局部主题。零元仍是已知费用，已知次数为零即使合计返回 0 也回中性。旧站点不推算覆盖。费用缺失用中性读数，记录写「未记录」。部分缺费使用反白查询胶囊，全部缺费用中性卡上的钴蓝动作，均复用原查询校验和返回位置。

最近、全部、缺费共用整卡点击和独立补录入口。AC 图标与标签 Teal，DC Mint，未知中性。SOC 复用 VC-03 的 wash 底、8 高 Mint 区间及双端语义。趋势保持电量、次数 Mint 和费用、均价 Coral，选点钴蓝。构成环及图例沿用 AC 主档、DC 次档，VC-03 两档对比为 2.067 / 1.843，已知能量分母、未知说明和筛选不变。实看后修复均价旁注省略、长时长截尾、旧版进行中标签被撑宽。读数按实际宽度重排，极宽单值可横滑，分页只响应纵向拖动。

【测试文件】`test/{a_charging,charging,charging_expansion,charging_reading,charging_method_section,apple_polish_ap10,ui_ux_u06,charging_missing_cost_render}_test.dart`。改前两组复跑分别 145 通过 / 3 跳过 / 4 失败和 38 通过 / 1 跳过 / 3 失败。四项旧能力说明改为实际展开页尾来源，一项切车时区在展开后重新滚至可点击，两项旧图高按窄屏 92、宽屏 116 分验。新增零合计有无覆盖、标签和横滑分页回归。首轮发现入口语义合并、整卡内边断言及文案计数超限，均已修正。量宽后两个大字用例误选横向滚动区，已限定纵向。19 文件定向 271 通过、1 个可选渲染跳过，包含票据四入口、查询与返回、补录刷新、动效、底栏、对比与文案。分析无诊断，顺带修正 AP10 原有插值提示。只读格式 333 文件余既有 `design/components/state_view.dart`，本票 9 个 Dart 文件格式通过。

【全量结果】首轮 1563 通过、139 跳过、3 失败。增加横滑回归后最终 1564 通过、139 跳过、3 失败。与 VC-05 的 10 项相比，7 项充电失败均消除，未见新增失败。余 `a_statistics_test` 200% 单列与日期（VC-07），`battery_history_page_test` 零值与缺字段、`vehicle_detail_page_test` 车况与履历（VC-08）。工程尚未收口。

【样张与偏差】`build/volt-ceramic-implementation-renders/VC-06/` 下按本页矩阵参数生成 roots 32 张，去掉矩阵开关生成 scroll 16 张。相同字体与输出参数运行 `test/charging_missing_cost_render_test.dart` 生成 states 47 张，含浅深、320 双倍、360/390、560/700、横屏、长地点、旧版无补录能力与模拟 403。review 为充电矩阵和状态缩图。已实际查看首屏、滚动、构成、大字、宽屏、缺费和权限分支。390 常态扩展焦点约 358×177，占视口约 19%。沿用金额格式 ¥186.4、覆盖句式与公共钱包图标，保留「每日充电」在最近记录之前，查看全部沿用文字动作。缺费记录仍展示完整 SOC、电网用电和缺失说明。模拟趋势、地点与列表独立供数，样张不用于核账。

**Standards** 票内无新增诊断、守卫或基线放宽。未改底栏及共享 token、API、权限、导航、统计计算或 ADR 0007 写入范围。**Spec** V09 本地实现与样张核对通过，待用户视觉评审。真机读屏、设备性能、真实站点、底图、整机与 Grafana、上架未验，#11、#16、#17 保持开放。

### VC-07 统计总览 D · 2026-12-17

【代码事实】已查看 statistics.png 浅深原型与 prototype.html，复核 VC-03 的图表、VC-02 的局部主题和 VC-06 全量基线。生产只改 `lib/src/statistics_insights_page.dart`。复用 MileafModuleCard.focused 的实色头和中性 footer，卡头在局部主题内解析日期、趟数徽章、里程和查看对比明细。每日里程、当天全部行程、读数、步进和柱图沿用普通前景。默认字号下为下钻行保留命中高度，选中过零行程日时步进不跳位。无桶时用紧凑空态和刷新，零趟时卡头回中性。可比条件仍按 canCompare，样本不足、无参照、统计方式不同和缺少可比数据分别说明。

节奏、能耗、补能、长期用 Plum、Teal、Mint、Slate 底座和读数，缺失读数保持中性。补能将充入量提为主值，费用、覆盖次数、币种和不同截止日期保留。保留全部指标、旧版统计、能力缺失、嵌入导航与下钻返回。`statistics_page.dart` 的分派和旧版实现经核对无需改动。

【回归】修改 test/ 下 a_statistics、apple_polish_ap07、chromatic_intensity_render、statistics_all_metrics_layout、statistics_conditions、ui_ux_u09a 六个 _test.dart。改前复现 200% 日期拆段，实色期间头按整行可用宽度排版后原断言通过。AP07 按含图标的整个胶囊检查左对齐和换行。首次定向发现文案超限与滚动定位失败，复用词条、合并重复入口名并限定纵向滚动，未放宽基线。中途全量 1561 通过、139 跳过、8 失败，其中 5 项专题测试误选大字里程的横向滚动区，1 项为 kWh 不换行空格测试先于实现，另 2 项为 VC-08 已知失败。修正后 22 文件定向 277 通过、2 跳过。含票据三入口、零值、专题返回、当天查询与日期恢复、旧版、嵌入、动效、底栏、对比和文案。分析无诊断。只读格式 333 文件仅既有 state_view.dart 有差异，本票 7 个 Dart 文件无差异。

【渲染】`build/volt-ceramic-implementation-renders/VC-07/` 下 roots 四页矩阵 32 张，states 7 组浅深 30 张。按本页矩阵命令指定本票输出，状态组将矩阵开关换成 `--dart-define=MILEAF_STATISTICS_STATES=true`。一次并发渲染遇到 Flutter 临时资源清单缺失，单独重跑矩阵 4 组均通过。已查看常态、不可比、空桶、零日、选日、专题、320 双倍、560/700 和横屏。常态看 states/normal，28 日可与上月同期对齐，另有 27 日零值和 26 日选中。roots 的 3 月 30 日无法与 2 月对齐，保留原因及重试。夹具独立供数，仅作视觉验证。

【最终全量】1567 通过、139 跳过、2 失败。相对 VC-06 修复统计 200% 日期与单列，新增两项统计回归通过。仅余 battery_history_page_test 真实零值与缺字段、vehicle_detail_page_test 零度负温与履历两项既有失败，交 VC-08。未见新增失败，全仓尚未收口。

**Standards** 审查发现补能单位可能拆行，已改用不换行空格并补测。比较原因改读已解析的契约字段。底栏和共享 token、业务计算、权限、导航、API、ADR 0007 均未改动。

**Spec** 审查发现不可比原因过于笼统，已区分明确的口径差异和样本不足，其他缺失保留中性说明。V10 本地核对通过，待用户评审。专题内部另见 VC-10。真机读屏、动态逐帧、真实站点、真实底图、性能、整机与 Grafana 和上架未验，#11、#16、#17 保持开放。

#### 四根页一致性与遗留偏差

390 常态四页共用瓷白或石墨画布、中性内容卡与钴蓝操作。行程和统计按里程共用 Sky，统计仅头部着色。实际底栏保留，Flutter 测试视口无原型系统状态栏。

| 页面 | 焦点与一致性 | 原型差异及原因 |
| --- | --- | --- |
| 概览 A | Mint 车况，Sky 驾驶趋势 | 浅色环轨为满足对比度取白 16%，保留能力入口与状态时间 |
| 行程 B | Sky 汇总，中性行程记录 | 保留分组与完整指标，长地址换行，窄屏三列重排 |
| 充电 C | Coral 费用，Mint 补能 | 按站点能力展示覆盖和补录，保留每日趋势、旧版与币种说明 |
| 统计 D | Sky 头约 358×152，占 390×844 视口约 16.5%，中性图表和专题 | 使用原有「节奏」标题和 12 间距。参照线、图例、时长、比较与费用脚注占用高度，第二排专题需滚动。空桶与零行程日分别处理 |

### VC-08 行程详情、地图与车辆 · 2026-12-17

【代码事实】复核 ADR 0024、V11、Prism 既有 UI 规矩与当前代码。`build/mileaf-volt-ceramic-renders/` 只有 S/A/B/C/D 四根页原型，没有行程详情、全屏地图、电量历史、车况或固件的专属原型；本票按 V11 与既有 Prism 二级页结构推导。生产改动限于 `lib/src/drive_detail_page.dart`、`lib/src/battery_history_page.dart`、`lib/src/vehicle_detail_page.dart`、`lib/src/map/map_panel.dart` 和 `lib/src/activity_timeline_section.dart`。`map/drive_map_page.dart` 与 `firmware_history_page.dart` 已逐页核对，保留现有数据和交互路径。

行程摘要仅在 `distanceKm` 存在时使用 Sky 实色焦点，缺里程退回中性；卡内用局部主题解析文字、徽章和路线标记。地图卡正常高 240、降级高 120、圆角 22；全屏页底部摘要给出里程、时长与起终点，并保留长地名省略和 200% 字重排。地图浮控从玻璃改为 40 中性实底、`lineStrong` 细边和轻影，不再创建 `BackdropFilter`；四枚圆钮、底图归属、隐私同意、空轨迹、加载失败与路线速写全部保留。

电量历史的选中读数卡在有真实读数时使用 Mint 实色，真实 `0%` 仍是有效读数；选点为空时回中性。电池图标、读数和反白文字在局部主题内解析，四个系列分段留在中性 footer。断点、活动带、来源、观察时间、选点步进与往返定位未改。离线事件由 Coral 改为 Slate（`mutedPlum`），不再与费用/错误语义共用颜色。

车况摘要保持中性，电量与续航用 Mint，里程表用 Slate；最近观测、环境历史和胎压统一用 Sand，固件卡与固件履历用 Slate，进行中状态仍保留 Mint。温度负值与零度、单位紧贴、胎压无诊断说明、固件版本缺失、游标分页与返回后保留车况均维持原分支。

【回归】修改 `test/{drive_detail,map_platform,battery_history_page,vehicle_detail_page,chromatic_material,prism_p07_map_overlay_render}_test.dart`，新增按需渲染入口 `test/volt_vc08_map_states_render_test.dart`。改前复现电量历史真实零值/缺字段和车况旧空格断言两项既有失败；按 CP03 的 `68%`、`0%` 口径修正后通过。新增回归覆盖行程摘要有无里程、读数卡有效/缺值、车况三域配色、地图浮控无玻璃与四钮可点，以及离线事件中性色。旧全屏地图测试限定页面纵向滚动，解决多 `Scrollable` 定位失败，未放宽断言。定向十文件 `197` 通过、`12` 跳过（新增地图状态渲染入口在未指定输出时跳过）；对比度与文案守卫包含在内。`tool/flutterw analyze --no-pub lib test` 为 `No issues found`。本票 12 个 Dart 文件格式检查 `0` 变更；全仓只读格式仍仅 `lib/src/design/components/state_view.dart` 有既有差异，未改动。

【最终全量】`1572` 通过、`151` 跳过、`0` 失败。相对 VC-07 的 `1567` 通过、`139` 跳过、`2` 失败，本票修复两项既有失败并新增回归；跳过的 12 项是本票 opt-in 地图状态渲染入口。全仓当前无失败，外部验收仍未关闭。

【渲染】`build/volt-ceramic-implementation-renders/VC-08/` 中交付 23 张本票样张：`drive/details/行程详情-{light,dark}.png` 2 张，`vehicle/vehicle/{车况详情,电量历史,固件履历}-{light,dark}.png` 6 张，`map/prism-p07-map-overlay-{light-390,dark-390,dark-320-200}.png` 3 张，以及 `map/{card-ready,card-sketch,full-consent,full-sketch,full-failure,full-empty}-{light,dark}.png` 12 张。地图状态组由 `test/volt_vc08_map_states_render_test.dart` 指定 `MILEAF_RENDER_OUTPUT` 后生成。已实际查看上述浅深页面、浮层、地图卡与全屏状态。全屏同意/失败说明按现有布局位于地图内容下方，样张滚至状态区；没有改变滚动、返回或隐私交互。

【偏差】无专属原型，二级页按 V11 与既有结构推导；测试视口不含原型中的系统状态栏。地图卡和全屏底图使用 `FakeMapPlatform` 的纯色模拟平台，降级与路线示意使用 `RouteSketch`；这些都不能计入真实底图验收，#11、真实站点、真机读屏、设备性能、整机与 Grafana 复核及上架仍归外部 gate。

**Standards** 本票未改底部 Tab Bar、共享 token、API、权限、导航、业务计算或 ADR 0007 的缺失费用补录边界；地图浮控不再滥用玻璃，对比度、文案、底栏、动效与可访问性守卫通过。**Spec** V11 的 Sky/Mint/Sand/Slate 域色、焦点回退、地图中性实底、断点、来源、时间、事件、返回联动与降级分支本地核对通过，待用户视觉评审。外部 gate #11、#16、#17 保持开放。

#### VC-08 复核修订 · 2026-12-17

前述首轮结论以本节为准。原全屏摘要盖住适配、放大、缩小及降级操作。单独 MapPanel 的四钮计数和未传摘要的状态样张没有覆盖这一组合。扩展 prism_p07_map_overlay_render_test 后两例均复现失败。drive_map_page 与 map_panel 改用安全区内分区布局，摘要贴底、最多占可用高度 65%，超高滚动，地图控件靠右上。与 S12.4 的叠放方式有差异，目的是保留轨迹、归属和操作的可见区域。详情降级仍为 120。验证三钮回调、带摘要的失败重试和返回，320 双倍字号另验归属和按钮无重叠。新增 map/retry-light.png，重出地图和车辆样张。

电量与环境历史图改用 Mint / Sand 图形色和 V06 钴蓝空心选点。固件图标固定 Slate，进行中标签仍用 Mint，版本标题改为 17。S15.1 与 S15.3 仍有结构差异，保留原历史选点与四项指标、固件分页记录卡，未增设实时摘要、跨页入口或无来源的更新说明。没有单独的全屏摘要折叠开关，240/120 是地图状态切换。真实底图与真机待验。

Standards 本轮分析无诊断，格式仅既有 state_view.dart，底栏和业务接口未改。Spec 复核首次全量有一项大字地图失败，调整后默认字体两例通过，指定字体地图及材质等 40 项通过，车辆渲染 6 项通过。最终全量复跑 1572 通过、151 跳过、0 失败。

### VC-09 充电详情与补录 · 2026-12-17

【依据与范围】核对 VC-06 的记录卡和资格路径、VC-08 的二级页处理、ADR 0024、V01/V03–06/V09/V11–12、Prism S08/S13/S16/S17 和 ADR 0007。已查看 `build/mileaf-volt-ceramic-renders/charging.png` 和 `prototype.html` 的记录卡实现。C 只展示充电列表，详情与弹层无独立原型，按 V11 推导，保留摘要环、能力分支、曲线、地图和双入口。

**详情**　`lib/src/charging_detail.dart` 在有结束 SOC 或充入电量时使用 Mint 焦点，真实零值有效。去掉环下空标签留白。缺电量、未知类型、未记录费用均回中性，缺值无百分号或单位后缀。DC 用 Mint、AC 用 Teal。中性卡尾保留 8 高 SOC 条，充入 Mint、电网用电中性、已知费用 Coral，沿用 HTML 第 195 行的主次。有效温度读数和温度曲线用 Sand。普通面补录用钴蓝，可写时保留行内胶囊和固定动作。390 宽按实际读数宽度排三列，360/320 双列或单列，150% 起纵排，极端长数可横滑。长站名换行，跨日时间避免日期重复，跨年补年份，长明细移到第二行。固定操作区与内容同限宽。明细和曲线分别出加载文字与骨架，无快照失败用卡内 StateView，有快照保留内容与截至时间，404 可返回。

**补录**　`lib/src/charging_cost.dart` 保留共享贴边弹层、单价预检、取消丢弃、提交锁定、结果查询和成功后刷新。仅合资格记录可提交，GET 预检后 PATCH 只发 `unit_price`，未改版本判断、车辆/会话校验、计费算法及权限。未知币种仍提示按原账本填写。S13.4 中币种选择、备注与直接保存金额不适用。早期复核曾误用已替代的补录规格 §4–6，已按 P14、CP04 和 S08.6 恢复「单价（CNY/kWh）」、站点日历 DF5、先计费电量再预估费用及 19 号金额。空地点回退，预览不再嵌套卡片。复用输入主题，字 16，焦点钴蓝 2，错误 12。普通、聚焦和错误状态的实际边框均测至 52。详情背景不随键盘收缩，表单只消耗一次底部 inset。预检重试、403 重新检查、结果待确认查询仍为不同操作。

**复现与修正**　初版记录为全量 1580 通过、169 跳过、0 失败，专用样张 28 张。另开渲染矩阵暴露旧未知币种断言写死 CNY，已按实际币种分别校验。复核用例复现键盘双重留白、缺失值残留单位、宽屏对齐、320 跨年和长品牌行溢出 45/130，以及外框测试只测到 TextField 高 52、实际边线高 48 的问题。复核中双列调整一度使 360 功率图首屏仅余 56，已修正并保留 ≥120 检查。大字用例限定纵向滚动，未降低断言。中间出现的文案基线超限与导入前缀诊断已修复。VC-00 基线与本轮结果分开记录。

**测试与样张**　调整 `test/{a_charging_detail,charging_detail,charging_cost,charging_cost_render,apple_polish_ap13,ui_ux_u07}_test.dart`，保留 `ui_ux_u11_test.dart` 原 P14 断言。专用入口 `test/volt_vc09_charging_render_test.dart` 与 `test/charging_cost_render_test.dart` 使用模拟服务、PingFangStyle 字体及独立输出目录 `build/volt-ceramic-implementation-renders/VC-09/`。浅深抽查详情与费用明细、可写与旧站只读、缺电量、提交中、校验失败、重试、最大金额、键盘动作、长站名及 320/360/390/560/700/横屏。键盘为 viewInsets 模拟，图中留空区域对应系统键盘。全部图片仅在 build 下。

**最终验证**　全部通过 `tool/flutterw` 执行。充电详情、补录与返回刷新等 11 个文件定向 133 通过、4 跳过。对比、文案、裸值、材质、尺度、导航、底栏与动效 8 个守卫文件 110 通过。显式开启渲染后专用入口 20 项、表单入口 2 项通过，分别生成 38 与 116 张。全量 `test --no-pub` 为 1584 通过、171 跳过、0 失败，较初版多出的两项跳过为新增浅深渲染用例，已单独执行。`analyze --no-pub lib test` 无诊断。本票检查 10 个 Dart 文件格式均无变更，含恢复原断言的 U11。全仓 335 文件只读格式检查退出 1，仅既有 `lib/src/design/components/state_view.dart` 仍有差异，未改写。

**Standards**　本票未改底栏、共享 token 或组件、API、权限、导航和写入范围，未扩大文案基线。**Spec**　按上述原型可比项、响应式规则及 ADR 0007 核对，二级页视觉待用户评审。真机键盘、系统读屏、真实站点与底图、设备性能、整机与 Grafana 核对和商店上架未验证，#11、#16、#17 保持开放。下一票 VC-10，未开始。

### VC-10 统计专题 · 2026-12-17

【代码事实】复核 ADR 0024、V10–V11、V04–V06、仍有效的 Prism S10/S14/S17、统计总览原型 `statistics.png` 与现有路由。`build/mileaf-volt-ceramic-renders/` 只有统计总览 D，没有五个专题二级页的专属原型，专题按 V10/V11、现有业务结构及共享组件推导。生产改动限于 `lib/src/statistics_{usage,conditions,charging,range,parking}_page.dart`；`statistics_insights_page.dart`、`statistics_page.dart` 的分派、长表、旧版与嵌入路径未改。五个专题各保留原有唯一焦点、来源/口径/限制说明、筛选、分页、下钻及返回恢复；多系列、图表、明细表、比较面和空态继续使用中性内容卡。

焦点卡统一使用 `MileafModuleCard.focused(..., solid: ...)`：只在主值已知时启用对应域实色，焦点内文字、单位、分隔线和嵌套均价由局部主题解析为反白前景；缺失、无记录或空窗口回中性，不把未知染成域色。节奏 Plum、能耗 Teal、补能 Coral（图表电量/次数 Mint，费用/均价 Coral）、长期续航 Slate（数据图形/图例 Teal）、停放 Slate。自绘点图/折线/正负柱图改用域 `solid` 图形，钴蓝只表示当前选点（1.25 竖线、半径 4.5 空心点、描边 2.5），非零网格改 3/3 虚线、零基线保留实线，面积带沿用 16% 上限；停放柱宽取上限 10、槽宽 60%，状态分布在线改 Slate 实色，睡眠/离线维持中性纹理、未知维持空心描边。未新增页面裸色、渐变、辉光或玻璃，未使用额外焦点。

| 入口与页面 | 路由与改动文件 | 定向结果与浅深样张 |
| --- | --- | --- |
| 节奏 | 统计总览「节奏」；概览「用车专题」嵌入；`statistics_usage_page.dart` 焦点实色 Plum，缺失活跃天数回中性，日期格改行程域柔底，周柱改 Plum 实色 | `statistics_usage_test.dart`（含缺失/空态与浅深周柱）、`ui_ux_u09a_test.dart`；`renders/topics/节奏-{light,dark}.png`、`renders/embedded/节奏-嵌入-{light,dark}.png`、`renders/states/节奏-空区间-{light,dark}.png`、`renders/large/节奏-320-200-{light,dark}.png` |
| 能耗条件 | 统计总览「能耗」；`statistics_conditions_page.dart` 焦点实色 Teal，缺失组回中性；点图数据 Teal、选点钴蓝、虚线网格，补焦点头与图表头一致 | `statistics_conditions_test.dart`、`statistics_conditions_layout_test.dart`、`ui_ux_u09b_test.dart`；`renders/topics/能耗-{light,dark}.png`、`renders/states/能耗-缺样本-{light,dark}.png`、`renders/large/能耗-320-200-{light,dark}.png` |
| 补能 | 统计总览「补能」；概览页尾「充电统计」嵌入；`statistics_charging_page.dart` 焦点实色 Coral，焦点内有效均价随局部主题反白，缺费回中性；趋势/构成/事实/地点保持中性内容面与既有覆盖和限制说明 | `statistics_charging_test.dart`（含缺费中性）、`ui_ux_u09c_test.dart`；`renders/topics/补能-{light,dark}.png`、`renders/embedded/补能-嵌入-{light,dark}.png`、`renders/states/补能-缺费用-{light,dark}.png`、`renders/states/补能-空区间-{light,dark}.png`、`renders/large/补能-320-200-{light,dark}.png`、`renders/wide/补能-560-{light,dark}.png` |
| 长期索引 | 统计总览「长期」；`statistics_insights_page.dart` 既有中性分组卡与两入口 | `statistics_range_test.dart`、`statistics_parking_test.dart`；`renders/branches/长期索引-{light,dark}.png` |
| 长期续航 | 统计总览「长期」→「展开长期续航」；`statistics_range_page.dart` 有效月焦点实色 Slate、缺月回中性；折线/波动带/点 Teal，选点钴蓝，图例同步，非零网格虚线 | `statistics_range_test.dart`、`ui_ux_u09d_test.dart`；`renders/topics/长期续航-{light,dark}.png`、`renders/states/长期续航-缺月-{light,dark}.png`、`renders/large/长期续航-320-200-{light,dark}.png` |
| 停放观察 | 统计总览「长期」→「展开停放观察」；`statistics_parking_page.dart` 有效窗口焦点实色 Slate、无窗口回中性；正负柱与点 Slate、选中柱/竖线/空心点钴蓝，10px 上限柱宽，状态条在线 Slate + 中性纹理/空心未知 | `statistics_parking_test.dart`、`ui_ux_u09e_test.dart`；`renders/topics/停放观察-{light,dark}.png`、`renders/states/停放-无有效窗口-{light,dark}.png`、`renders/large/停放观察-320-200-{light,dark}.png` |
| 全部指标与旧版 | 统计总览「全部指标」→「原始统计指标」既有分组/旧版统计路径；未改数据与布局结构 | `statistics_all_metrics_layout_test.dart`、`statistics_insights_test.dart`、`a_statistics_test.dart`；`renders/branches/全部指标-{light,dark}.png`、`renders/branches/原始统计指标-{light,dark}.png` |

【回归与渲染】定向 21 个测试文件 232 通过、5 跳过（含上述统计测试、`ui_ux_u09a`–`e`，以及对比度、文案、强度、图表色相、材质、尺度守卫）。首轮全量 1581 通过、215 跳过、5 失败；5 项均为本票启用实色焦点后，旧的默认/横向 `Scrollable` 定位选中了可横滚读数，以及一处夹具日期取成缺日，已改用页面纵向滚动定位与真实首日断言，未删除断言、未改写数据或放宽守卫。最终全量 `test --no-pub` 为 1586 通过、215 跳过、0 失败。`analyze --no-pub lib test` 为 `No issues found`；全仓 `dart format` 336 文件仅既有 `lib/src/design/components/state_view.dart` 差异，本票 16 个 Dart 文件 0 变更。文案守卫基线未扩大。专用渲染入口 `test/volt_vc10_statistics_render_test.dart` 在指定字体与输出目录后 44 项通过，生成 `build/volt-ceramic-implementation-renders/VC-10/renders/` 下 44 张样张：`topics/` 10、`branches/` 6、`embedded/` 4、`states/` 12、`large/` 10、`wide/` 2；已实际查看五专题浅深、嵌入、缺样本/缺费用/缺月/空区间/无窗口、长索引、全部指标、旧版以及 320×200% 与 560 宽样张。

【差异与未验】专题二级页无专属原型，均按 V10/V11 推导；实色焦点卡沿用 V04 公共胶囊卡头，长标签自动换行。320×200% 下极宽读数由 `MileafNumber` 提供横滚完整读数，未裁数值或改动命中；夹具与原型样本日期、金额、车辆数据不同。保留嵌入时宿主的期间行以及原统计结构，未为贴合原型隐藏说明、异常或下钻。真实站点、真机读屏、真实底图、设备性能、整机与 Grafana 及商店上架未验证，外部 gate #11、#16、#17 保持开放。

**Standards**　未改底部 Tab Bar、共享 token/组件、API、契约、权限、导航、统计口径或 ADR 0007 写入边界；无新增裸色、渐变、辉光、玻璃或第二焦点。对比度、文案、强度、图表色相、材质、尺度与底栏相关回归通过。**Spec**　V10/V11 的五个专题焦点与域色、中性图表/长表/比较面、未知中性、来源/观察/限制说明、选点与统计总览/嵌入/旧版分支本地核对通过，待用户视觉评审；下一张可实施票据为 VC-11（前置 VC-03 已完成）。

#### VC-10 复核修订 · 2026-12-18

【代码事实】以本节为准。当前工作区已包含五个数据页 36 主值、大字降档、长期索引图标、缺月分位数中性回退、原始指标中性卡和扩展渲染夹具。对照 D 与 HTML，修正概览专题入口与统计索引的色相差异，能耗、补能卡头日期靠右。共享 icons.dart 调整时钟、叶片、电池及 1.75 描边闪电，底栏闪电仍走原 1.5 路径。charts.dart 仅给显式指定的折线增加颜色与虚线，statistics_page.dart 的净/毛与 AC/DC 各有对应线样，未知中性。statistics_insights_page.dart 复用标题表。state_view.dart 纵排提示图文间距改为 4，恢复大字正文宽度。更新 chromatic_overview、statistics、volt_vc10_statistics_render 测试。未改统计、导航或写入。

【样张】原表路径前缀 renders/ 换为 review/，位于 build/volt-ceramic-implementation-renders/VC-10/。48 例 64 张，含 topics/ 和 details/ 各五页浅深，branches/ 的长期索引、全部指标、原始统计指标、原始充电、驾驶-比较、充电-比较浅深，embedded/ 的节奏、能耗、补能、长期浅深，以及 states/、large/、wide/。抽看焦点、图例、页尾、缺月与索引。D 只定义根页，内页按 V11 推导。保留原统计名称和数据说明，模拟数据不用于核账。

**Standards** 复现并修正中文 106 行超过 105 和提示 279 小于 280。定向 231 通过、6 跳过。全量 1605 通过、226 跳过、2 失败，U10 有车与无车接入在 320 大字键盘下无法命中「设置口令并登录」，单跑复现，未验证改前归因。全仓分析余 map_privacy_page.dart:405 未用变量，格式余 connection_management、connection_page、design/typography、session_pages、setup_page 和 volt_vc11_settings_test 六文件。工程未收口。

**Spec** V10/V11 可比部分已复核，二级页无独立原型，用户评审与真机等外部验收仍开放。接入问题交 VC-11 复核。

### VC-11 设置、接入与状态 · 2026-12-17

【依据与范围】复核 ADR 0024、V04–V05、V11、仍有效的 Prism S15–S16，以及 `build/mileaf-volt-ceramic-renders/` 的 S 色板与 A–D 页。该目录没有设置、接入或状态专属原型；页面按 V11、共享组件和现有结构推导。核对并保留凭据遮蔽、键盘避让、错误恢复、服务信息、显式初始化、会话失效、连接原子替换及 ADR 0007 写入边界，底栏冻结。

**共用状态与弹层**　`lib/src/design/components/state_view.dart`：`InlineBanner` 正文从 `textSecondary` 改为 `text`，warning/error 图标继续走 `MileafStatusTone` 语义色；新增可选 `icon`，离线场景可传 `MileafIconName.offline`。`StateView` 加载态在传入 `title` 时显示可见文字，保持整页 56/16/28、卡内 24 与无动画骨架。`lib/src/design/components/sheet.dart`：浮动与贴边弹层统一 `surfaceRaised` 不透明实底；浮动样式保留四角 28、左右下 8 与 `sheetShadow`，移除 `MileafGlassSurface` 与 `BackdropFilter`；弹层不继承焦点主题。

**浅色警告与错误底实算**　按 `test/support/color_math.dart` 对实际 `InlineBanner` 容器叠色取像素同值，再用未舍入 sRGB 对比度判定。正文使用 `text` 后显著高于 4.5；状态图标保留语义色并满足图形 3.0。

| 组合 | 浅色 | 深色 |
| --- | --- | --- |
| warning 正文 / 自身 10% over surface | 16.22 | 13.50 |
| error 正文 / 自身 10% over surface | 15.99 | 14.54 |
| warning 图标 / 自身 10% over surface | 4.22（#B35900） | 9.46（#FFC94D） |
| error 图标 / 自身 10% over surface | 4.31（#D42A3B） | 5.96（#FF7382） |

**设置与外观**　`lib/src/settings_page.dart`：分组标题落实 S15.4 规定的 13/600；大字重排时右值完整换行，不再两行截断；分类底座仅保留在设置首页例外中。`lib/src/appearance_sheet.dart`：移除弹层内 `MileafGroupCard` 描边与阴影，改为 `MileafSelectionList(showDividers: true)`；保存中禁用选项并显示 `MileafProgressLine`；保存失败显示 `InlineBanner`、保留弹层供重试。

**地图设置**　`lib/src/map/map_privacy_page.dart`：清除 Key 确认由系统 `AlertDialog` 改为共享 `MileafSheet`，取消为次按钮、清除为 destructive 次按钮（error 前景与 close 图标）；状态图标改为普通 `textMuted`、待重启 `warningGraphic`、读取失败 `error`；减少动效时保存按钮不转圈，保留上方静态进度线。`lib/src/map/map_consent_sheet.dart`：非可点击的「高德隐私政策」静态标签改用 `text` 与 600，不再冒用动作蓝。

**连接、接入与会话**　`lib/src/connection_management.dart`：动作行大字保留副说明并自然增高，图标使用中性前景并移除数据色底座，禁用态保留不透明卡面与可读文字；HTTP 信任提示由 `SiteAddress.parse` 统一判断，兼容大小写与格式；减少动效时以静态进度线替代按钮转圈。`lib/src/connection_page.dart`：检查成功先展示状态句再给「登录此站点」；HTTP 警告图标改用 `warningGraphic`；减少动效时静态进度。`lib/src/setup_page.dart`、`lib/src/session_pages.dart`：登录、初始化、车辆读取共用加载文字；`VehiclePage` 加载时显示 `正在读取站点车辆` 与骨架，保留空态与重试；口令仍默认遮蔽、关闭建议并在提交前清空。主题切换沿用原 200ms 配置，减少动效分支不覆盖该全局时长，以维持冻结底栏动效和偏好回退路径。

| 页面与状态 | 路由与改动文件 | 定向与浅深样张 |
| --- | --- | --- |
| 设置首页 | 统一设置首页；`settings_page.dart` | `settings_navigation_test.dart`、`volt_vc11_settings_test.dart`；`pages/settings-{light,dark}.png`、`large/settings-{top,bottom}-{light,dark}.png`、`wide/settings-{light,dark}.png` |
| 外观弹层 | 设置 → 外观；`appearance_sheet.dart` | 保存成功、保存中禁用、失败重试；`sheets/appearance-{light,dark}.png`、`sheets/appearance-error-{light,dark}.png` |
| 地图设置 | 设置 → 地图；`map_privacy_page.dart`、`map_consent_sheet.dart` | Key 遮蔽开关、清除取消/确认、待重启与读取失败；`pages/map-{saved,warning,failed,privacy}-{light,dark}.png`、`sheets/clear-key-{light,dark}.png` |
| 站点连接 | 设置 → 站点连接 → 编辑；`connection_management.dart` | HTTP 信任、取消清除草稿、键盘避让与保存；`pages/connection-manage{-edit,-http}-{light,dark}.png`、`keyboard/connection-manage-{light,dark}.png` |
| 接入、登录与初始化 | 连接 → 登录 → 初始化；`connection_page.dart`、`session_pages.dart`、`setup_page.dart` | 失败重试、成功登录入口、会话失效与口令遮蔽；`pages/{connection,connection-error,connection-success,login,login-error,login-expired,setup,setup-error}-{light,dark}.png`、`keyboard/{setup,setup-action,login}-{light,dark}.png` |
| 会话车辆与共用状态 | 车辆加载/空/错；`session_pages.dart`、`state_view.dart`、`sheet.dart` | 加载文字与骨架、空态、错误重试、禁用、离线状态条与减动效检查；`states/vehicle-loading-{light,dark}.png`、`pages/vehicles-{empty,error}-{light,dark}.png`、`states/board-{light,dark}.png`、`states/reduced-motion-checking-{light,dark}.png` |

**验证**　全部通过 `tool/flutterw` 执行。票据六文件（五入口 + 新 `volt_vc11_settings_test.dart`）定向 `50` 通过；九个共享/守卫文件（对比、文案、材质、状态、AP03、AP13、地图 Key、壳体）`180` 通过。另修复 VC-11 所有的 `test/ui_ux_u10_test.dart` 窄屏流程测试，等待键盘后的布局稳定并断言初始化主操作完整位于模拟键盘上沿上方。旧 `chromatic_shell_test.dart` 中清除 Key 的 `AlertDialog` 视觉断言已按 S16.6 更新为 `MileafSheetFrame`，未放宽语义。专用渲染入口显式开启后 `7` 项通过，最终复核图集输出于 `build/volt-ceramic-implementation-renders/VC-11/review-2026-12-18/` 下 `62` 张：`pages/` 36、`sheets/` 6、`keyboard/` 8（含输入与提交动作）、`large/` 4、`wide/` 2、`states/` 6。`analyze --no-pub lib test` 无诊断；VC-11 定向 Dart 文件的只读格式检查 `0` 变更。全量 `test --no-pub` 最终复跑为 `1607` 通过、`226` 跳过、`0` 失败；较 VC-10 的 `1586/215/0` 增加 `21` 通过、`11` 跳过（包含两个新增 opt-in 渲染入口的默认跳过），无新增失败。文案守卫基线未扩大。

**实际查看与偏差**　已查看设置首页浅深、320×200% 与 700 宽，外观弹层浅深与失败态，地图已保存/待重启/失败/隐私展开/清除弹层，连接管理与 HTTP 编辑、键盘编辑，接入初始/错误/成功，登录错误/会话失效/键盘，初始化错误/键盘与提交动作，车辆加载/空/错，状态板浅深与减动效检查态。独立复核发现并修正 S15.7 偏差：连接管理动作行最初复用了彩色底座，最终换为中性图标；设置分组标题最初沿用 15pt，最终改为 13/600。还撤回曾尝试的全局减动效主题时长覆盖，避免影响冻结底栏。U10 流程最初因输入后立即定位造成测试时序不稳，现等待布局稳定并断言完整 CTA 位于模拟键盘上沿上方，有车/无车两条流程通过。无专属页面原型，按 S 色板与 V04–V05/V11 推导；浮动弹层按 V05 改不透明实面，较旧 Prism R28 玻璃不同并已同步测试；确认弹层以次按钮 error 前景承载危险动作，未新增红色主按钮变体。应用没有独立网络连通探测，离线仅作为共享 `InlineBanner` 能力与状态板样例呈现，不虚构离线状态。键盘图为 `viewInsets` 模拟，空白区对应系统键盘；地图样张使用 `FakeMapPlatform` 的「高德地图」模拟提供方，不含真实凭据。

**Standards**　底栏结构、配色、材质、尺寸、动效、偏好回退及共享解析值未改；未改 token/theme/语义色源、API、权限、导航、统计口径或 ADR 0007 写入边界；未新增装饰渐变、辉光或玻璃。对比、文案、材质、状态与壳体守卫通过，文案基线未扩大。**Spec**　V04 正文 `text` 与语义图标实算、V05 无额外玻璃、S06.5 弹层无嵌套卡、S16.6 确认使用共享弹层、V11 中性分组/钴蓝主动作/error 危险操作/键盘避让/凭据遮蔽/错误恢复/加载空错离线禁用重试，以及 V12 的 320/390/700、200% 与浅深检查均通过本地核对，待用户视觉评审。真机键盘与读屏、真实站点、真实底图、设备性能、整机与 Grafana、上架未验，#11、#16、#17 保持开放。下一票 VC-12。

### VC-12 集成、回归与评审 · 2026-12-18

**结论**　工程回归通过。最终视觉待用户评审。真实环境与上架未验。工作区原有 169 项改动，含未跟踪的前票文件，以开工时的文件为基线，不能把相对 HEAD 的全部差异归给 VC-12。未提交、推送或部署。

#### 前置与集成修正

- 核对 VC-01…VC-11 状态、逐票验证记录和对应本地出图目录。VC-01…03 提供七域五档、局部反白、控件和图表，VC-04…07 已接入四根页，VC-08…11 已覆盖详情、专题、车辆、地图、费用和接入。VC-00 的 26 失败、VC-10 复核的两项 U10 失败及地图警告本次全量未复现。VC-11 的 1607 通过、226 跳过、零失败为比较基线。
- VC-01/02/04 共 12 个页面文件、13 处 `MileafModuleCard.focused` 调用。组件测试撤去临时参数后 3 项失败，原构造器仍会走 Prism 柔底。现在 `design/components/module.dart` 依据焦点类型和非空 hue 判定实色，`design/semantic.dart` 统一生成局部前景。概览骨架和错误态不传色域，缺值、无域、拼接页脚、同级卡及弹层保留页面主题。移除 `design/tokens.dart` 废弃焦点色，保留导航专属色和按压层。检查显式前景与页面裸色，页面透明占位仅见路线空心端点和时间线未选中底，无页面十六进制裸色。充电双分支与补录资格仍在。
- VC-01/11 新增双向主题测试，浅转深 t=0.15 时普通卡注释仅 4.1501∶1。中性 surface 改与文字同档切换，`connection_management.dart` 的 Material 行关闭二次色面动画，与设置行一致。使用 `support/color_math.dart` 按两个方向各 21 帧检验普通卡及七域主次文、注释叠色，均达 4.5。未改全局主题时长或导航插值。此检查不覆盖设备合成器的每一帧。
- VC-05 真实像素复现 360×844、200% 浅色行程首屏选中标签 4.3056∶1。蓝底延伸到镜片下方。`drives_page.dart` 在大字下使用 `design/components/metric.dart` 的可选同行布局，三项仍纵排带分隔，单项宽度不足时读数整组换行，保留语义与缩放。相同样例复测 5.6541∶1。底栏未改。
- VC-12 测试改动（均在 test，文件名省略 `_test.dart`）包括 design_components、chromatic_hue_token、chromatic_intensity_guard、chromatic_contrast_guard、chromatic_chart_hue、volt_charts_render、volt_controls_render、chromatic_intensity_render、charging_missing_cost_render、liquid_glass_nav_render。保留柔底彩度约束，实色另验合成对比。复用充电覆盖夹具和底栏采样器，四页断言单焦点和真实导航，从焦点定位纵向滚动，补齐充电滚动。首轮旧站点及日历未对齐样例由专门分支覆盖，主矩阵使用可比较期间与有覆盖次数的账目。

#### 逐页对照与图集

本机根目录为 `build/volt-ceramic-implementation-renders/VC-12/`，打开 `index.html` 分组看原图。`review/compare.png` 左原型右 Flutter，按 A/B/C/D 排列。查看 S 色板、四页原型与 HTML，并检查矩阵、滚动图和扩展图缩略总览。另核对大字行程、长地址、车辆弹层和图表。图集不入库，后续清理 build 会移除。每组以测试数据独立出图，日期、车辆、数值、权限和系统栏与 HTML 不同，不用于跨页对账。

| 页面与条款 | 代码路径（相对 lib/src，省略 .dart，含核对未改项） | 证据及结果 |
| --- | --- | --- |
| 色板与控件 V02–06 | design/{tokens,semantic,typography,components} | components/ 14、charts/ 4。保留自绘图标、22 圆角、16 内边和控件实底，图表按可用槽宽与选点绘制 |
| A 概览 V07 | overview_page | OVERVIEW/ 26。Mint 头、两个入口和独立今日卡。浅环白 16% 取代原型 24% 以保证亮弧对比，保留参考线和当日下钻 |
| B 行程 V08 | drives_page | DRIVE/ 20。Sky 区间、三项指标与路线。保留完整第二条记录、分页和节奏图，窄屏及长地址换行 |
| C 充电 V09 | charging_page 两处 | charging/ 57。Coral 费用、覆盖与缺费入口。金额按现有格式 ¥186.4，保留每日趋势，最近记录后移。另见 AC/DC、未知、构成、地点、零费用、全缺、只读、403 |
| D 统计 V10 | statistics_insights_page | STATISTICS/ 30。Sky 头与中性图表共壳，保留比较参考线、原因、专题说明，第二排可能需滚动。空区间不造读数 |
| 行程详情与地图 V11 | drive_detail_page、map/ | secondary/details、full-*、card-*、prism-p07-*。示意、授权、无轨迹、失败和归属保留，绿色底为模拟平台 |
| 电量历史、车况、固件 V11 | battery_history_page、vehicle_detail_page、firmware_history_page | secondary/vehicle。核对 Mint 历史、车况分组、固件时间线及来源 |
| 充电详情、费用 V09/11 | charging_detail、charging_cost | vc09/ 38。摘要和 SOC、已记录、只读、键盘、校验、提交、重试。仅模拟站点，不写真实账目 |
| 节奏、能耗、补能 V11 | statistics_{usage,conditions,charging}_page | vc10/topics、embedded、large、wide。Plum、Teal、费用 Coral，图表与长表中性 |
| 长期、续航、停放、全部指标和兼容 V11 | statistics_{range,parking,insights}_page、statistics_page | vc10/ 共 64，含 branches、states、details。长期分流、Slate 读数、缺月、空区间及旧版保留 |
| 设置、外观、币种、服务、车辆与日期选择 | settings_page、appearance_sheet、workspace_page | secondary/settings、sheets、scroll/选择车辆-*。分组及弹层使用中性前景，未继承焦点白字 |
| 地图设置、连接管理 | map/map_privacy_page、connection_management | vc11/pages、sheets。遮蔽、确认、清除、错误与重试，未使用真实 Key |
| 连接、初始化、登录、会话、共用状态 | connection_page、setup_page、session_pages、design/components/state_view | vc11/ 共 62，含模拟键盘、车辆加载空错和减动效。secondary/ 共 68，含概览失败、行程空态与专题入口 |

#### 验证与双轴审查

- 所有 Flutter 命令使用 `tool/flutterw`。分析 `analyze --no-pub lib test` 无诊断。全仓只读格式首查两处差异，既有 typography 输入样式仅调格式，本票 design_components 同步格式化。复查 338 文件零变更。文案基线目录无修改。
- 定向 21 文件显式载入字体后 365 通过、零跳过，涵盖对比度、文案、裸值、尺度、布局、材质、颜色、底栏、动效、外观、完整流程、行程和连接管理。全量 `test --no-pub -r expanded` 1608 通过、226 默认跳过、零失败，新增 1 项主题回归，未见新增失败。全量后只移除无引用的 accentFocus 旧常量并更正 battery_arc 注释，再跑分析、格式和七文件守卫（191 通过）。见 guards-final.log、full.log、final-tokens.log、analyze.log、format.log。
- 按上方示例的输出和字体参数启用渲染，Inter 三字重与 PingFangStyle Regular/Bold 分族，字体验证 5 通过。矩阵 roots/ 32，关闭矩阵得 scroll/ 18，三组 MILEAF_{OVERVIEW,DRIVE,STATISTICS}_STATES 各自单开。另跑 charging_{missing_cost,rows}、prism 系列与 volt_vc08_map_states、volt_vc09/10/11、volt_controls、volt_charts、liquid_glass_nav 对应 render 测试。选定出图入口 181 项通过、零跳过，441 张 Flutter PNG，拼图另计。核验索引链接、PNG 文件头尾和矩阵 2× 分辨率。
- **Standards**　通过本地检查。底栏 nav_bar 与 navigation_material 相对 HEAD 零差异，解析值、几何、按压、镜片、实色、减透明度和减动效由现有守卫核对。按 L04 像素规则，32 个首屏和 8 个滚动位置的标签最低分别 5.2286、5.5569，图标最低 4.5434、5.3993。原始值见 review/nav-contrast.json，按未舍入值判定。无新增装饰玻璃、渐变、辉光，无 API、契约、写入、权限、导航和统计口径改动。独立审查提出的重复解析已消除。
- **Spec**　V01–V12 本地核对通过。独立审查发现的中性面中间帧已修复。320、360、390、560、700、横屏、200%、长文、缺值、失败及下钻按上述样例复核。宽屏保留居中单列，大字允许增加滚动。未穷举任意滚动位置、超长真实数据、系统字体或辅助设备组合。
- **交接**　VC-12 为最后一票。用户待评审四页、二级页与大字密度，尤其是 C 的模块顺序和 D 的首屏信息量。真机、键盘和读屏、真实站点、真实底图 #11、设备性能 #16、整机与 Grafana #17、商店上架分别待验。未关闭外部事项，未自动进入其他任务。

## 2026-12-18 · VC-10 长期同页复核

【已确认决定】按 V11.1 接续此前的「长期索引」。概览嵌入和统计下钻共享同一阅读顺序，原始统计、独立专题和返回目标保留。

| 页面 | 实现与验证 |
| --- | --- |
| 概览 → 长期 | 保留期间控件与全部指标。320 宽、200% 深色回归覆盖两图、单导航和页尾技术详情可触达。 |
| 统计 → 长期 | 直接读取已声明的两项能力，进入前不预取。单滚动列限宽 560，顶部 8，段间 24。有效续航优先使用 Slate 焦点，缺月时由有效停放接替。 |
| 续航、停放与页尾 | 保留独立刷新、错误重试、步进、停车记录分页。按类别合并说明，标明各自指标，展开后可查精确区间、时区和来源。 |

- **Standards**　审查发现空态说明缺失及状态值重复判断，已统一状态判断，使用原查询生成说明。文案复用公共术语，基线未变。宽屏复测两图宽度与左线，沿用公共组件和色域。
- **Spec**　审查发现无记录或样本不足时无法切换月窗，已补齐 6/12 个月切换和回归。两种空态均保留技术详情。VC-10 长期相关测试 17 项通过，浅深、缺月、无有效停车窗口、320 宽 200% 及页尾样张见本地 `build/long-observations-renders/`。数据来自模拟夹具，真机、真实站点和用户视觉评审仍待确认。
- **验证**　AP12b 单能力矩阵通过，24 张样张位于同目录 `single/`，与 VC-10 的 20 张合计 44 张。全量测试复跑 1611 通过、226 跳过、0 失败。文案守卫通过，格式检查 338 文件零变更。应用和测试静态分析无诊断，全仓分析在私有目录 `creator/` 的 connection_capture_test.dart 报 MemoryTrustStore 未导出、未定义，按工作区约定未修改。
