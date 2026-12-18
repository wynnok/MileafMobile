# 行笺 Prism 全量 UI 规格（Prism UI System）

> 2026-12-17 接续说明：[ADR 0024 电光瓷](../adr/0024-volt-ceramic.md) 已由用户确认（`accepted`，待代码实施）。实施 VC-01…VC-12 时，[电光瓷规格 V01–V12](volt-ceramic.md) 优先覆盖本规格 S01–S02 的取色、S03–S10 明列的组件差异及 S11–S16 的色面应用；其余未列条款继续以本规格为准。

本规格是 ADR 0023 的条款化落地文本：现行视觉的唯一取色与形态依据。前代规范（ADR 0016 图标秩序、0017 鲜明度、0018 焦点与玻璃、0019 内容色面、0021 天蓝与薄荷）的继承与替代关系见 §S18.4。

- 日期 2026-12-16；状态 **accepted（工程口径）**：色板、字体、间距、形状、材质、图表与页面结构已由用户任务书授权 + 原型最终评审参数确认（[ADR 0023](../adr/0023-prism-ui-system.md)）。最终视觉效果仍待用户评审，评审前不得在任何文档写「用户已验收」。
- 条款前缀 **S**，编号 S01–S18 与 §1 索引一一对应，**只增不改、不重排**；同一条款内以「条款号.序号」细化（如 S04.3），新增细则在同一条款末尾追加。
- 配套：[Tickets PR-00…PR-19](./prism-ui-system-tickets.md)、[实施记录](../implementation/prism-ui-redesign.md)、[原型与评审参数](../adr/0023-prism-ui-system.md#工程推导)。
- 冲突时以本规格为准；本规格未写的继续沿用前代条款（[chromatic-language](chromatic-language.md)、[visual-hierarchy](visual-hierarchy.md)、[owner-experience](owner-experience.md)、[ui-ux-refinement](ui-ux-refinement.md)、[days-matter-migration](days-matter-migration.md)）。
- 证据分级沿用仓库约定：**【代码事实】指当前 `lib/` 已存在的实现；【已确认决定】指用户授权或原型评审结论；【未确认建议】指本文提出、尚待用户或后续评审确认的细节。**

---

## 1. 条款索引

| 条款 | 主题 | 主要落点 |
| --- | --- | --- |
| S01 | 色彩体系（Light/Dark 全色板 + Flutter 转换） | `lib/src/design/tokens.dart`、`semantic.dart` |
| S02 | 业务语义映射（数据域 ↔ 色相 ↔ 色面） | `semantic.dart`、各页面读数 |
| S03 | Typography（角色、字号、字重、数字纪律） | `tokens.dart`、`typography.dart` |
| S04 | Layout（间距、页面边距、分档、大字重排） | `tokens.dart`、`layout.dart` |
| S05 | Shape（圆角与胶囊、图标底座） | `tokens.dart` |
| S06 | Material（内容面、焦点面、玻璃白名单、阴影与描边） | `semantic.dart`、`components/module.dart`、`glass_surface.dart` |
| S07 | Iconography（网格、尺寸、语义、图标底座） | `icons.dart`、`components/icons.dart`、`icon_badge.dart` |
| S08 | Controls（胶囊、分段、圆钮、动作链接、表单） | `components/chip*.dart`、`button.dart`、`icon_button.dart` |
| S09 | Motion（时长、曲线、按压、减少动效） | `motion.dart` |
| S10 | Charts（柱、线、环、刻度、下钻） | `components/charts.dart`、`battery_arc.dart`、`soc_interval.dart` |
| S11 | 页面级设计 A：概览 | `overview_page.dart` |
| S12 | 页面级设计 B：行程列表 / 行程详情与地图 | `drives_page.dart`、`drive_detail_page.dart`、`map/drive_map_page.dart` |
| S13 | 页面级设计 C：充电列表 / 充电详情与缺费补录 | `charging_page.dart`、`charging_detail.dart`、`charging_cost.dart` |
| S14 | 页面级设计 D：统计总览 / 六个专题 | `statistics_*.dart` |
| S15 | 页面级设计 E：电量历史 / 车况 / 固件履历；设置；连接·初始化·登录 | `battery_history_page.dart`、`vehicle_detail_page.dart`、`firmware_history_page.dart`、`settings_page.dart`、`setup_page.dart`、`session_pages.dart` |
| S16 | 状态设计（加载 / 空 / 错误 / 离线 / 缺失 / 大字 / 深色） | `components/state_view.dart`、`pull_down.dart`、`components/sheet.dart` |
| S17 | 可访问性与响应式 | `layout.dart`、`semantics`、渲染矩阵 |
| S18 | 验收标准、保留范围、与历史规范差异 | tickets、`tool/flutterw` |

阅读顺序建议：先 S03–S10（系统层），再读对应页面的 S11–S15，最后 S16–S18（验收）。

---

## S01 色彩体系

**S01.1 基础色面（Light / Dark）**。全部色值以 `MileafPalette` 为唯一 {代码事实} 出口；页面与组件只能通过 `context.colors` 读取语义角色。

| 语义角色 | Light | Dark | 用途 |
| --- | --- | --- | --- |
| canvas | `#F3F6FA` | `#0A101A` | 页面底色 |
| surface | `#FFFFFF` | `#151B26` | 内容卡、分组卡、白色焦点卡 |
| surfaceRaised | `#FFFFFF` | `#1B2431` | 浮层、菜单、需要抬起的卡 |
| hero | `#FFFFFF` | `#151B26` | 非彩焦点卡（无业务色时） |
| text | `#0F172A` | `#F1F5F9` | 正文与标题 |
| textMuted | `#475569` | `#B4C0D0` | 次级说明、单位、期间 |
| textFaint | `#59697D` | `#A4B2C6` | 三级注释、读数头日期 |
| textOnAccent | `#FFFFFF` | `#0A101A` | 实心按钮文字 |
| accent | `#1D4ED8` | `#7BB8FF` | 动作语义（现行 Prism 蓝） |
| accentStrong | `#1D4ED8` | `#7BB8FF` | 可点文字、选中胶囊前景、下钻链接 |
| accentPressed | `#1D4ED8` | `#7BB8FF` | 按压态 |
| accentSoft | `#EAF2FF` | `#1A3150` | 选中底、信息条底 |
| txt / 说明用 secondary | `#475569` | `#B4C0D0` | `textSecondary` 是 `textMuted` 的别名 |
| reference | `#64748B` | `#8B98AB` | 图表参考线、中性标记 |
| warning | `#9A6700` | `#F5C451` | 数据异常、Key 失效 |
| error | `#DC2626` | `#FF8A8A` | 失败、破坏 |

**S01.2 分隔线、描边与阴影**

| 角色 | Light | Dark | 规则 |
| --- | --- | --- | --- |
| line | `#1E3353` @11%（`0x1C1E3353`） | `#CEE6FF` @14%（`0x24CEE6FF`） | 发丝分隔线、卡描边 0.5 |
| lineStrong | `#1E3353` @20%（`0x331E3353`） | `#CEE6FF` @24%（`0x3DCEE6FF`） | 需要更强界线的表格、分段 |
| cardBorder | 同 `line` | 同 `line` | 内容卡 0.5 描边（`MileafColors.cardBorder`） |
| cardShadow | `0x06253455`（约 2%） | `0x2E000000`（约 18%） | `MileafElevation.card*`：offset(0,3) blur 10 |
| scrim | `0x590A101A`（35%） | `0x80000000`（50%） | 弹层遮罩 |
| skeleton | `0x101E3353` | `0x12F1F5F9` | 骨架块 |
| pressOverlay | `0x0D0F172A` | 同名 overlay | 按压反馈 |
| accentFocus | `0x991D4ED8` | 同 | 焦点环 |

**S01.3 控件轨道与选中态**：分段轨道 `segmentTrack` Light `#E8EDF5` / Dark `#212D3E`；选中胶囊 `segmentSelected` Light `#FFFFFF` / Dark `#36475F`（[已确认决定] 原型 `.dark .chosen` 的档位，比轨道亮一档；深色选中文字用 `text` `#F1F5F9`，浅色选中文字用 `accentStrong` 行动蓝）；分段描边 `segmentBorder` Light = `controlBorder` `#7A8390`（仅深色保留 0.5） / Dark `#4A5A72`；控件边线 `controlBorder` Light `#7A8390` / Dark `#737D87`。

**S01.4 数据色相（MileafHueRamp）**。七个色相，每个色相固定 8 个出口：`graphicLight/graphicDark`（图形）、`textLight/textDark`（文字）、`cardLight/cardDark`（色面）、`focusLight/focusDark`（焦点面，数值现与 card 相同）、`trackLight/trackDark`（轨道）、`marker`（描边记号）。

| 色相 | 语义 | graphic L/D | text L/D | card·focus L/D | track L/D | marker |
| --- | --- | --- | --- | --- | --- | --- |
| sky | Journey 行程/里程 | `#1080C2` / `#55BCF5` | `#0369A1` / `#7DD3FC` | `#E7F4FE` / `#122B41` | `#BFDCF2` / `#1E3B55` | `#7DD3FC` |
| mint | Energy 电量/充电 | `#059669` / `#48D6A3` | `#047453` / `#6EE7B7` | `#E6F9F1` / `#102E27` | `#B9E6D5` / `#245545` | `#6EE7B7` |
| teal | Efficiency 电耗/能效 | `#0B7C84` / `#5CD6D1` | `#087077` / `#76E1DD` | `#DCF5F4` / `#143638` | `#B3DEDB` / `#1B4A4C` | `#76E1DD` |
| coral | Cost 费用/账目 | `#C2410C` / `#FDBA74` | `#B83D09` / `#FDBA74` | `#FFF1E6` / `#36231B` | `#F6D5BE` / `#4A3324` | `#FDBA74` |
| plum | Rhythm 节奏/规律 | `#7045B9` / `#C3A6FF` | `#7045B9` / `#C3A6FF` | `#F0EAFE` / `#302748` | `#D8CBFA` / `#3F3560` | `#C3A6FF` |
| mutedPlum | Neutral 长期观察 | `#5A6879` / `#94A3B8` | `#475569` / `#B4C0D0` | `#EDF1F6` / `#1B2431` | `#D8E0EA` / `#2B3646` | `#94A3B8` |
| sand | Climate 温度/环境 | `#B45309` / `#FCD34D` | `#92400E` / `#F5C451` | `#FDF6E7` / `#332A1B` | `#EBDBB4` / `#43371F` | `#FCD34D` |

**S01.5 Flutter 转换说明**（给实施 Agent 的直接口径）

1. 原始色值只允许写在 `lib/src/design/tokens.dart` 的 `MileafPalette`；页面与组件禁止 `Color(0x…)` 裸值、禁止 `Colors.*`、禁止 `Theme.of(context).colorScheme` 直取。
2. 8 位十六进制转 Flutter 常量：`#RRGGBB` → `Color(0xFFRRGGBB)`；带透明度 `#AARRGGBB` → `Color(0xAARRGGBB)`，其中 AA 为百分比 × 255 取整（11%→`1C`、14%→`24`、20%→`33`、24%→`3D`、35%→`59`、50%→`80`、88%→`E0`、90%→`E6`）。
3. 运行时需要叠色时用 `.withValues(alpha: .x)`（禁止 `withOpacity`，本仓库已迁移到 `withValues`），且只用于遮罩、按压、轨道等瞬时层，不用于定义语义色。
4. 深浅色切换只在 `MileafColors.light/dark` 构造器中解析；组件禁止自行判断 `Theme.of(context).brightness` 后选色，除非该组件只有材质差异（如底栏）。
5. 色相出口必须走语义方法：`MileafHue.solid(colors)`（图形）、`.strong(colors)`（文字）、`.surface(colors)`（色面）、`.track(colors)`（轨道）、`.onSurface(colors)`（色面文字）；禁止手写 `isDark ? … : …`。

**S01.6 面积与彩度纪律**：大面积（页面底色、内容卡）只用中性色与 `surface`；高彩度只允许出现在 ≤32×32 图标底座、读数、环、柱、tag 与小面积色面上。焦点卡（hero）每屏最多一张，且全屏只允许一处 40 号以上彩色读数。

**S01.7 缺失与未知**：未记录 / 未知 / 缺失的数值与状态**禁止使用任何彩色**，一律 `textSecondary` 中性色 + 文案说明（继承 MG02/MG09）。费用缺失只能用 coral 的「补录」动作链接，不得把缺失值染成警告色。

---

## S02 业务语义映射

**S02.1 数据域 → 色相**（全站唯一映射，禁止页面自定义）：

| 数据域 | 色相 | 典型读数与图形 | 禁止 |
| --- | --- | --- | --- |
| journey（行程、里程、驾驶） | sky | 行程里程、总里程、里程柱、路线 | 用 sky 表示费用或电量 |
| energy（电量、电池、充电） | mint | 电量百分比、续航、充电功率、SOC 条、电量环 | 用 mint 表示普通行程 |
| efficiency（电耗、能效） | teal | Wh/km、电耗列、效率专题值 | 用 teal 表示费用 |
| cost（费用、账目） | coral | 金额、已记录费用、补录动作、费用专题 | 表示能耗 |
| climate（温度、环境、胎压） | sand | 温度、空调、胎压与车况环境项 | 表示主读数 |
| dwell（停放、长期观察、中性统计） | mutedPlum | 停放时长、长期专题、无业务色的次级块 | 用在焦点卡主读数 |
| rhythm（节奏、规律、时间分布） | plum | 用车节奏、时段分布、日程条 | 用在费用与电量 |

**S02.2 语义别名**：页面读数优先用 `MileafDataDomain.<域>.hue` 解析，其次 `MileafHue.<色相>`；同一页面同一域只允许一个色相。`MileafDataDomainTone` 当前映射 {代码事实}：journey→sky、energy→mint、efficiency→teal、cost→coral、climate→sand、dwell→mutedPlum。

**S02.3 动作色与数据色分离**：可点文字、选中胶囊前景、下钻链接、实心按钮只用 `accent/accentStrong`（Prism 蓝 `#1D4ED8` / `#7BB8FF`），不得用 sky 代替动作蓝；sky 是数据色（`#1080C2`），两者不得互换。

**S02.4 状态的受限枚举**：进行中/加载→`accentStrong`；警示→`warning`；失败→`error`；缺失/未知/未记录→`textSecondary`。页面只能传 `MileafStatusTone`，不得传任意颜色（继承 MG02）。

**S02.5 页面—色相速查**（S11–S15 的引用入口）：

| 页面/区块 | 主色相 | 说明 |
| --- | --- | --- |
| 概览焦点卡 | mint | 电量、续航、充电状态 |
| 概览趋势卡 | sky | 本月里程与柱图 |
| 概览「今天」段 | 中性 | 三项指标用 `text`，不染域色 |
| 行程列表焦点卡 / 行程卡 | sky | 总里程、行程路线 |
| 充电列表焦点卡 | coral | 已记录费用 |
| 充电卡 | mint（站点与 SOC）+ coral（金额） | 一块卡内最多两个域色 |
| 统计头部卡 | sky | 当前期间里程 |
| 统计专题卡 | 主题色（节奏 plum / 能耗 teal / 补能 mint / 长期 mutedPlum） | 一页一色相 |
| 电量历史 | mint | 电量曲线与区间 |
| 车况 / 固件 | climate sand / mutedPlum | 环境与履历 |

> 注记：设置页分类图标底座的多彩同色系例外见 S15.4 修订注记；其余页面按本表取色。
| 设置、连接、初始化、登录 | accent | 无数据色 |

---

## S03 Typography

**S03.1 角色表**（`MileafType`，family Inter，中文回落 PingFang SC / Noto Sans CJK SC / Heiti SC / sans-serif）：

| 角色 | 字号 / 行高 / 字距 | 字重 | 用途 |
| --- | --- | --- | --- |
| range | 44 / 50 / -0.03 | SemiBold | 概览续航（全应用最大读数） |
| display | 36 / 42 / -0.025 | SemiBold | 焦点卡主读数（里程、费用） |
| metricLg | 32 / 38 / -0.02 | SemiBold | 卡片内大数值 |
| metricMd | 21 / 27 / -0.01 | SemiBold | 统计专题值 |
| largeTitle | 32 / 38 / -0.01 | SemiBold | 页面大标题（存量页面） |
| title2 | 22 / 28 / 0 | SemiBold | 顶栏标题、弹层标题、pageBar |
| metricSm | 19 / 25 / -0.01 | SemiBold | 三列指标、行内数值 |
| headline | 17 / 24 / 0 | SemiBold | 卡头标题、分组标题 |
| body | 17 / 25 / 0 | Regular | 正文与说明段 |
| subheadline | 15 / 21 / 0 | Medium | 状态行、次级读数、列表主字 |
| control | 14 / 20 / 0 | Medium | 胶囊、按钮、动作链接 |
| footnote | 13 / 18 / 0 | Regular | 期间、单位、注释、读数头 |
| caption | 12 / 16 / 0 | Regular | tag、极小注释（不承载正文） |
| detail | 12 / 18 / 0 | Regular | 技术表、表单错误 |
| navLabel | 12 / 16 | Medium | 底部导航标签（冻结） |

**S03.2 数字纪律**：所有数值用 `MileafNumber`（等宽数字特性），数值字重固定 SemiBold；单位字号比数值低两档（display/range→body、metricSm→footnote、metricMd→body）且基线对齐、左距 5；百分比、千瓦时、金额单位不换行。

**S03.3 层级纪律**：一屏最多 3 个字号层级可见（标题 / 读数 / 说明）；不允许 11 号以下文字；正文不得用 SemiBold；标题行不叠加图标（继承 CL13.2）。

**S03.4 大字模式**：正文以 14 为参考字号，缩放后 ≥21（约 150%）视为大字；大字模式下读数降档（display→metricLg、range→display）、三列指标改纵向堆叠、标签行不强制单行（S04.5）。

---

## S04 Layout

**S04.1 间距档位**：只允许 `MileafSpace.canonical = [2,4,8,12,16,20,24,32]` 与具名结构常量；禁止裸数字。命名档位 `s4…s48` 全部存在，`section = 24`、`cardPad = 16`、`cardGap = 12`、`sectionGap = 24`。

**S04.2 页面骨架**：页面左右内边距恒 16（`MileafLayout.pageInset`，[已确认决定] 原型评审参数「间距统一 16」，不再按宽度在 20/24 间切换）；卡片内边距 16；卡与卡之间 12；区块（大段）之间 24；hero 上 16 下 16。

**S04.3 结构常量**：行最小高 72（输入行 52）、触控命中 44（Android 48）、底栏 64、主按钮 48、图表高 160（详情 200；四个跟页的趋势图绘图区 92、含轴约 124，见 S04.9）、地图 240（大字 240）、环 92、SOC 条 8、胶囊 36、分段 40、圆钮 40。卡片左右内边距全站 16（紧凑卡垂直可 12）。

**S04.9 卡片内边距**：内容卡左右内边距统一 16（`MileafSpace.cardPad`），紧凑/图表卡只允许收窄垂直内边距（12–14），不得缩左右；嵌套面板 12。理由：同一屏上下两张卡的标题、正文与数据列必须同一条左缘（原型所有卡片 padding 16；`.route` 卡只把垂直改成 14）。

**S04.4 断点**：compact 320 / base 360 / wide 390 / maxContent 560 / sheet 520；内容宽度上限 560，超宽时居中而不是拉伸卡片。

**S04.5 大字重排规则**：可用宽 < 阈值或字号 ≥21 时，三列指标纵向堆叠并用行间发丝线；动作链接可落到下一行；顶栏标题可两行但不得挤压右侧控件；底栏标签封顶 1.35 倍。

**S04.6 滚动与安全区**：页面底部留出 `rootNavigationClearance`（底栏高 + 底部安全区 + 8 + 16）；顶部留 `rootTopClearance`；下拉刷新用 `MileafPullDown`（玻璃仅控件层）。

---

## S05 Shape

**S05.1 圆角表**：`xs 4`、`sm 10`、`md 12`、`lg 20`、`card/surface 22`、`sheet 28`（仅顶角）、`full 999`（胶囊/圆钮）、`iconBase 11`（32 图标底座）、`tag 8`。

**S05.2 归属**：内容卡、焦点卡、统计头部卡一律 22；卡片内的小图块 12；图标底座 32×32 → 11；tag 与费用标签 → 8；按钮与胶囊 → full；弹层 → 顶 28。

**S05.3 一屏纪律**：同一屏可见圆角不超过 3 档（22 / full / 8 或 11）；禁止 16、18、24 等旧半径重新出现。

---

## S06 Material

**S06.1 内容卡 surface 化**（替代 ADR 0019 的内容卡玻璃）：不透明 `colors.surface` 底 + 0.5 `cardBorder` 描边 + `MileafElevation.card*`（offset 0,3、blur 10、极低 alpha）。卡片内不再有高光、渐变、模糊。

**S06.2 玻璃白名单**：只允许（a）底部 Tab Bar（冻结，见 S18.3）；（b）`page_bar.dart` 顶栏控件；（c）`pull_down.dart` 刷新控件；（d）`button.dart` 的 tinted 变体。任何内容卡、焦点卡、分组卡、统计卡使用 `MileafGlassSurface` 即违规。参数统一取 `MileafMaterialMetrics`（blur 22、saturation 1.5、controlGlassOpacity .90）。

**S06.3 焦点卡材质**：底色 = 域色相 `surface()`（例如 mint `#E6F9F1` / `#102E27`），文字 = `heroText/heroMuted/heroFaint`（= 基础 text 三级），卡片 footer 用 1px `line` 分隔，不做玻璃、不做渐变。

**S06.4 层级代偿**：去掉玻璃后，层级靠「底色差 + 0.5 描边 + 3px 阴影」三层表达；不允许加重阴影（blur ≤ 12、alpha ≤ 20%）或加粗描边（>0.5）来补。

**S06.5 弹层**：底部弹层 `MileafSheet`（顶角 28、surface 底、拖拽条 32×4、scrim 35%/50%、floatingSheetScrim 参数）；弹层内不再套卡片描边，分组用 1px 分隔线。

---

## S07 Iconography

**S07.1 网格与线宽**：24×24 网格、1.5 描边、圆头端点；29 个 `MileafIconName`：home、car、bolt、chart、route、mapPin、battery、clock、settings、chevron、refresh、wallet、info、close、check、copy、calendar、more、expand、chevronDown、back、plus、minus、moon、offline、leaf、thermometer、speed、share。

**S07.2 尺寸配对**：行内 16、导航 20、顶栏 24、卡头图标 20、状态图标 22、图标底座内 20。禁止 18、21 等中间值。

**S07.3 图标底座**（`MileafIconBadge`【代码事实】）：32×32、圆角 11、底 = `hue.surface`、图标 = `hue.strong`、图标 20；用于卡头与动作行左端。一卡最多一个底座。

**S07.4 语义**：home 概览、car 车辆与车况、bolt 充电、chart 统计、route 行程、mapPin 站点与地图、battery 电量、clock 时间与历史、wallet 费用、refresh 刷新、settings 设置、chevron 指示可下钻、moon 外观。

**S07.5 回落**：非关键图标允许回落 Material outlined，但必须 24 网格、1.5 线宽、视觉重量一致；关键导航与状态图标不得回落。

**S07.6 禁令**：图标不进入标题行（标题左侧不加小图标）；纯装饰图标不出现；一个动作只用图标或图标+文字，不重复表意。

---

## S08 Controls

**S08.1 胶囊 chip**：高 36、左右 12、圆角 full、文字 14/500；默认 `surface` 底 + `line` 0.5 描边；选中 = `accentSoft` 底 + `accentStrong` 文字（**不用玻璃、不用白字**）。

**S08.2 分段控件**：轨道高 40、内缩 3、圆角 full、轨道色 `segmentTrack`；选中胶囊 `segmentSelected`（Light 白 / Dark `#36475F`）+ 0 1 4 阴影；**浅色不描边，深色保留 0.5 `segmentBorder`**（[已确认决定] 去玻璃边）；文字 14/600，浅色选中 `accentStrong`、深色选中 `text`，未选中 `textMuted`。

**S08.3 圆钮**：顶栏与期间行 36/40，`wash`/`surface` 底 + 0.5 `line`；图标 18–20；命中区 ≥44。

**S08.4 动作链接**：14/500 `accentStrong` + 前置 16 图标 + 后置 14 chevron，间距 4；同一卡 footer 最多两个动作。

**S08.5 按钮**：主按钮高 48、圆角 full、`accent` 底 + `textOnAccent` 字；次按钮描边 `lineStrong`；按钮内文字 17/600；禁用态 `textFaint`。

**S08.6 行与表单**：列表行最小 72，行内标题 17、副标题 13 `textMuted`、右值 15；表单输入最小高 52、字 16、圆角 12、聚焦环 `accentFocus`；错误文案 12 `error`。

**S08.7 顶栏**：`MileafTopBar` 高 58（含返回键 44 命中区），标题 32/600 时为大标题页，pageBar 标题 22/600；控件高 36；不叠加玻璃底，滚动后用 `surface` 遮罩。

---

## S09 Motion

**S09.1 时长与曲线**：进入/弹层 easeOutCubic 240ms；按压 easeOut 90ms；选中 easeOutCubic 200ms；折叠 easeOutCubic 260ms；淡入 easeOut 160ms；参数取 `MileafMotion`。

**S09.2 位移**：按压缩放 0.97；底栏选中镜片拉伸 1.06；分段选中拉伸 1.04；页面入场动画已撤除（`MileafPageEnter` 为 pass-through），不得重新引入。

**S09.3 减少动效**：`MediaQuery.maybeDisableAnimationsOf` 为真时 `motion()` 返回 `Duration.zero`，所有位移降为瞬时；滚动折叠阈值 16。

**S09.4 禁令**：不做逐帧装饰动画、不做自动播放的图表生长动画（用户触发的一次绘制允许）；玻璃/色面不做呼吸式透明度动画。

---

## S10 Charts

**S10.1 柱图**：柱宽最大 10（`barMaxWidth`）、槽位覆盖 0.6、圆角 4；一屏 30 根以内；柱色 = 域色 `solid`，末柱用 `km` 高亮；刻度虚线 `[4,4]`、3 条 Y 刻度、0 线实线；选中柱 = 1.25 竖线 + 4.5 圆点（描边 2.5）。

**S10.2 折线/面积**：线宽 2.6、当前点 4 + 光环 8、点半径 2.5；面积上限 0.16，填充 0.06–0.40；参考线 1.5；一条线一个色相。

**S10.3 电量环**：直径 92、描边 7、轨道 `hue.track`（不透明，不用半透明 accent）、进度 = 电量百分比、dash 按周长（约 258，68% ≈ 175.18）顺时针、起点 12 点；环心数值 25/600 行高 30、字距 -1，下方 13 标签「电量」；大字模式环 92 不变、数值降为 21。

**S10.4 区间条**：SOC 条高 8、圆角 full、轨道 `segmentTrack` 或 `hue.track`、填充 `solid`；起点/终点标签用 13 `textMuted`，百分比用 `MileafNumber`。

**S10.5 图头纪律**：卡头已写标题时传 `showHeading: false`，图内不再重复标题；有 Y 轴时画刻度虚线（hero 上 0.18 alpha），无 Y 轴只留 0 线与选中柱。

**S10.6 下钻**：图表可点区域 ≥44；下钻后保留阅读位置（`reading_scope.dart`）；图表必须有空/加载/错误三态（S16）。

## S11 页面级设计 A：概览

**S11.1 结构顺序**（自上而下，[代码事实] P03 首轮已落地）：① 期间/状态焦点卡（`MileafModuleCard.focused(hue: energy, key: 'overview-status')`）→ ② 期间选择行（本月 / 近 7 天 / 自定义 + 刷新圆钮）→ ③ 趋势卡（白色内容卡，sky）→ ④ 「今天」段（白色内容卡）→ ⑤ 页面底部留底栏净空。全局页面边距 16，卡间距 12。

**S11.2 焦点卡**：mint 色面（`#E6F9F1` / `#102E27`）；内边 16；第一行 = 状态图标 22 + 状态文案 15/500 + 充电功率 15（`heroText`）；主读数 = 续航 44/50（`MileafNumber scale: range`，单位 17）+ 说明「额定续航，非实时」+ 记录时间 13（`heroFaint`）；右侧电量环 92/7（环心 25 + 「电量」13）；footer = 1px 分隔线 + 左「电量历史」动作（clock 16 + 13/500 `accentStrong` + chevron）+ 右「充电始于 09:12」13 `heroMuted`；卡头 trailing =「车况详情」动作（car 图标），大字时落到下一行。

**S11.3 禁止项**：焦点卡内不再放「今天三项指标」；缺电量/缺续航时仍保留该卡作为主角（环显示占位而不是隐藏卡片）；不得给焦点卡加玻璃、渐变或第二个色相。

**S11.4 趋势卡**：卡头 = `MileafIconBadge(route, journey)` + 期间标题（`MileafPeriodHeader(leading: …)`）+ 期间区间 13；主读数 36 `display` 蓝色（sky strong）+ 同期比较句 13（含增减方向）；五段 `ChipRow`（里程 / 电耗 / 耗电 / 充电 / 费用，等宽，`equalWidth`）；柱图 30 根（`showHeading: false`，`hue: journey`）；读数头单行 = 日期 13 `textFaint` + 值 body SemiBold。

**S11.5 「今天」段**：白色卡 + 组标题 13/500 `textSecondary` + 三格「今日里程 km / 行程数 趟 / 估算耗电 kWh」，标签用 footnote + `textMuted`；100% 字号一行三列，大字号切单列（`lib/src/overview_page.dart:866-909`）。不与域色混色。

**S11.6 读数分工**：概览只允许一个 44 号读数（续航）、一个 36 号读数（期间里程），其余 ≤19；不允许把三项指标提升到 display。

**S11.7 状态**：加载时焦点卡与趋势卡各自出骨架（S16.2），不整页 spinner；无数据时焦点卡保留、趋势卡出空态；离线时焦点卡状态行提示并保留旧值（S16.4）。

---

## S12 页面级设计 B：行程列表 / 行程详情与地图

**S12.1 行程列表结构**：期间行（本月 / 近 7 天 / 自定义 + 刷新）→ journey 焦点卡 `MileafModuleCard.focused(hue: journey)` + 卡头 `MileafPeriodHeader(leading: 裸 MileafIcon(route, 20, accentStrong))`（「近 30 天」+ 区间；主读数 36 `display` 里程 + 单位 16；下方三列 = 行程趟数 / 估算耗电 / 电耗，`MetricStrip`）→ 按天分组（标题 18/600 `h3`，今天 / 昨天 / 日期；组内卡间距 12）→ 行程卡（时刻 `type.headline` 17/600、里程 `type.title2` 22/600 + footnote 单位、`MileafIconBadge(route, journey)` 32、chevron inline `textMuted`；起终点竖排 route 图形（圆点 r4 描边 2 + 虚线 2/2 + 8×8 方块）；分隔线后三列 `MetricColumn` = 时长/分钟、电耗/Wh/km、估算耗电/kWh，竖线 `colors.lineStrong` + `MileafStroke.painted`）→ 简化卡（无起终点图形时只留时间 + 里程 + 起终点文字）。焦点卡卡头刻意用**裸 `MileafIcon`** 而非 `MileafIconBadge`：焦点面与徽章同为 journey 色相会丢失图标轮廓，徽章只用于白色内容卡。

**S12.2 行程列表规则**：每卡整卡可点下钻（命中 ≥72 高）；同一天超过 3 条时保留全部不折叠；空日期不占位；焦点卡与「今天」组的间距用 24。记录行尺寸以 S12.1 为准（时刻 17/600、里程 22/600、徽章 32）；旧文本「时刻 13、里程 17、徽章 32/36」的写法一律作废。

**S12.3 行程详情**：pageBar 标题「行程详情」；首块 = 地图卡（`MileafMapFrame`，高 240，圆角 22，地图归 `mapHeight` 常量；无底图时出中性占位并允许「查看地图」动作）→ 摘要行（时间 + 里程 36、起点/终点两行 15）→ 三列指标（时长 / 电耗 / 耗电，`MetricStrip`）→ 电量或速度曲线（高 200，详情图高，S04.3，sky）→ 明细表（`MileafFactList`，发丝线分隔，键 13 `textMuted` / 值 15 `text`）。

**S12.4 行程地图页**：`drive_map_page.dart` 全屏地图 + 顶栏「行程地图」+ 底部浮层摘要（里程 / 时长 / 起终点），浮层用 `surface` 不透明卡（不是玻璃）；关闭返回详情。

**S12.5 状态**：列表为空时出 `StateView`（icon route、标题「这段时间没有行程」、body 说明期间可切换、动作「切换期间」）；详情缺轨迹时地图块降级为占位而不是报错。

---

## S13 页面级设计 C：充电列表 / 充电详情与缺费补录

**S13.1 充电列表结构**：期间行 → coral 焦点卡 `MileafModuleCard.focused(hue: cost)` + 卡头 `MileafPeriodHeader(leading: 裸 MileafIcon(wallet, 20, cost.strong))`（「已记录费用」+ 区间；主读数 36 `display` 金额 `¥186.40`（coral `strong`）+ 单位；说明「9 次中有 8 次已记录」13；footer = 左「已充入 234.7 kWh」+ 右「1 次费用未记录」动作（coral 链接））→ 「最近充电」组标题 + 「查看全部」动作 → 充电卡（站名 17/600 + `DC/AC` tag 12（mint 底）+ 日期 13；SOC 行「开始 18% / 结束 82%」+ SOC 区间条 8；分隔线 + 三列 = 充入 kWh / 电网用电 kWh / 费用（coral））→ 第二类卡：AC 慢充带「3 小时 31 分钟」与「补录费用」动作。焦点卡卡头用裸 `MileafIcon` 而非 `MileafIconBadge`，理由同 S12.1（焦点面与徽章同色相会丢失轮廓）。

**S13.2 缺费语义**：缺费不是错误态，用中性说明 + coral 动作；不得用 error 红、不得把金额显示为 ¥0.00 冒充已记录；缺费条数在焦点卡与列表卡两处一致。

**S13.3 充电详情**：pageBar「充电详情」；头部 = 站名 + 日期 + `DC/AC` tag + 地址/功率；SOC 区间块（18% → 82%，条 8，两端标签）；三列 = 充入 / 电网用电 / 费用（费用缺失时显示「未记录」+ 补录动作）；明细表 = 开始/结束时间、时长、功率曲线（若契约提供）、电价与币种；底部动作区固定「补录费用」（仅显式启用后）。

**S13.4 补录表单**（`_ChargingCostSheet`，`charging_cost.dart`）：底部弹层，标题 22、币种选择行、金额输入（高 52、字 16、聚焦环）、备注可选、主按钮 48「保存」；保存成功后回到详情并刷新，允许连续补录下一条缺费记录（[代码事实] 已有连续补录）；失败时错误文案 12 `error`，不关闭弹层。

**S13.5 只读边界**：除缺费补录外，充电页任何控件不得写入；不要为「编辑」新增入口。

**S13.6 状态**：列表空（「这段时间没有充电记录」）、详情缺字段（未知项显示「未记录」中性）、加载骨架按卡粒度。

---

## S14 页面级设计 D：统计总览 / 专题

**S14.1 统计总览结构**：期间行 → 头部卡（白色卡 `padding: 0`，顶部 sky 区 `#E7F4FE`/`#122B41` 内边 16/12：期间标题 + 区间 + 「46 趟」；主读数 36 `display` 里程；同期比较句 + 「查看对比明细」动作；卡内下部内边 14/16：每日里程标题 + 当天全部行程说明 + 读数头 + compact 柱图）→ 专题 2×2 网格（卡内边 12：用车节奏 22 天（plum/violet）、能耗 158 Wh/km（teal/sea）、补能 234.7 kWh（mint）、长期 续航与停放（mutedPlum））→ 「全部指标」入口。

**S14.2 专题页统一骨架**（`statistics_usage_page` / `statistics_charging_page` / `statistics_conditions_page` / `statistics_parking_page` / `statistics_range_page` / `statistics_insights_page`）：pageBar 标题 → 期间行 → 焦点/头部卡（一页一色相）→ 主图（高 160，必要时 200）→ 明细表或排行（发丝线，键 13 / 值 15）→ 空态。`statistics_insights_page` 的「全部指标」实装为「概览卡 + 按指标分组的跳转行列表（指标身份图标 + 名称 + 当期读数）」，不是顶部分段控制 + 长表；保留全部统计入口与局部失败提示。

**S14.3 专题规则**：一个专题只用一个色相；数值单位固定（Wh/km、kWh、h、天、次）；排序、分页（「加载更多地点」「加载更多停车记录」）沿用既有契约，不改数据口径。

**S14.4 状态**：期间切换不整页重建（保留上一期间结果直到新数据到达）；空态文案必须指明「当前期间」；「正在更新」「重试」沿用 `StateView` 与 `InlineBanner`。

---

## S15 页面级设计 E：电量历史 / 车况 / 固件履历；设置；连接·初始化·登录

**S15.1 电量历史**（`battery_history_page.dart`，pageBar「电量历史」）：入口在概览焦点卡 footer；结构 = 当前电量摘要（环 92 / 大数字）→ 期间行 → 电量曲线（高 160，mint，显示充电区间条）→ 指标 `ChipRow(equalWidth)`（当前 / 最高 / 最低 / 平均 等）→ 「车况与固件履历」入口（`IconBadge(car, sand)`）。坐标轴统一（[代码事实] 已有「统一历史图坐标轴」提交），充电区间用 mint `track` 底 + `solid` 段。

**S15.2 车况 / 车辆详情**（`vehicle_detail_page.dart`）：pageBar 用 `copy.pageTitle`；结构 = 车辆标识行（名称 + VIN 后四位/里程）→ 环境指标（胎压 / 温度，climate sand 图标底座）→ 固件当前版本卡 → 「固件履历」入口 → 只读说明。胎压异常用 `warning`，正常用中性。

**S15.3 固件履历**（`firmware_history_page.dart`）：pageBar；垂直时间线（左侧 1.5 线 + 8 圆点，最新在上），每条 = 版本号 17/600 + 安装时间 13 + 变更摘要 15（可折叠）；顶部当前版本卡；空态「暂无固件记录」。

**S15.4 设置**（`settings_page.dart`）：pageBar「设置」；两个分组：「使用偏好」（地图 / 外观）、「当前站点」（站点连接 / 币种 / 服务信息）；`MileafGroupHeader` 13/600 `textMuted`（inset 16）+ `MileafGroupCard`（surface + 0.5 描边 + 22 圆角）+ `MileafGroupRow(title, value, onTap)`：行高 72、`MileafIconBadge` 32 + 标题 17 + 右值 13 `textMuted`（长值取 45% 宽单行省略）、chevron 14；行间 0.5 `line`。外观用底部弹层 `_AppearanceSheet`（浅色 / 深色 / 跟随系统），地图用 `map_privacy_page`（pageBar「地图」），币种用 `currency.dart`（pageBar「站点币种」），服务信息用 `MetaPage`（pageBar「服务信息」）。设置页画布与内容面为中性；分类图标底座允许使用柔和的多彩同色系底座（ADR 0023 第 12 条 / 任务书 4.3 与 P11 明确要求），以增强分类辨识，但正文与数值不着业务语义色。

> 注记：本条为对原推导条文的修订，依据用户任务书优先级高于本轮规范推导（原「设置页无 hero、无数据色」的绝对表述作废）。

**S15.5 连接与初始化**（`connection_page.dart` / `connection_management.dart` / `setup_page.dart`）：`setup_page` 显式初始化（欢迎 → 服务器地址 → 校验 → 完成），主按钮 48，输入行 52；`connection_management` pageBar「站点连接」，分组卡列出服务器、状态、版本、延迟，动作「重新连接」「断开」；连接失败用 `error` 文案 + 重试，不用整页红屏。

**S15.6 登录与会话**（`session_pages.dart`）：pageBar 标题 `_loginTitle`；表单卡 = Token / 账号输入 + 说明 + 主按钮「登录」；错误用 12 `error` 就地提示；登录成功回工作区；`workspace_page` 车辆切换用 `_VehicleSheet` 底部弹层（行高 72、选中 check）。

**S15.7 共同纪律**：这组页面不使用玻璃内容卡；动作蓝只用于可点元素；设置页分类图标底座的多彩同色系属 S15.4 的定向例外，其余页面不使用多色相装饰；所有页面顶部与底栏净空按 S04.6。

---

## S16 状态设计

**S16.1 状态四要素**（继承 MG09，冻结）：图标（`stateIcon` 22）+ 标题（17/600）+ 说明（15 `textMuted`）+ 动作（可选，accent 链接）。缺一不可，文案必须说明「为什么空」与「下一步」。

**S16.2 加载**：卡片粒度骨架（`skeleton` 色块，圆角随卡片）；骨架块不闪烁动画（减少动效时静止）；不得整页 spinner；顶部刷新用 `MileafPullDown`。

**S16.3 空态**：`StateView` 居中，整页图形底座 56、圆角 16、图标 28（替换 R31 时期的 80 圆盘 + 48 图标；模块内 `compact` 用裸图标 24），图标用对应域色相 `strong`；文案含当前期间（例如「这段时间没有行程」）；动作只给一个。

**S16.4 错误与离线**：可重试错误 → `StateView(error)` + 「重试」；已有旧数据时保留内容 + `InlineBanner`（warning 底/文字），不整页替换；离线 → `MileafIconName.offline` + 「离线，显示上次数据」+ 时间戳。

**S16.5 状态条形态**：`InlineBanner` 是内容卡的一种，不是通栏条——16 圆角、0.5 `line` 边界、柔和同色底（warning/error 为状态色 10% over `surface`，accent 用 `accentSoft`，neutral 用 `surface`）、内边距 12/8、消息 15/21、下外边距 12；消息动作仍是文本动作。禁止再画上下通栏发丝线。

**S16.5 缺失数据**：一律中性 + 「未记录 / 未知」，禁止 `error` 红（S01.7）；费用缺失走补录动作（S13.2）。

**S16.6 弹层与反馈**：底部弹层用 `MileafSheet`（顶角 28、拖拽条、scrim）；确认类动作不用系统 AlertDialog，改用 `MileafSheet` + 主/次按钮；轻提示用 `SnackBar`（surfaceRaised 底、15 字、圆角 12）。

**S16.7 深色与大字**：深色下所有色面/描边/阴影取 Dark 列；大字下状态块可纵向堆叠，动作链接换行不截断。

---

## S17 可访问性与响应式

**S17.1 触控**：所有可点元素命中区 ≥44（Android 48）；图表柱与圆钮做透明扩边；列表整卡可点。

**S17.2 对比度**：正文与说明对底色 ≥ 4.5:1，大号读数 ≥ 3:1；`textFaint` 只用于非关键注释；禁止用色相区分唯一信息（必须配文字或图标）。

**S17.3 语义**：`MetricColumn` 读出「标签 值 单位」；图标按钮必须有 `tooltip`/`semanticLabel`；电量环读出「电量 68%」；图表提供整段摘要 label；装饰图标 `excludeFromSemantics`。

**S17.4 字体缩放**：支持到 200%；≥150% 触发大字重排（S04.5）；顶栏标题两行封顶；底栏标签 1.35 倍封顶；读数降档规则见 S03.4。

**S17.5 响应式**：基准宽度 390；360/320 下卡片单列、三列指标改两列或堆叠；≥560 内容居中（maxContent）；横屏时 hero 与趋势卡不并排（保持单列滚动）。

**S17.6 减少动效**：遵循系统开关（S09.3）；滚动折叠、镜片拉伸在减少动效下取消。

**S17.7 渲染验证矩阵**：360×1、360×2、390×1、390×2 四档 × 浅/深 × 四主页；另需 200% 字号样张（至少概览与统计各一张）与深色大字组合。

---

## S18 验收标准、保留范围与历史差异

**S18.1 工程验收（每个分包收口必跑）**：

1. `tool/flutterw analyze --no-pub lib test`：不得新增诊断；已知基线为 `test/apple_polish_ap10_test.dart:342` 一条既有 info。
2. `tool/flutterw test`：全量 0 失败（当前基线 1537 通过 / 85 跳过 / 0 失败，[代码事实] 2026-12-16）。
3. `tool/flutterw dart format lib test`：无变更。
4. 触达页面必须补渲染：`tool/flutterw test test/chromatic_intensity_render_test.dart`，产物入 `build/prism-implementation-renders/<分包>/`。
5. 文案守卫基线只许下降；不得删除既有测试来「通过」。

**S18.2 视觉验收口径**：样张必须覆盖 360/390 × 浅/深；页面级验收看（a）色板与语义映射是否一致，（b）是否残留玻璃内容卡，（c）间距是否只有 16/24/12 三档，（d）读数层级是否 ≤3 级。最终视觉效果由用户评审，评审前文档只能写「已渲染 / 待评审」。

**S18.3 保留范围（冻结，不得改动）**：

1. **底部 Tab Bar**：`nav_bar.dart` 的镜片选中、拉伸 1.06、64 高、标签 1.35 封顶、`navigation_*` 色与 `MileafMaterialMetrics.navigationBlur` 全部冻结；Prism 不改底栏（仅允许底栏上方内容页适配净空）。
2. **业务硬约束**：单站点、多车辆；只读展示；唯一写入是显式启用后的缺费补录（ADR 0007）；不实现车辆控制、Tesla 凭据、多车对比、秒级刷新。
3. **数据口径与契约**：`*.g.dart` 契约、期间计算、统计聚合、地图底图来源不变。
4. **文案基线**：既有文案与守卫测试不删不改语义（除设计必需的新标签，需同步 copy 与测试）。
5. **外部 gate**：真机、真实站点、真实底图（#11）、设备性能（#16）、整机与 Grafana 复核（#17）、商店上架各自独立，不因本地渲染/测试通过而关闭。

**S18.4 与历史规范的关系**：

| 历史 ADR / 规范 | 关系 | 说明 |
| --- | --- | --- |
| 0016 色彩与图标秩序（CL 条款） | **继承** | 图标网格、四新字形、一图一色相、动作色唯一继续有效 |
| 0017 鲜明度 v2 | **替代** | 玻璃洗色与 α 档不再用于内容卡，改 Prism 色面 + 描边 |
| 0018 焦点配色与控件玻璃 | **部分替代** | 焦点卡保留「一屏一张」，焦点卡面改不透明色面；控件玻璃仅保留白名单（S06.2） |
| 0019 统一内容色面 | **替代** | 内容卡由玻璃 + 高光改为不透明 surface + 0.5 描边 + 轻阴影 |
| 0020 青绿五色体系 | **替代** | 五色 → Prism 七色相（sky/mint/teal/coral/plum/mutedPlum/sand） |
| 0021 天蓝与薄荷 | **取代取色** | 品牌色改 `#1D4ED8`，薄荷保留为 energy 域色；取色以 0023 为准 |
| 0022 车主体验扩展 | **继承** | 期间选择、下钻、阅读位置、缺费补录等体验条款继续有效，视觉层按本规格重绘 |
| 0013 液态玻璃底栏 | **冻结** | 底栏不动（S18.3） |

**S18.5 差异红线**：不得把 Prism 误解为「全部玻璃删除」——底栏、pageBar 控件、下拉刷新、tinted 按钮四处玻璃必须保留；也不得理解为「全部卡片上色」——只有焦点卡与统计专题卡上色面，普通内容卡始终白色/深灰。

**S18.6 文档同步**：任一条款实施后，在 [实施记录](../implementation/prism-ui-redesign.md) 对应分包行登记状态与证据；改动 ADR 范围时先改 0023 再接续记录，不得反向改条款编号。
