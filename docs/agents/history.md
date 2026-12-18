# 决策与授权日志（AGENTS.md 归档）

本文件承接 2026-11-19 之前写在 `AGENTS.md` 里的逐条记录。迁移原因：`AGENTS.md` 越写越长（77 行、27 KB），把**仍然生效的约束**和**当时的一次性授权／决定**混在一起，代理每次都要读完整本历史才能确定今天的规则。

阅读方式：

- 今天的规则看 [`AGENTS.md`](../../AGENTS.md)，那里只写仍然生效的内容。
- 想知道某个决定／授权／证据是哪天、由谁、依据什么产生的，查本文件。
- 本文件是历史陈述，**不因后续变化而改写**；与当前实现不一致时，以代码与最新 ADR/Spec 为准。

---

## 按时间（原文保留）

- 2026-10-23 用户已批准：先完成代码和自动化，真机/真实站点/地图外部验收保持待验、相关 Ticket 不关闭；允许验证构建进程沙箱。代码切片可按已合入的代码依赖推进，GitHub 原生验收阻塞边保留。

- 2026-10-23 用户已明确授权本次 implement-spec 在各 codex 分支暂存、创建本地提交并合入 `codex/mileaf-v1`；不包含推送或改写共享历史。

- 2026-10-25 测试/seed/性能准备只使用新建的本地隔离测试库；禁止读取或继承现有生产连接配置，禁止向生产库装载数据、执行 DDL 或清理。此边界不影响 App 用户正常通过只读 API 展示业务数据。

- 2026-10-25 用户重申核心展示目标：以移动端体验为中心，美观、直观地尽可能展示 TeslaMate 数据；参考 Grafana 指标，不要求逐项相同或迁移桌面布局。图表/地图/关键数字是概览、详情和统计的主要内容，不以字段清单或逐桶文字替代。实施前先交付代表页面可视方案，按 `docs/product/visualization-requirements.md` V01–V08、A01–A06 及修订 Spec T17–T18 验收；当前数据闭环、测试及构建通过不代表新展示要求通过。

- 2026-10-26 用户已选择 A「湖畔」并要求完成实施；当前正式 Flutter 页面、图表及验证见 `docs/implementation/lake-visualization.md`，视觉决定见 `docs/product/lake-visual-design.md`。A 的版面/视觉验收已于 2026-10-30 由 C「数据拼贴」取代，湖畔配色保留。不要再次按“尚待选择原型”停止；外部待验和未推送边界继续有效。

- 2026-10-27 用户已确认概览扩展 A「用车简报」，仅实施现有 API 支持范围；增量同步 Spec #1/#8，不重复建票。方案见 `docs/product/overview-expansion-proposal.md`，正式实施和验证见 `docs/implementation/overview-briefing.md`；电量历史/停放变化/费用覆盖/长期续航及动态排序仍为后续候选，不修改后端。授权按 implement 完成测试、审查和当前分支本地提交，不推送或提前关闭外部待验。

- 2026-10-27 用户已确认行程扩展 A「出行回顾」及方案顺序1，并批准紧凑节奏区/真实滚动调整；正式实现与本地测试、图册、双端隔离构建及审查见 `docs/implementation/drives-expansion.md`。Spec #1/#9/#10/#11 已增量同步；顺序2–4及新后端能力保持候选，不重复建票、不推送或提前关闭外部待验。授权当前 `codex/mileaf-v1` 本地提交，不再停在等待选择原型。

- 2026-10-28 用户已确认充电扩展 A「补能账本」，实施已完成的 CH01–CH05；正式实现和验证见 `docs/implementation/charging-briefing.md`。Spec #1/#12/#13/#15 增量同步；CH06、地图空间聚合和跨会话性能比较后置，不重复建票、不推送或提前关闭外部待验。授权当前 `codex/mileaf-v1` 本地提交。

- 2026-10-29 用户授权按 implement-spec 实施统计扩展 A「用车洞察」，范围为 Spec #1 统计增量、#14/#15/#18–#21及#17集成复验。以冻结0.3.0实际契约和能力声明接入，按代码合入依赖推进；复用 codex/mileaf-v1，允许本地提交/合入，不推送/部署、不提前关闭外部待验票。测试边界为已确认App＋可控HTTP，另做正式Flutter渲染、隔离双端构建与双轴审查。

- 2026-10-30 用户已确认 C「数据拼贴」作为主视觉方向：沿用湖畔配色，只替换版面/层级；统计以结论+主图+2×2章节卡→专题页替代五个等权 tab；详情以地图/电池弧/功率曲线为首要视觉；技术口径进数据说明层。Spec #1 已追加增量，见 `docs/specs/mobile-v1.md` 的 2026-10-30 章节；决定见 `docs/adr/0001-visual-direction-c.md`。旧 A 渲染仅历史证据；tickets 验收已映射（0 新票），不重复建票。

- 2026-10-31 用户作出 **C10 视觉验收通过** 结论，并裁定行程详情顺序以 C 渲染为准（Spec #1 第363条措辞已按渲染更正）。证据见 `docs/implementation/collage-audit/c-fidelity-report.md`；真机、真实站点/地图、性能与双端隔离构建仍为独立外部 gate，不因 C10 通过而关闭。

- 2026-10-31 地图双端接入：共享 Dart `MapPanel`；Android 高德 11.3.100 `TextureMapView`；iOS 使用高德 11.2.100 `MAMapView`（`AMap3DMap-NO-IDFA`，key 绑定 Bundle ID `app.mileaf.mileaf`，经非公开 xcconfig 注入）；MapKit 过渡已移除；WGS84→GCJ-02 只在地图边界；真实底图/真机/CRS/大陆网络仍待验，#4/#11 保持 OPEN。实现与证据见 `docs/implementation/amap-map.md`，决定见 `docs/adr/0002-map-provider.md`。

- 2026-11-01 用户确认 A「夜航」为当前视觉方向，并按 VA01–VA14 顺序实施；正式 Flutter 页面、共享组件、实际渲染与可达性证据见 `docs/implementation/a-renders/` 与 `docs/implementation/a-accessibility.md`，决定见 `docs/adr/0003-visual-direction-a.md`。VA01–VA14 代码与自动化在 `codex/mileaf-v1` 本地提交；C10/C「数据拼贴」文档与渲染仅作历史证据。真机、真实站点/地图、性能与双端隔离构建仍为独立外部 gate，不因 A 实施而关闭。

- 2026-11-02 用户明确授权把 `codex/mileaf-v1` 合并进 `main` 并推送到 `origin/main`（GitHub `wynnok/MileafMobile`）；本次推送覆盖 v1 已实施的全部提交，不重写共享历史、不改 `MileafServer/` 与 `teslamate/`。该授权只针对本次：后续任何推送、部署或上架仍需逐次确认；推送不解除真机、真实站点/地图、性能、双端隔离构建等外部 gate，也不关闭相关票。

- 2026-11-02 外观 v2（AV01–AV09，三批）本地完成，取代 A 的配色与默认外观：强调色由玉绿改电光蓝（`accent` 供图形、`accentStrong` 供文字），中性底去绿去暖（浅 `#F4F5F7`/`#FFFFFF`、深 `#0A0B0D`），外观默认改跟随系统（顺序 跟随系统/浅色/深色），浅色 hero 改 12 外距 + 20 圆角卡片、深色仍满幅。版面范式、字号阶梯、间距档位、圆角体系与数据口径不变；实现与证据见 `docs/implementation/appearance-v2.md`、`docs/implementation/appearance-v2-renders/`、`docs/implementation/appearance-v2-review.md`，决定见 `docs/adr/0006-appearance-and-accent.md`。本次不推送，外部 gate 与相关票状态不变。

- 2026-11-02 仓库清理（用户授权）：以外观 v2 为基准归档历史图册——删除 C、湖畔、owner 复验与三次扩展的 10 个图册共 701 张图 / 96.4 MiB，另删 17 个只服务于已归档图册的渲染入口（`collage_*_render_test.dart` 等），被复用的夹具移入 `test/support/`。只保留外观 v2 与 A 两代图册；图像仍在提交 `725ceda`，说明与恢复方式见 `docs/implementation/render-archive.md`。未重写历史，`.git` 体积不变；后续换代按「当前一代 + 上一代对照」归档，不再平行堆图册。

- 2026-11-04 用户逐份确认 ADR 0007、充电费用补录 Spec 与 CET01–CET07，授权按 App＋可控HTTP和正式Flutter渲染/语义边界实施，并在当前 `main` 本地提交、不推送。双入口共用底部表单，只补录已结束且cost为null的记录；0元不可覆盖，单价不保存。后端0.4.0无写入能力开关查询，未启用按403反馈；未知币种允许按原账本填写。实现与证据见 `docs/implementation/charging-cost-entry.md`，外部gate不因本地实施而关闭。

- 2026-11-04 GitHub 追踪收口（用户确认口径 A，取代此前"外部待验票不关闭"的绝对表述）：v1 全部功能切片的代码与自动化已确认在 `main`（`b3281e8`）完成——`tool/flutterw analyze` 无诊断、`tool/flutterw test` 455 通过 / 6 跳过 / 0 失败，据此把已完成票结项关闭。#3–#10、#12–#15、#18–#21 共 16 张各自发布中文结项评论（已交付／证据路径／仍未验证的外部条件）后以 completed 关闭，只新增评论、未改任何票正文。追踪面只保留 #1（Spec 与路线图）、#11（真实底图外部验收）、#16（设备性能采样）、#17（整机／真实站点／Grafana 验收），依赖链收敛为 `#11 → #16 → #17`。今后按"代码与自动化完成即结项关闭，残余外部条件集中到 #17（地图归 #11、性能归 #16）"执行；本条目不解除任何外部 gate，只是改变其承载票。本次未推送、未改仓库可见性。

- 2026-11-05 开源准备（用户确认）：`creator/` 创作与宣传视频工作区整体不纳入版本库，`.gitignore` 改为 `/creator/` 覆盖全部子目录；`docs/product/direction-review-v2.md` 与 `docs/prototypes/directions-v2/`、`docs/prototypes/overview-expansion/`、`docs/prototypes/visual-refresh/` 三组评审原型改为纳入版本库——它们已被 ADR 0001、`docs/specs/mobile-v1.md` 等已跟踪文档引用，提交后公开仓库不再有死链。既有实施记录中"原型未跟踪、不纳入提交"的措辞属于当时事实，不回溯改写。

- 2026-11-12 用户确认整体UI/UX优化的正式ADR、Spec、Tickets更新并发布GitHub。GitHub增量为#27，U00–U12为#28–#40。当前设计增量入口为 `docs/adr/0011-ui-ux-refinement.md`、`docs/specs/ui-ux-refinement.md`、`docs/specs/ui-ux-refinement-tickets.md`、`docs/specs/ui-ux-refinement-delivery.md`。目标为克制、精致、有秩序，按R/P/S/G与U00–U12执行。产品实施待开始，U01代表视觉待验。字号/层级/Hero/控件/图表/动效按新规格§1.4明确替代旧视觉条款，阅读连续性以2f8755c为基线。性能正式验收沿#16每平台每指标至少30样本及既有p95预算，地图/整机外部条件沿#11/#17承载。本轮授权覆盖文档本地提交和Issue发布，后续产品实施与Git推送按当次指令。

- 2026-11-16 用户要求把应用底部 bar 改成 iOS 27 液态玻璃风格（高透但不影响阅读），参考示意图 2 的悬浮胶囊与更亮的独立选中胶囊。决定见 `docs/adr/0013-liquid-glass-navigation.md`，条款 L01–L08 见 `docs/specs/liquid-glass-navigation.md`，实施与取像素实测见 `docs/implementation/liquid-glass-nav.md`，图证见 `docs/implementation/liquid-glass-nav-renders/`。底栏改为胶囊 + 玻璃材质（36σ 模糊、1.35 过饱和、上淡下浓叠色、受光边缘、挖孔阴影），选中镜片是第二层玻璃；未选目的地文字由 `textFaint` 提升到 `textMuted`（蓝色图表透出时实测 4.25→4.92:1）。顶栏仍为焕新规格的磨砂材质，原生 Liquid Glass 折射仍在 ADR0012 候选。本次未推送，外部 gate（#11/#16/#17）不因本地实施关闭。

- 2026-11-16 用户指出「概览」图表下方内容可读性差、排版与秩序感不好，要求按克制、精致、一体性强、有秩序感、重排版层级与微动效的方向重新设计。实施见 `docs/implementation/overview-reading.md`，图证见 `docs/implementation/overview-reading-renders/`，条款依据焕新规格 R06.3、R06.6、R07 与 §1.4 间距档位，配色与字号阶梯未变。做法：把原来 7–10 行 `\n` 拼接的单段文字拆成两件东西——图表读值（日期 → 主值 24 → 参照 12 → 差值 14，按 R06.6 字面顺序各占一行；仅换指标时 120ms 淡入、减动效归零，拖动取点原地更新不闪烁）与本期读数表（1px 分隔线 + `本期` 标题 + `MetricGrid` 四格 + 单段口径脚注，费用覆盖 `8/9 次已记录` 落在费用格旁而非表尾）；`TimeSeriesChart` 新增可选 `readoutBuilder`，朗读句子仍由 `readout` 单一提供（`excludeSemantics`），下钻按钮留在 live region 外，其他调用方行为不变。200% 字号下读值自然堆叠、读数表由 `MetricGrid` 自动单列。审查确认的遗留问题：浅/深两种模式下 `textFaint` 都比 `textMuted` 更实且均低于 4.5:1，属外观 v2 的调色板层问题，未在本次逐页改。本次仅本地提交，未推送；真机字体、读屏与性能仍在 #16/#17。

- 2026-11-16 用户指出「概览」红框处（每日里程图表头）可读性差、排版与秩序感差，要求按克制、精致、一体性强、有秩序感、重排版层级与微动效重做。实施见 `docs/implementation/overview-chart-header.md`，图证见 `docs/implementation/overview-chart-header-renders/`，条款依据焕新规格 R01（标题到所属内容 12、控件间 8）、R02、R06.3、R06.5、R07 与 §1.4，未新增颜色/字号/圆角/动效 token。做法：把原来挤在同一光学行的三块碎片（标题、`11.01 — 11.16\nkm`、右侧浮动的图例）改成固定阅读顺序——标题 `type.title` + 度量 `micro` 12 `textFaint` 同行，区间 `label` 14 右端与绘图区右沿同线（与 `SectionHeader` 同构，长区间可收窄换行），指标控件之后、绘图区之上单独一行图例；图例只在能指认时画样本（单测量或参照虚线），单测量且已被控件点名时只列参照，多测量同色时只列名字。`subtitle` 收窄为「窗口」，行程详情两处「点按图形读值」改到读值旁的 `trailing`，`SampleChart` 删掉图下重复的单位行；大字时区间落到标题下一行同左缘，`headerTrailing` 改为独占标题下一行。`TimeSeriesChart` 公共参数未变，行程/统计/充电/洞察各页自动继承。本切片不新增动画（R07 白名单不含图例出现/消失，且那必然要动行高）。改后全量 754 通过 / 33 跳过 / 0 失败。本次仅本地实施，未推送、未提交（工作区另有 Apple 焕新的在途改动，按 AGENTS「不擅自提交」保留）；真机字体、读屏与性能仍在 #16/#17。

- 2026-11-18 用户以截屏红框指出「行程」焦点卡卡头：360 宽设备上区间 `10月20日–11月18日` 折成两行、末尾「日」孤悬。实施见 `docs/implementation/period-header.md`，图证见 `docs/implementation/period-header-renders/`，条款依据 Apple 焕新规格 R21 第 4/6 条与 R24（`apple-polish.md`）、DF3（`apple-polish-copy.md`，连接号 U+2013、读屏读作「至」），未新增颜色/字号/圆角/动效 token。做法：行程页 `_summary` 与概览页 `_focusCard` 各自复制的那段「150% 起改两行」阈值近似，替换为共享组件 `MileafPeriodHeader(label, range: (text, reading))`——外层 `Wrap(spaceBetween)` 按实际宽度决定「一行 + 区间右对齐内容右沿」或「区间整段落到下一行、左对齐」；整段区间也放不下一行时（320 宽 200%）只在 DF3 连接号后断行，语义仍读整段（连接号读作「至」，期间名标 `header`）；连接号常量收进 `copy/dates.dart` 的 `rangeSeparator`。改后 `analyze` 无诊断，`MileafPeriodHeader` 4 用例、行程 2 用例与概览/AP07/AP09/文案守卫 163 通过（1 跳过为 opt-in 渲染入口），全量 1076 通过 / 51 跳过 / 0 失败。已知偏差：卡头 → 焦点值的 `s4` 按 R24 应为 12，但改它会吃掉 360×800 首屏预算，属版面归属问题，留给视觉裁定。本次仅本地实施、未提交（工作区另有 Apple 焕新与底栏在途改动，且 `design_components_test.dart`、`components.dart`、`copy/dates.dart` 与本次相邻，按路径暂存会带走他人的改动）；真机字体、读屏与性能仍在 #16/#17。

- 2026-11-18 用户以截屏红框指出底栏「再透明一点，透明到能够隐约看到 tab bar 后面的内容，再靠近 iOS 27 的液态玻璃一点……毛玻璃不像，液态玻璃也不像」。实施见 `docs/implementation/liquid-glass-nav.md` §7，条款见 `docs/specs/liquid-glass-navigation.md`（L03/L04 取值重定 + 新增 L10–L12），决定见 `docs/adr/0013-liquid-glass-navigation.md` §「2026-11-18 修订」，图证 `docs/implementation/liquid-glass-nav-renders/` 全部重采。做法：玻璃体叠色减半（浅 12%→20% 白、深 29%→45% 近黑）、模糊 36σ→22σ、过饱和 1.35→1.5；修掉首版两个「画了但看不见」的参数——`sheenReach`/`meniscusStart` 从未接线（停在默认 0 / 1），修复后才有上亮下厚的受光走向，边缘由斜向渐变改成竖向着色，另加两侧端头增厚与 16% 高的镜面线；选中镜片补自己的受光带。为守住 L04，未选目的地由 `textMuted` 改为底栏专用的 `navigationLabel`（浅 #3A444E / 深 #C9D3DD），选中图形由 `accent` 改 `accentStrong`；渲染实测 未选标签 5.66–12.90、选中标签 4.80–12.46、未选图标 5.75–12.17、选中图标 3.87–11.18，最低余量 7%（浅色首屏选中标签 4.80）。镜片受光带做成开关（默认关），顶栏车辆胶囊与设置圆钮观感不变（`apple_polish_ap02_test` 新增用例钉住）。深色不能跟浅色一起薄：选中标签压在品牌蓝图表上，29%→45% 才够 4.5:1，规格 L10 因此给深色单独一档上限。本次仅本地实施；工作区另有 Apple 焕新与 period-header 在途改动，提交只按 hunk 暂存本次文件。真机材质、减透明/高对比映射与合成帧成本仍在 #11/#16/#17。

- 2026-11-18 用户指出「设置」页面（截图为设置 → 地图页）排版对齐失序，要求按克制、精致、一体性强、有秩序感、重排版层级与微动效重做。实施见 docs/implementation/settings-order.md，图证见 docs/implementation/settings-order-renders/，条款依据 apple-polish R22–R24/R27/R30/R32、§4 M08/M11、§5 P12 与 ADR0010 既有决定；玻璃/阴影未入内容层（ADR0013、apple-polish §1.2）。做法：本机配置卡固定「结论→配置→破坏操作」三段（状态块 16/12 内边 + 从状态文字起点到卡右缘的 1px 细线 + Key 摘要行 + 组末独立 error 破坏行，读取失败时清除仍可用）；保存/清除结果句与错误句移出卡片成画布层脚注（保存句精简为「打开详情地图后可查看加载结果。」，删去与状态行重复的「Key 已保存在本机」，不在 D7 冻结清单、教程与测试无引用）；申请帮助与数据使用说明折叠补齐内边距、MileafCopyRow 分隔线画到卡右缘；分组标题/脚注按 R24 对齐卡片内边距。共享组件 additive：MileafGroupHeader 与 MileafDisclosure 新增 inset（默认 0，其余页面零变化），MileafCopyRow 右缘补 cardPad（全库仅本页使用）。状态句换值 120ms 淡入（M08，减动效归零），读屏单一 live region 首帧即新值。新增「秩序断言」测试钉起始线与状态文字偏移；本次文件 analyze 0 诊断，相关 102 用例全过，文案守卫 45=基线；全量残余失败均在在途任务持有的 charging/overview 统计文件。本次已按路径选择性本地提交 86bda7f（只含本切片 36 个文件，未推送；工作树另有 Apple 焕新、底栏、period-header 在途改动未卷入）；真机字体、读屏与性能仍在 #16/#17。

- 2026-11-18 用户以截屏红框指出「充电」页两处（「最近充电」记录卡与「充电地点」分组卡）可读性差、排版与秩序感不好，确认两处都重做。实施见 `docs/implementation/charging-rows.md`，图证见 `docs/implementation/charging-rows-renders/`（含 before 对照与深色 200%），条款依据 apple-polish R21 第 5 条、R22、R23.1、R24（两条起始线）、R25 与焕新规格 R05/R09/R10；未新增颜色/字号/圆角/动效 token。做法：修掉记录行与地点行贴卡片边缘的起始线偏差（行经共享 `_cardRow` 包卡内 16）；结果行由 `Wrap` 多字号混排改为固定读值网格（记录行三格 metricSm：充入/电网用电/费用；地点行两格 metricMd：充入/充入均价，与账目卡同档），标签在上、数值同基线成列，费用口径（币种未记录）落费用格旁注；地点行由三行等权 meta 改为「标题行+覆盖句（N 次中 M 次有费用）+两格主值」；补录胶囊独立成行不串跳；共享 `MetricBlock` 非聚焦标签由 textFaint 回 textSecondary（R23.1，功能文字两级，可见变化为全库网格标签加深一档）；地点行 key 收进 `chargingLocationKey()`。copy guard 基线 charging_page 114→119（新网格语法的新字面量行，无旧文案放行）。测试断言随结构映射规则更新（charging/reading/expansion/method_section/ap10），新增 opt-in 渲染入口 `test/charging_rows_render_test.dart`（skip 机制与 AP07 同）。本次已按路径选择性本地提交（只含本切片文件，未推送；工作树另有 Apple 焕新、底栏、period-header、settings-order 在途改动未卷入）；真机字体、读屏与性能仍在 #16/#17。

- 2026-11-19 用户确认整体 UI/UX 理念迁移增量 ADR0015 的 4 个决策点全部按推荐执行（D1 卡头→焦点值 s12＝PD12；D2 底栏镜片受光带维持默认关；D3 动效时长集合维持 {120…280} 七档；D4 不迁移参考 App 墨色 Hero 材质），并授权按 /implement 实施 DM00–DM08。决定见 `docs/adr/0015-days-matter-language-migration.md`（accepted），条款 MG01–MG09 见 `docs/specs/days-matter-migration.md`（apple-polish §1.4 登记 PD12/PD13、ui-ux-refinement R07 扩展焦点值淡入），分包与提示词见 `docs/specs/days-matter-migration-tickets.md`，实施与验证见 `docs/implementation/days-matter-migration.md`（分包记录 color/icons/state/dm05/dm06/dm07，图册 `days-matter-migration-renders/`）。要点：MileafNumber 值变更 120ms 交叉淡化（PD13/MG08）、概览与行程焦点卡头→主值 s12（PD12/MG06）、StateView/InlineBanner 三要素与空态四档共享构造（MG09）、MileafStatusTone 状态取色映射（MG02）、对比度自动化守卫 60 用例（MG03，textFaint 现值保留裁决）、图标家族统一出口与 25 条读屏语义（MG04）、行程记录行改三格 metricSm 读值网格（MG05）、GroupHeader inset 逐页迁移（MG05b）、内容层玻璃禁令与登记表（MG07）、彩色面积逐页登记 ≤20%（MG01，估算法）。本地提交 7658a57/c2af0c6/738ff58 及页面包选择性提交；overview/drives 两页改动与在途切片同文件叠加暂留工作区（见实施记录「工作区状态」）。待用户裁定：textFaint 4 条豁免组合、停放纹理刻色；遗留：离线档无连通性信号、currency/session_pages tone 化（禁改文件）。未推送；外部 gate（#11/#16/#17）不因本增量关闭。

- 2026-11-19 build 目录清理（用户授权）：删除 `build/` 内全部 32 项、12,747 个文件、19.37 GiB（15.71 GiB 测试/构建缓存、3.56 GiB 双端构建产物与中间件、13 个渲染临时出图目录共 665 张 / 97.5 MiB），保留空目录；判断口径、清理前清单、重建入口与日常约定见 `docs/implementation/build-directory.md`。删除后 `tool/flutterw analyze --no-pub lib test` 仅 1 条既有 info，全量测试 1176 通过 / 55 跳过 / 0 失败。未动 `.dart_tool`、`.cache`（约 17 GiB）、源码与 `docs/` 图册；未做原生构建，真机、真实站点/地图、性能等外部 gate（#11/#16/#17）状态不变；未推送。

- 2026-11-19 用户以 `/implement /hallmark` 要求按参考 App `days-matter-android` 的理念层做一次**全量 UI/UX 重构**，并给出六条硬约束：多彩配色（必须改变「寡淡」，年轻、活泼、明亮）、按钮尽量配图标且同一图标家族、4/8pt 栅格、液态玻璃「合理」使用而非满屏、动效统一、**底部 Tab Bar 不改**。产出决定见 `docs/adr/0016-chromatic-language.md`（accepted，D1–D7），条款 CL01–CL48 见 `docs/specs/chromatic-language.md`，分包与多会话提示词见 `docs/specs/chromatic-language-tickets.md`（MC00–MC12），实施与验证见 `docs/implementation/chromatic-language.md`（分包记录在 `docs/implementation/chromatic-language/`）。要点：把 ADR0006 的「单强调色纪律」升级为「**一个动作色（azure）+ 六个数据身份色相**」——journey 里程 `#2688F5`／energy 能量 `#199698`／efficiency 效率 `#199B52`／cost 费用 `#AA8215`／climate 温度 `#FB3C5A`／dwell 停放 `#BC57FA`，六色在 OKLCH 上锚定同一对比度（浅色图形对白 3.55:1、浅色文字 5.90:1、深色对 #12161C 7.42:1），三级强度 solid/strong/wash（16%/8%）；彩色预算由 MG01 的 ≤20% 收紧为 ≤5%（C>0.04）/≤2%（C>0.12）且 ≥10% 面积只允许 8% tint；图标家族由 25 扩到 29（leaf/thermometer/speed/share）并新增 `MileafActionIcon` 十二项动作映射，按钮图标「在左、间距 s8、只复述词义」；`MileafPullDown` 浮层菜单与地图四枚浮控改玻璃（22σ/1.5，与底栏同参数），弹层明确不叠玻璃；新增 CL22 间距守卫（实测全库仅 1 处豁免）；**实施期裁定 CL13.2**：身份图标不进 `SectionHeader`/`MileafPeriodHeader` 标题行（R24「身份块标题与卡片外缘同左线」优先，`ui_ux_u09d`/`u09e` 钉住）。`analyze --no-pub lib test` 仅 1 条既有 info，全量 **1334 通过 / 55 跳过 / 0 失败**（基线 1176，新增 158 个用例）。遗留：图册未采（MC12 部分）、`InlineBanner` 重试与地图「查看完整地图」两处图标未配、文案守卫口径建议由行计数改为字面量集合。未推送；真机、真实底图/地图、性能等外部 gate（#11/#16/#17）不因本增量关闭。

---

## 2026-11-19 之后

- 2026-11-19 图册第三轮归档（用户授权：「剩四个也被取代的整册，一并对齐」）：删除 `apple-polish-renders`（442 张 / 60 MB，ADR 0014）、`readability-renders`（320 张 / 46 MB）、`appearance-v2-renders`（156 张 / 28 MB，ADR 0006）、`a-renders`（156 张 / 25 MB，ADR 0003），各留 README（恢复提交 `34eb042`）；12 条指向已删子目录 README 的链接改指 `a-renders/README.md`。三轮合计归档 4682 张 PNG，`docs/` 558 MB → 60 MB。政策随之更新：只保留切片证据图册，整册被取代即归档。


- 2026-11-19 图册第二轮归档（用户授权：「2. 两代旧图册归档 已经被替代的可以删除」）：删除 `ui-ux-refinement-renders`（1850 张 / 214 MiB，ADR 0011）与 `apple-design-renewal-renders`（1057 张 / 125 MiB，ADR 0012）的图片、`index.html` 与 manifest，各留 README（恢复提交 `9f4e0b1`）；`docs/specs/apple-design-renewal.md` §2.2 的 5 处目视引用与 `U08.md` 的 manifest 链接改为「（图已归档）」文字。记录见 `docs/implementation/render-archive.md` 第二轮归档一节，索引与结构记录同步更新。


- 2026-11-19 结构梳理与索引重建（用户指令：多 Agent 编码导致结构混乱、build 目录混乱，只有软链接与 creator/ 是手工加的；要求梳理 AGENTS.md、docs 与代码结构后合并提交并推送 main）。做法：清理未跟踪垃圾（build 863 MB→64 MB 只留 releases APK、.dsh-tmp、.hallmark、.claude、.DS_Store）；新增 docs/agents/repo-layout.md（顶层允许项、可删性、lib/test/tool/docs 约定）、docs/README.md、docs/adr/README.md、docs/implementation/README.md 三份索引；AGENTS.md 由 77 行历史改为 6 节规则，历史迁入本文件；根 README 更新到 0.1.3+4 与 ADR 0016；修复 6 条文档死链。未改动 lib/test/android/ios，未删除任何已入库文件。记录见 docs/implementation/repo-structure.md。


本文件继续接收新的逐条记录：每次改动收口时追加一条，写清日期、触发（用户指令原话关键部分）、落地（代码／文档路径）、验证与仍未关闭的外部条件。`AGENTS.md` 只在这些记录**改变了长期规则**时同步改一行。

- 2026-11-19 鲜明度 v2（用户原话要点：「引用对话的这次修改…比较成功…但我觉得还是比较收敛，不够鲜明活泼。…配色还可以再活泼、再鲜明、再大胆一点」）。诊断：ADR 0016 把 1 个色相扩到 7 个，但彩色仍只落在细线（1.5–2.0px）、8% 洗色与 20 号读数上，逐像素实测 C>0.04 的像素占比只有 0.5–3.9%（行程/充电几乎为 0）。做法：新增 L=0.74 的亮面档（`MileafHueVivid`，彩度取色域边界 96%，配墨字 7.3–8.5:1），洗色三档改以亮面为原料并反解到 24%/22%（上限由 strong 4.5:1 决定，不是面积），图表面积填充 40%→6% + 线柱改 strong（6.2→2.6 宽、柱 12→16），大号读数（40/32/24 号）改取 solid，统计根页 2×2 章节卡改浅色 55% 深洗底 + 墨字，行程/充电记录分组卡取所属域洗底。代码：`tokens.dart`（亮面 + 四档洗色 + 图表度量）、`semantic.dart`（vivid/veil/onVivid）、`charts.dart`、`metric.dart`、`module.dart`（`MileafCardEmphasis`、`MileafGroupCard.hue`）、`statistics_insights_page.dart`、`drives_page.dart`、`charging_page.dart`。文档：ADR 0017（取代 0016 的 D2/D3）、规格 §12 CL49–CL58、实施记录 `chromatic-intensity.md` + 8 张样张、三份索引与 AGENTS 同步。验证：新增 `chromatic_intensity_guard_test.dart`（12 用例），全量 **1347 通过 / 56 跳过 / 0 失败**，`analyze lib test` 仅剩 1 条既有 info（顺带修掉上一轮 format 提交引入的 `curly_braces_in_flow_control_structures`）。外部 gate #11/#16/#17 不因本轮关闭；未推送。

- 2026-11-19 用户以第二次截屏红框要求按 /implement 修正「概览」读数头第三行：红框 ①「上月同期 10月1日–19日 0 km，多 92 km」仍折两行，红框 ② 读数头尾部 ‹ › 步进。诊断（代码事实）：11-18 的第一版只把字号 `subheadline` 15 降到 `footnote` 13，且行宽算式只减了一侧页边距与一侧卡内边距（439 − 24 − 40 − 88 = 287）。第三行可用宽 = 屏宽 − `pageInset`（<390 取 20、≥390 取 24）×2 − 卡内边距×2 − `stepHit` 44×2（375 屏焦点卡 12 内边只剩 223、专题卡 16 内边 215；393 屏 233、430 屏 270），卡内宽（不扣步进）311 / 303 / 321 / 358；13pt 下这句 PingFang SC 实宽 248（电耗句 302），所以 13pt 只在 ≥408 屏成立，而旧测试 harness 宽度（375 − 88 = 287）比真机宽 72——测试绿、真机红。做法：`MileafChartReadout` 把第三行移出步进所在的 `Row`，跨满整卡内宽（新增 `MileafChartGrammar.contextRowKey` 钉行盒宽度），第三行高度预留改按整卡宽测行数；可见第三行移入 `ExcludeSemantics`（朗读仍由 live region 的 `sentence` 一次说全，不进第二遍）；步进位置与 44 命中、日期行、数值行、紧凑读数行、`readoutBuilder` 版式不变，概览／统计区间／停放三处调用方自动同享。记录见 `docs/implementation/readout-context-row.md` §5，规格 `docs/specs/apple-polish.md` R29「完整读数头」表第 1/3 行同步。测试：重写 `test/chart_context_row_test.dart`（303/321/358 三档真机卡宽 + 行盒宽度断言，旧布局在此为卡宽 − 88 必红），`test/overview_reading_test.dart` 两条第三行断言改按图表框取可见句 + live region 朗读句（并补 `ensureSemantics`）。验证：`analyze --no-pub lib test` 仅 1 条既有 info；全量 1356 通过 / 57 跳过 / 0 失败（同轮工作区另有在途切片的 chip_row/statistics_conditions 改动与其新用例，未被本次改动卷入）；真字渲染 `build/context-row-renders/context-row-393.png`（393 屏、PingFang 实宽）确认一行、步进不压句。已知余量：375 屏电耗句 302 只剩 1pt，若真机仍折行需用户裁定改文案（省重复单位）或 `cardPad` 16→12；200% 大字仍自然折行。本次未提交、未推送；外部 gate #11/#16/#17 不因本轮关闭。

- 2026-11-19 用户以三张截图红框要求按 /implement 修「统计模块 → 查看对比明细（该入口经 selectTopic('energy') 进入能耗专题 P08）」整页显示错乱：① 结论卡与主图卡之间没有间距、两处圆角相切成沙漏（元素堆叠）；② 点图上各温度组的读数叠在一起；③ 温度组分段轨道折成一个团块；④「查看这些行程」与同页卡片不对齐；⑤「短途、中途与长途」的行内文字被压成一字一行。诊断：五处是同一类缺陷的不同侧面——本页是全仓**唯一**把服务端浮点原样上屏的页面（`conditionsValue = num.toString()`，读数把行宽吃光，距离行的标题列因此被压成一字一行），另有三处漏项（相邻卡缺 `cardInset`、页尾「关于这些数据」缺 `section`、下钻行二次套 `pageInset` 又用 `section` 且未给行尾箭头）与两处未按规范降级（自绘读数标签只有 clamp、多行轨道仍画胶囊）。做法：① 字段级展示舍入（Wh/km 与速度整数、距离 1 位、kWh ≤2 位去尾零、计数整数、组边界保留 1 位小数，全部走 `number_format`，读屏同源）；② 卡间补 `MileafSpace.cardInset`（R24/CL20，与 P10/P11 同构；含下钻行），页尾说明补 `section`；③ 新增 `conditionsValueLabelOffsets`（锚点为选中组、超宽或重叠的读数不画，返回每组的左缘或 null）；④ `ChipRow` 轨道半径按行数分档——单行仍是胶囊，折行退回内容容器 `MileafRadius.lg`（R24/CL21 形状语言的推导；多行轨道在规范里**没有条文**，已在记录 §3 单一口径登记，未新增 token）；⑤ 下钻行去掉二次内缩、补 `trailing` chevron（CP06；CL14 的行首动作图标因缺字形登记为待补）；⑥ 结论卡 metricLg 读数按 CL55 由硬编码 `strong` 改 `solid`。新夹具（`test/support/raw_conditions_fixture.dart`：高精度合成浮点 + 13 组密集形态）又暴露并修掉一个既有缺陷：窄屏大字多组时轴标签 `clamp` 下界大于上界抛 `ArgumentError`（R03「图轴可减 tick，不能裁字」→ 比绘图区宽的标签整条跳过）。实测减量：13 组在 390/100% 放行 7 个读数、390/200% 放行 3 个，分段控件 2 列 × 7 行。测试：新增 `statistics_conditions_layout_test.dart`（9 例）+ `apple_polish_ap03_test` 1 例多行轨道半径，另有 opt-in 渲染入口 `statistics_conditions_raw_render_test.dart`。记录 `docs/implementation/statistics-conditions-layout.md` + 切片图册 `statistics-conditions-renders/`（8 张），索引只动 `docs/implementation/README.md`（§4 记录表、§7 图册表、头行计数 77→78 / 34→35；本切片没有新 ADR，`docs/README.md` 与 `docs/adr/README.md` 无需改动）。范围外并已登记：P09 卡间用 32 与 P10/P11/P08 的 12 不一致、P07 同样有两处 0 间距、真实 8–13 组的分段信息架构（附实测数字）、结论卡是否补域 tint、Wh/km 与 `statistics_insights_page._whKm` 的精度分叉、读屏「净电耗」措辞。验证：`analyze --no-pub lib test` 仅 1 条既有 info，全量 1359 通过 / 57 跳过 / 0 失败（HEAD 基线 1347/56，本切片 +10 例，含 1 例 opt-in 渲染入口默认跳过）。按 `AGENTS.md` 未提交、未推送；外部 gate #11/#16/#17 不因本轮关闭。

- 2026-11-19 用户裁定「全部按照推荐实施」后，把能耗专题记录里的七项待裁定项全部落地（细节见 `docs/implementation/statistics-conditions-layout.md` §8）：① 结论卡补 CL02/CL06 焦点卡背板（`hue: efficiency`），读数按 CL51「洗色面上前景取 strong」回退到 strong——第一轮按 CL55 取的 solid 只适用于直接压在 surface 上的读数（`MetricBlock` 的样本明细仍是 solid）；② CL14 行首动作图标用既有的 `MileafIconName.route`（行程＝路线）+ `hue: journey`，撤销第一轮「缺字形」的登记；③ CP02 词表收敛：结论卡读屏、「暂无电耗」与点图逐组读屏三处去「净」（`ui_ux_u09b_test` 三处断言同步）；④ 真实 8–13 组的密集形态改用下拉——组数 > `conditionsSegmentLimit`(6) 时 `MileafPullDown` 只显示当前组、完整清单进浮层纵向排列（R03「互斥控件不足时改两行/纵向选项」+ R27「每行至多 3 项」+ R09「不产生三行胶囊残片」），≤6 组仍用胶囊分段；下拉不给 `label` 是为守住「文案守卫基线只许下降」；⑤ P09 补能「结论卡 → 趋势图」由 `section`(32) 改 `cardInset`(12)，与 P10/P08 同构；⑥ P07 节奏补齐页面节奏（结论卡 → 「每日里程」及后续三个带区块标题的节各 32，页尾说明 32）；⑦ 电耗精度跨页统一——`statistics_insights_page._whKm` 由「带小数时保留 1 位」改为按 Spec mobile-v1 §11 取整，统计根页 187.5 Wh/km → 188 Wh/km（`statistics_insights_test`、`ui_ux_u08_test` 共 5 处断言同步）。新增 2 例（结论卡焦点卡色/图标、13 组下拉切组）。验证：`analyze --no-pub lib test` 仍只有 1 条既有 info，`dart format` 无变更，全量 **1361 通过 / 57 跳过 / 0 失败**；样张按新形态重渲（`statistics-conditions-renders/` 8 张）。按 `AGENTS.md` 仍未提交、未推送；外部 gate #11/#16/#17 不因本轮关闭。

- 2026-11-20 用户以**整页红框**截图（无文字）要求修「统计 → 全部指标」索引页（P15）。诊断为三处同一后果的偏差：本页是全仓唯一在两个方向上都把间距写成 0 的二级页——① 首张卡顶在导航栏底缘（`pagePadding` 取默认 `top: 0`，全仓 16 处调用里只有本页与根页 `longTopics` 用 0，其余 P07/P08/P09/P10/P11 为 `s8`、设置与概览为 `s12`；R24 的间距表没有 0 这一档）；② 页尾说明行顶在卡片底缘（R24「区块与区块 32」，`MileafDataNotes` 不自带上边距、由调用方给）；③ 页尾是**裸** `MileafDisclosure(label: '数据说明')` 落在画布层——行首对齐页面边距 20、行尾箭头落在页面右缘 340，比上方卡内指标行的 324 右移 16，且不是 R30.2/PD08 的「分组标题 + 一张分组卡」。做法：`top: MileafSpace.s8`；页尾外层补 `Padding(top: MileafSpace.section)` 并换成 `MileafDataNotes`（`caliber`「各专题只回答一个问题…」+ `time`「沿用当前车辆与期间；统计时区 $timezone。」，两条原文逐字保留）；未改任何共享组件（`MileafGroupCard`/`MileafGroupRow`/`MileafDisclosure`/`MileafDataNotes`/`pagePadding` 签名与实现全未动），5 行的图标与色相（CL12/D4）不变。测试：新增 `test/statistics_all_metrics_layout_test.dart`（7 例：页首 8、页尾 32、R30.2 形式与旧名目退出、说明行落内边距且行尾箭头同线、R30.2 固定顺序、默认折叠与展开读时区、320×200% 逐屏无溢出）；`apple_polish_ap11_test.dart` 的「全部指标」用例按新形式改写定位（`数据说明`→`口径与估算`、`MileafDisclosure` 1→2），业务断言未放宽；`apple_polish_ap11_render_test.dart` 为该页补 390 / 深色 / 200% / 展开页尾四个机位。文案守卫：`statistics_insights_page.dart` 中文字面量行数下降 1（`label: '数据说明'` 退出），基线随之由 118 收紧到 117。记录 `docs/implementation/statistics-all-metrics-layout.md` + 切片图册 `statistics-all-metrics-renders/`（5 张），索引只动 `docs/implementation/README.md`（§4 记录表、§7 图册表、头行计数 78→79 / 35→36；本切片没有新 ADR，`docs/README.md` 与 `docs/adr/README.md` 无需改动）。验证：`analyze --no-pub lib test` 仅 1 条既有 info，`dart format` 0 变更，定向 96 通过 / 1 跳过，全量 **1368 通过 / 57 跳过 / 0 失败**（HEAD 基线 1347/56，本切片 +7 例；余下增量来自同一工作区的并行会话）。双轴审查（两个独立上下文）各提 2 条硬项已修：记录补基线提交、夹具描述改准、文案守卫基线收紧、行距断言不写进页面侧；推断值（「导航栏 → 首卡 8」R24 表里没有这一行）已在代码注释与记录中标注为推断。范围外并已登记：`原始统计指标` 的 16 字 meta 在 360 宽断出孤字「细」（属文案长度而非间距，按 §8 需用户确认候选改写）、`longTopics()` 的 `top: 0`、P09 卡间 32 与 P10/P08 的 12 不一致、索引行色相是字面量而非 `MileafDataDomain.*.hue`。按 `AGENTS.md` 未提交、未推送；外部 gate #11/#16/#17 不因本轮关闭。
- 2026-11-20 用户就上一轮 §4 登记的孤字项回复「『原始统计指标』的 16 字 meta 在 360 宽断出孤字『细』 授权按照推荐实施」，即按记录里列出的具体候选落地。做法：`_AllMetricsPage` 的 `'legacy'` 记录说明由 `驾驶与充电的区间指标、时间桶明细`（16 字）改为 `驾驶与充电的区间指标与时间桶`（14 字）。依据：360 宽的单行预算 = 卡宽 320 − 行内边距 32 − 行首图标列 32 − 行尾箭头列 28 = 228，每字 ≈14.8 ⇒ 最多 15 字，16 字差 9 就换行、末行只剩「细」并把该行撑到 85。两条适用条款都已核对：R30.1 允许限定占两行、R24 允许记录行自然增高、R03 原文「证据字段可折行」——所以**这不是条款违规，是排版判断题**，唯一事实依据是 360 宽的单行预算 228，记录已按此如实改写（初稿曾误引 CP09/R02/R03 作依据，双轴审查逐条驳回后修正）。守卫：`「原始统计指标」的说明在 360 宽单行，五行行高一致`（与同页单行说明同高 + 五行彼此等高且每行 ≥ 64，不把 R24 的最小高当固定高）与 `窄屏 320 宽最多折成两行，不再继续膨胀`（纯几何）。孤字不变量（末行 ≥2 字）**只实测记录、不进断言**：判末行字数在 Flutter 侧只能靠 `TextPainter` 预估，而 `docs/specs/charging-method-share-ring.md:208` 明文禁止（初稿写过该 helper，审查后删除）。320 宽实测排成「驾驶与充电的区间指标与时」/「间桶」，末行 2 字已无孤字，但「时间桶」会被拆开；加上去掉「明细」属**含义收窄**（目的地页分组标题仍是「时间桶明细」），两条一并登记在记录 §4 第 1、2 条，并给出 ≤12 字与「保留明细的等长串」两个候选。文案守卫基线不变（改字不增减中文字面量行数，仍为 117）。样张按新文案重渲 5 张。验证：`analyze` 仅 1 条既有 info，`dart format` 0 变更，全量 **1370 通过 / 57 跳过 / 0 失败**（本轮 +2 例）。按 `AGENTS.md` 仍未提交、未推送；外部 gate #11/#16/#17 不因本轮关闭。
- 2026-11-20 用户指令「更新一下 JAVA_HOME 路径，不要写死，取环境变量的 JAVA_HOME 的值」并确认已自行调整。诊断：`sdkm/sdkm_env.sh:8` 原本写 `export JAVA_HOME="…/sdkm/links/java/HOME"`，而 `links/java` 直接就是 JDK 根（`bin`/`conf`/`lib` 在它下面，没有 `Home`/`HOME` 子目录），所以该值悬空；DSH 进程还继承了启动时的另一个悬空值 `…/links/java/Home`。两种写法都指向不存在的目录，`tool/flutterw android assembleRelease` 第一次直接报 `JAVA_HOME is set to an invalid directory`。做法：把定义改为 `…/sdkm/links/java`（**用稳定软链、不钉 store 里的版本目录**，随 `sdkm switch java` 走），这是全局工具配置文件，本次改动由该指令授权；`sdkm env` 本身已不再输出 `JAVA_HOME`（只导出 PATH），所以 sdkm 重新生成该文件时可能整行消失，届时需在 `~/.devrc` 或 `~/.zshrc` 的 sdkm 段之后补一行。构建侧改为在命令里 `. sdkm/sdkm_env.sh` 后直接用 `$JAVA_HOME`（不再写死绝对路径）；重打包成功，APK 与上一版**逐字节相同**（sha256 `912842fd…`，Gradle 打包可复现）。`docs/implementation/toolchain.md` 的 JDK 条目由「固定 Zulu 21.0.10」改为「取环境变量 `JAVA_HOME` 的值（本机现为 Temurin 25.0.5.1，此前验证记录为 Zulu 21.0.10）」；注意这意味着**当前包的构建 JDK 与 final-verification 记录的 Zulu21 不是同一套工具链**，不能拿它充当那份证据。按 `AGENTS.md` 未提交、未推送。
- 2026-11-24 用户要求参考本地 Days Matter Android 的设计理念，交付行笺全量视觉改造方案与多会话实施提示词。以 ADR 0017 和含统计布局修复的工作区为基线，新增 proposed [ADR 0018](../adr/0018-visual-hierarchy.md)、[VH01–VH14](../specs/visual-hierarchy.md)、[VH-T00–VH-T09](../specs/visual-hierarchy-tickets.md) 与[核验记录](../implementation/visual-hierarchy-plan.md)。同步三份索引。提议加重数据焦点色面，统一底栏之外的玻璃和异常反馈。焦点辅助文字静态合成最低浅 7.44:1／深 6.60:1，非底栏玻璃辅助文字极端底最低浅 4.70:1／深 6.54:1。本轮交付限于文档。基线分析为 1 条既有 info，格式检查 282 文件无变化，全量 1370 通过／57 跳过／0 失败。页级样张、交互与 #11/#16/#17 外部门槛留待实施验证。本轮未提交、未推送。
- 2026-11-24 用户要求按最新代码构建 Android arm64 release APK。以本地 `b1d86ba` 和当前未提交源码为输入，使用既有 `JAVA_HOME` 和 `tool/flutterw android assembleRelease` 的 arm64 单 ABI 参数，隔离探针通过，Gradle 构建成功。产物 `build/app/outputs/apk/release/app-arm64-v8a-release.apk`，版本 0.1.3+4，67,435,843 字节，SHA-256 `912842fde2fb265f57cef69593f80062b7e7c481e8f95cd3a8a29afd1097f2cf`。APK 仅含 `arm64-v8a`，研发签名 v2 和 16 KiB ZIP 对齐校验通过。此次构建未安装到设备，外部验收状态维持原记录。
- 2026-11-24 用户反馈 APK 外观没变，随后指出实现的第一版暗色焦点样张仍缺少明亮感和玻璃层次。前一包仅打包旧视觉。现落实 [ADR 0018](../adr/0018-visual-hierarchy.md) 的配色与控件玻璃切片：浅色主焦点 48% 亮面叠白，深色 32% 叠石板，记录和绘图使用中性表面；局部读数和焦点模式同步换档。顶栏、期间镜片、概览电量仪表、两类菜单和地图浮控使用控件材质，原生地图落实色回退，底栏默认渲染路径参数保持。四根页浅深与滚动验证见 `build/luminous-visual-renders/`。全量 1371 通过、57 跳过、0 失败；分析仅 1 条既有 info，格式 282 文件零改动。arm64 release APK `build/releases/mileaf-0.1.3+4-arm64-visual-67f0c37c.apk` 签名、ABI 和 16 KiB 对齐通过；后续真机合成、真实站点、真实地图及设备性能验收仍按 #11/#16/#17。未提交、未推送。

- 2026-11-24 用户确认「天蓝与薄荷」配色并要求更新文档后实施。已新增 [ADR 0021](../adr/0021-sky-mint-palette.md)、[VH23–VH26](../specs/visual-hierarchy.md#11-天蓝与薄荷) 和 [VH-T13–VH-T15](../specs/visual-hierarchy-tickets.md#5-天蓝与薄荷实施会话)，同步索引。配色落实到全站原有布局，实色底栏与玻璃参数、插值及反馈沿用既有路径。标准／规格审查修正跨页费用档、缺失图形取色、系列图例和深色镜片边界。全量 1318 通过、57 跳过、0 失败；282 个文件格式无变化，分析只报告既有 info，16 张浅深样张通过。Android arm64 Release 签名、ABI 和 16 KiB 对齐均通过。路径、摘要及外部待验项见[实施记录](../implementation/visual-hierarchy-plan.md#天蓝与薄荷实施)。工作区在途改动保留，本轮未提交或推送。

- 2026-11-24 用户授权提交推送 `main` 并按交付证据收口 GitHub Issues。提交范围包括 ADR 0018–0021、统计版式、概览读数及配套验证。发布复核将 P08 样本替换为高精度合成值并重出 8 张样张，按实际行数为大字温区提供下拉，补齐触控、读屏点击与菜单文字换行。路线速写按行程域取色。定向回归与光栅渲染通过，最终全量 1319 通过 / 57 跳过 / 0 失败，282 文件格式无差异，静态分析仅既有 1 条 info。票据收口口径为 #22–#26、#28–#40 的可验证交付，#27 早期具名视觉验收及 #1/#11/#16/#17 的首版和外部验收分别保留。

- 2026-12-08 用户以概览截图要求车辆胶囊与设置圆钮等高并对齐标题。共用根页顶栏以大标题基准字号 34 为镜片高度，同排时垂直居中，iOS／Android 命中高度分别为 44／48。标准／规格双轴复核确认交互填色贴合镜片、焦点环外扩 2。见 [AP02 实施记录](../implementation/apple-polish/AP02.md#12-顶栏镜片等高2026-12-08)。浅深渲染、顶栏回归和文案守卫通过。全量 1320 通过 / 57 跳过 / 0 失败，282 文件格式无差异，静态分析仅既有 1 条 info。

- 2026-12-08 用户以截图指出「统计 → 能耗」日期口径行上下拥挤。沿 R24/R25 的层级用既有间距档位整理页面。问题标题到日期为 8，日期到首卡为 12。结论卡分开缺失读数说明与样本提示，主值到紧邻说明为 4。图表标题、绘图区、温度分段与分组脚注补齐留白。新增页面间距回归，覆盖缺失和有效读数。全量 1323 通过 / 57 跳过 / 0 失败，含并行的温区分段改动。文案守卫通过，282 文件格式无差异，分析仅既有 1 条 info。Flutter 渲染矩阵通过，360 宽常用字号下浅深模式首屏均完整显示 200 高的主图。

- 2026-12-08 用户要求「统计 → 能耗」每行两个温度组按钮铺满图表卡片内容区。能耗页启用 `ChipRow` 的两项行扩展，按原有折行结果分配按钮宽度，选中底与实际按钮位置和宽度同步。标准／规格双轴复核覆盖 2×2 与 3＋2，回归验证铺满、点击选组和选中底对齐，窄屏大字继续使用原有下拉规则。全量 1323 通过 / 57 跳过 / 0 失败，文案守卫通过，282 文件格式无差异，静态分析仅既有 1 条 info。

- 2026-12-08 用户授权清理 `build/`、重建 Android arm64 Release 并将顶栏与能耗页改动提交推送 `main`。清理前约 840 MiB，确认目录清空后运行 `tool/flutterw android assembleRelease` 的 arm64 单 ABI 入口，隔离探针通过。产物 `build/app/outputs/apk/release/app-arm64-v8a-release.apk` 为 `0.1.3+4`，使用项目研发签名，v2 签名、arm64-v8a 和 16 KiB ZIP 对齐校验通过。SHA-256 `b775b3278e7c04d47dc8dd48520f9455e088079c5467fd31e673b6276c15822e`。构建对应的 Dart 源码沿用上条全量测试结果，本轮复核了格式和静态分析。

- 2026-12-14 用户确认全部推荐方向及首批七项，本轮只整理文档。[ADR 0022](../adr/0022-owner-experience.md)、[增量规格](../specs/owner-experience.md) 与 [27 张本地票据](../specs/owner-experience-tickets.md) 覆盖 23 项建议。更新接口对照、历史接续和三份索引。规范审查补齐文件归属与并行规则，规格审查对齐前置依赖、续航文案和固件单独可用场景。核对新增链接、条款覆盖、依赖顺序、Server 0.4.0 契约摘要与能力键。未实施代码、验证真实站点或创建 GitHub Issue。

- 2026-12-14 [车主体验 S01](../implementation/owner-experience/S01.md) 基于 67a4c12 完成 OX-A00、A01。本地核对 Server ccc4d3c 的 0.4.0 声明与充电记录算法，分开状态、采样和刷新时间，修正长期续航结论与读屏、减弱动效时说明展开异常。四页前后各 32 张，非概览 24 张一致。定向 128 通过、1 跳过，全量 1323 → 1325 通过、57 跳过、0 失败，格式 282 文件无变化，守卫 2 通过，概览上限 141 → 140，分析仅 AP10:342 既有 info。AP08 有效视口预算仍待复核，实站、真机、底图、性能、Grafana 未验。未暂存、提交或推送。

- 2026-12-14 用户授权第一轮复核后仅在 main 提交，不推送。基于 67a4c12 修正单项车况读数的时间标签、统计刷新失败时的时间含义及减少动效下展开后改字号异常。新增 4 个回归用例，集中观测文案并补齐交接。全量 1329 通过、57 跳过、0 失败。修正 AP12b 点击定位后定向 135 通过、1 跳过，格式 283 文件无变化，文案与裸值守卫通过，分析仅 AP10:342 既有 info。S02 接手日期与页面，S03 独立处理只读契约。AP08 既有首屏绘图区限制与外部待验项见 [S01](../implementation/owner-experience/S01.md)。

- 2026-12-15 用户授权第二轮仅在 main 单独提交，不推送。对照 67a4c12 与 1537a3d 复核 [S02 日期](../implementation/owner-experience/S02.md) 和 [S03 只读契约](../implementation/owner-experience/S03.md)。修正嵌入专题空时段异常与充电独立截止日，归并日期控件、文案与窗口校验。复现冻结与生成，费用切片不变。定向 107 通过，全量 1353 通过、57 跳过、0 失败，格式 291 文件无变化，文案、裸值守卫通过，分析仅 AP10:342 既有 info。S04 可启动。AP08 首屏偏差、实站、真机、底图、性能及 Grafana 对账仍待验。

- 2026-12-15 [车主体验 S04 查当天](../implementation/owner-experience/S04.md) 以 67a4c12 为设计基线、1358e33 为代码基线，完成 OX-A03／U03 和双轴审查。概览、统计复用行程及充电列表，按实际窗口和归期下钻，换时区清除旧选日。定向 234 通过、1 跳过，全量 1363 通过、57 跳过、0 失败。格式 294 文件无变化，文案和裸值守卫通过，分析仅 AP10:342 既有 info。四页 32 张合成样张，实站、真机及外部验收未做。未暂存、提交或推送。

- 2026-12-15 用户授权第三轮在 main 单独提交，不推送。对照 67a4c12 和 1358e33 复核 [S04](../implementation/owner-experience/S04.md)。统一日周月下钻范围、刻度与读屏，校验回显，区分充电缺测和真实零，固定单日查询截止，校正 AP07 窗口外月桶样本。定向 147 通过、1 跳过，复验 66 通过。全量 1366 通过、57 跳过、0 失败。格式 294 文件无变化，分析仅 AP10:342 既有 info，文案和裸值守卫通过。S05、S06 可并行。既有 AP08 首屏偏差和外部验收仍待复核。

- 2026-12-15 第四轮对照 67a4c12 与 a93b4dc 复核 [S05](../implementation/owner-experience/S05.md) 和 [S06](../implementation/owner-experience/S06.md)，按授权仅在 main 本地提交。修正缺费实际截止、异常覆盖、返回位置和进行中状态，修正历史断点截断、切车隔离、缺值选点、失败重试与时间来源。定向 140 通过，全量 1438 通过、69 跳过、0 失败。渲染和入口复验 17 通过，共 29 张合成样张。格式 305 文件无变化，分析仅 AP10:342 既有 info。S07、S08 依赖就绪，概览单写归 S08。AP08 与外部验收仍待复核。

- 2026-12-15 第五轮对照 67a4c12 和 cc47a8a 复核 [S07](../implementation/owner-experience/S07.md) 与 [S08](../implementation/owner-experience/S08.md)，按授权仅在 main 本地提交。修复仅时间线误提示、活动并发与分页范围、概览币种、换车摘要隔离及样本不足状态。定向 124 项通过，含文案和裸值守卫。全量 1529 通过、86 跳过、0 失败。格式检查 322 文件无变更，分析仅 AP10:342 既有 info（退出 1）。 另跑渲染 28 项通过。S09 可启动，AP08 安全区偏差与外部验证仍待复核。

- 2026-12-15 [S09 / OX-A10](../implementation/owner-experience/S09.md) 固定 67a4c12 复核 A 批。修复概览命中与有效视口、历史轴读数、跨窗口活动和失败重试。定向 280 通过，全量 1534 通过、85 跳过、0 失败。分析仅 AP10:342 既有 info，格式 324 文件无变化，守卫通过。Flutter 合成原图 110 张。外部验收保留，未提交。

- 2026-12-15 按用户要求将版本名改为 0.1.4，沿用工作区构建号 5。通过 tool/flutterw android assembleRelease 构建 ARM64 单架构 APK，核对包内版本、arm64-v8a、研发签名和 16 KiB ZIP 对齐。SHA-256 `afd4ab2c3ed245c514df76eb624f4a86ec0306d4516aae1d34ea88a5d8e36f39`。

- 2026-12-16 用户以两张截图红框要求按 /implement 修两处样式：①「概览」车辆总览卡里的「电量历史」与上方按钮同一左对齐；②「电量与活动 → 电量历史」的指标按钮一行两个、与上方元素一样铺满整行。诊断（代码事实 + 逐像素实测）：① `overview_page.dart` 的 `historyEntry()` 外层套了 `Padding(left: MileafSpace.s8)`，入口命中区与文字因此比卡内「额定续航，非实时」右移 8pt；同为卡内入口的 `vehicleEntry()` 落在顶部状态行右侧、缩进是刻意的，两者被同一段代码处理才出错。② `battery_history_page.dart` 的指标 `ChipRow` 未传 `equalWidth`，`ChipRow._Metrics` 因此落紧凑分支，四项两列只占 `min(inner, 2×preferred)`＝180/310（58%），第二行「额定续航／理想续航」贴左、右侧留白。做法：① 去掉 `historyEntry()` 的 `left` 缩进，让入口与卡内文字共用同一左缘（`vehicleEntry()` 不动）；② 指标 `ChipRow` 加 `equalWidth: true`，与既有指标组一致（`_metricTabs`、统计根页、统计充电页、充电页都传该参数；`statistics_conditions_page.dart` 用 `expandTwoItemRows` 是因温度标签需按标签宽度优先，本页无此约束，且手机宽度（≤430）下两者几何相同）。窗口行 3 项维持紧凑：传 `equalWidth` 会因 preferred 133 > inner/2 折成 2+1 行并让「近 24 小时」被 ellipsis，故两行轨道右端仍差 40px，视觉可接受。测试：新增 3 例——`overview_battery_entry_test.dart` 320×800 折行后入口与卡内文字同一左缘（修前 `Expected: 36.0 (±0.5) Actual: <44.0>`）、`battery_history_page_test.dart` 390 宽指标轨道宽＝卡内容宽 310 且两行两列等宽同缘（修前 `Actual: <180.0>`）、320 宽 200% 字号不溢出。验证：`analyze --no-pub lib test` 仅 AP10:342 既有 info，`dart format` 324 文件 0 变更，文案与裸值守卫通过，全量 **1537 通过 / 85 跳过 / 0 失败**（S09 记录基线 1534/85，本轮 +3 例）；合成样张（电量与活动 390／360／200% 字号、概览 320）确认指标轨道铺满内容宽、概览入口与上方文字同缘。按用户授权当日分两次本地提交：先提交工作区在途的 S09 切片 `6963666`，本轮修复再单独一条（该切片重构了概览车况卡，本轮的左对齐修复长在其新布局上，单独摘出会让新用例在旧结构上失败）；随后按用户指令推送 `main`，`origin/main` 由 `6e54f71` 前进到 `1872bf9`。外部 gate #11/#16/#17 不因本轮关闭。

- 2026-12-16 Prism 全量 UI 重构进入文档与实施：用户给出 Prism 任务书与 390×844 一次性评审原型（`?variant=A..D` 对应概览/行程/充电/统计，浅深并排），要求不新增业务功能、把全部页面收敛到一套可推导参数。落位 [ADR 0023](../adr/0023-prism-ui-system.md) → [Prism 规格 S01–S18](../specs/prism-ui-system.md)（421 行）→ [PR-00…PR-19 票据](../specs/prism-ui-system-tickets.md)（333 行）→ [实施总账](../implementation/prism-ui-redesign.md)（160 行）+ [分包目录约定](../implementation/prism-ui-redesign/README.md)（64 行）。P01 设计系统已落代码（token、语义、间距、字体、圆角、图表、图标、材质与共用控件），P03 概览首轮已实施并渲染，其余分包待开始。基线：`analyze --no-pub lib test` 仅 `test/apple_polish_ap10_test.dart:342:48` 既有 info（退出 1）、`analyze --no-pub lib` 无诊断、全量 **1537 通过 / 85 跳过 / 0 失败**、概览渲染 4 case 32 张。最终视觉效果仍待用户评审，不得记为已验收；外部 gate #11/#16/#17 不因本轮关闭。未暂存、提交或推送。

- 2026-12-16 Prism 收口轮：按任务书把 PR-01…PR-19 分包主体落到代码，文档侧新增 8 份合并分包记录（[PR-04 行程](../implementation/prism-ui-redesign/PR-04-drives.md)、[PR-05 行程详情与地图](../implementation/prism-ui-redesign/PR-05-drive-detail-map.md)、[PR-06/07 充电](../implementation/prism-ui-redesign/PR-06-07-charging.md)、[PR-08/09 统计](../implementation/prism-ui-redesign/PR-08-09-statistics.md)、[PR-10/11 电量与车况](../implementation/prism-ui-redesign/PR-10-11-history-vehicle.md)、[PR-12/13 设置与连接](../implementation/prism-ui-redesign/PR-12-13-settings-onboarding.md)、[PR-14…18 系统层](../implementation/prism-ui-redesign/PR-14-18-system.md)、[PR-19 渲染](../implementation/prism-ui-redesign/PR-19-renders.md)），并重写[总账](../implementation/prism-ui-redesign.md) §1 状态表、新增 §9 验证事实，同步[票据表 1](../specs/prism-ui-system-tickets.md#表-1-票总表)状态列与三份索引。已落：PR-01 token 全量 Prism、PR-02 共用控件、PR-03 概览、PR-04/05 行程、PR-06 充电、PR-08/09 统计、PR-10/11 电量历史与车况、PR-12 设置、PR-13 连接/初始化/登录、PR-14 状态、PR-17 图表、PR-18 动效。未闭环：PR-07（`charging_detail` 文案守卫超基线）、PR-16（560 宽屏未验）、PR-19（CL22 三条 + `charging_detail`/`drive_detail` 文案守卫）。验证事实：`analyze --no-pub lib` 0 issues，`design_tokens_test` 23 例绿；CL20/CL21 改 Prism 刻度，对比度与强度守卫改 Prism 口径，文案基线未抬升（`overview_page` 130、`statistics_insights_page` 105）。最终视觉效果待用户评审，不得记为已验收；外部 gate #11/#16/#17 不因本轮关闭。本轮只改 `docs/` 与 `AGENTS.md`，未提交、未推送。

- 2026-12-16 Prism 文档终审修订：按 lead 代码复核修订 Spec S02.5 / S11.5 / S12.1 / S12.2 / S13.1 / S14.2 / S15.4 / S15.7（概览「今天」三格、行程与充电焦点卡裸图标、记录行 17/22/32、设置分类彩色底座、全部指标「概览卡 + 跳转行」），总账新增 §10 审查处置，B1 与 C1–C4 判定为规范条文偏差并改条款。文案守卫实测 `apple_polish_copy_guard_test` 2 tests 通过，基线文件 diff 为空；`charging_detail` 69（基线 82）、`drive_detail_page` 64（67）、`charging_cost` 40（40）、`drive_map_page` 1（1）。渲染图集补 560/700 宽样张与专属 CJK 渲染字体。最终视觉效果仍待用户评审，不得记为已验收。只改 `docs/` 与 `AGENTS.md`，未提交。
- 2026-12-16 Prism 收口验证与 APK：按任务书完成 P15/P17/P18。审查双轴（标准 12 条建议 + 规格 12 条）处置已落入[总账 §10](../implementation/prism-ui-redesign.md)，其中底栏冻结改用专属描边色 `MileafPalette.navigationBorderLight = 0x1A0E1319` / `navigationBorderDark = 0x24F2F4F7` 并把 `pressOverlay` 回退到 Prism 前 `0x0AF2F4F7` / `0x0F0E1319`，使 `nav_bar.dart` 未改一行也与 HEAD 逐值一致；分段轨道 40 / 选中片 34 / 内缩 3 与圆钮 40 由 `MileafControlMetrics` 统一取值；详情图高按 S04.3 收敛为 200。验证事实：`analyze --no-pub lib test` 仅 `test/apple_polish_ap10_test.dart:351:48` 既有 info（退出 1，行号随测试文件改动迁移，条目数未增）、`dart format --set-exit-if-changed lib test` 328 文件 0 变更、全量 1547 通过 / 127 跳过 / 0 失败。渲染图集重出（根页 360/390 × 1/2 倍 × 浅深 16 张 + `prism_render_test` 36 张 + `prism_surfaces_render_test` 6 张），逐张看过 390/360 概览、行程、统计、充电详情、行程详情、设置，均无溢出、无 DEBUG 条、底栏未变。Android arm64 Release 经 `tool/flutterw android assembleRelease`（`MILEAF_HOST_ANDROID_SDK` 指向主机 SDK，隔离探针通过）产出 `build/app/outputs/apk/release/app-arm64-v8a-release.apk`：`app.mileaf.mileaf`、`0.1.4+5`、arm64-v8a 单 ABI、67,829,059 字节、SHA-256 `3ef5c528f4edadae13be74ea28596f0cd3869d54dba4e4c74c9763da3ccaef47`。`adb devices -l` 无设备，P19 真机安装与启动外部阻塞，未卸载/未改动任何设备；外部 gate #11/#16/#17 不因本轮关闭，最终视觉仍待用户评审。工作区在途改动保留，本轮未暂存、提交或推送。

## 2026-12-16 Prism 收口轮（状态视觉 + 重出样张）

- 渲染复核整页空/错状态：`StateView` 整页图形由 R31 的 80 圆盘 + 48 图标改为 Prism 底座 56 / 圆角 16 / 图标 28；概览焦点卡空态与趋势卡内图表占位改 `compact`（裸图标 24），卡内不再画圆盘。条款记入 `docs/specs/prism-ui-system.md` S16.3，`test/apple_polish_ap04_test.dart` 断言 48 → 28 并补图形盒尺寸。
- 新增 `test/prism_states_render_test.dart`（10 例，opt-in 渲染）覆盖连接/初始化/登录、概览错误态、行程空态、费用补录弹层浅深样张（`build/prism-implementation-renders/{authentication,states,sheets}/`）。
- 最终验证：`analyze` 仅 1 条既有 info（`test/apple_polish_ap10_test.dart:351`）；全量 `test` 1547 通过 / 137 跳过 / 0 失败；`dart format` 329 文件 0 变更；渲染图集 98 张重出。
- APK：18:56 的 `app-arm64-v8a-release.apk`（versionCode 5 / 0.1.4 / SHA-256 3ef5c528…af47）早于本次 state 修正，重构建需一次 `danger-full-access` 授权（`tool/flutterw` 内嵌 `sandbox-exec`，嵌套 DSH 沙箱被系统拒绝），本次会话无人应答授权，构建停在待批准；`adb devices` 仍为空，P19 真机安装未进行。

- 2026-12-16 19:51 重构建（状态视觉修正后，最终 APK）：`MILEAF_HOST_ANDROID_SDK=/Users/milkyway/Public/DevHub/Software/android-studio/sdk tool/flutterw android assembleRelease -Ptarget-platform=android-arm64 -Psplit-per-abi=true -Pforce-version-code-ignoring-abi=true` → BUILD SUCCESSFUL（exit 0，38s，25 executed）。产物 `build/app/outputs/apk/release/app-arm64-v8a-release.apk`：`app.mileaf.mileaf`、versionCode 5 / versionName 0.1.4、仅 `arm64-v8a`、67,829,059 字节、SHA-256 `d96cb720c0943219acbddd838b654df78aa9aaf77d04e8453cb9fd6900b899c0`（与 18:56 旧包 SHA 不同，确为本次代码）、launchable `app.mileaf.mileaf.MainActivity`、compileSdk 36。`adb devices -l` 仍无设备，安装与启动未进行。注意：`tool/flutterw` 内的 `sandbox-exec` 在 DSH 文件沙箱下会被系统拒绝，构建需一次性 `danger-full-access`；SDK 路径不可沿用手册里的占位值。

## 2026-12-17 电光瓷 VC-00 设计交接

- 读取关联会话最终方案和本地原型，新增 [ADR 0024](../adr/0024-volt-ceramic.md)、[V01–V12](../specs/volt-ceramic.md)、[VC-00…VC-12](../specs/volt-ceramic-tickets.md) 与[实施说明](../implementation/volt-ceramic.md)，同步三索引和 AGENTS。仅文档，Flutter 仍为 Prism，底栏冻结，视觉与外部验收未完成。
- 七域五档双主题 70 个色值与 HTML 一致，复核文档链接、表格、票号与前置顺序。浅色电量环对轨道约 2.80∶1，着色提示底上的状态字不足 4.5∶1。V04 记载修正建议，未改原型。
- 本次工作区 analyze 为既有 1 条 info（apple_polish_ap10_test.dart:351）。全量 1521 通过、137 跳过、26 失败，包含分段对比度与文案守卫。只读 format 检出 3 文件差异。未触碰既有代码和测试，明细及复测入口见 VC-00。
- 2026-12-17 用户正式确认电光瓷（Volt & Ceramic）配色与焦点卡方案，并明确要求仅同步更新 ADR/Spec 等文档、暂不进入代码实施。已将 [ADR 0024](../adr/0024-volt-ceramic.md) 与 [规格 V01–V12](../specs/volt-ceramic.md) 状态由 `proposed` 升级为 `accepted`（设计已确认、待实施），在 [ADR 0023](../adr/0023-prism-ui-system.md) 与 [Prism 规格](../specs/prism-ui-system.md) 文首补充指向 0024 的接续说明，并同步更新 [VC 票据](../specs/volt-ceramic-tickets.md)、[实施说明](../implementation/volt-ceramic.md)、三份索引及 `AGENTS.md`。未改动任何 `lib/` 或 `test/` 文件，未提交、未推送。

### 2026-12-17 · 电光瓷 VC-01 色值与前景角色

- 接续既有 token、focusCard 和测试，核对 70 个域值。补齐主按钮主题切换、分段描边、复选框边界、状态条重试叠色和底栏解析守卫。旧页保留柔底，未动底栏、业务或写入权限。
- 定向 194 通过。全量 1528 通过、137 跳过、25 项既有失败，较 VC-00 少分段对比度一项。analyze 仍有 1 条既有 info，format 余 2 个组件文件。optical.dart 文案守卫交 VC-02，未扩大基线。
- Flutter 七域色样、四页 32 张矩阵及首屏和滚动等 16 张存于 `build/volt-ceramic-implementation-renders/VC-01/`。浅色 Coral 焦点次文最低 4.642，浅色错误条重试按压最低 4.637。详见[实施记录](../implementation/volt-ceramic.md)。工程、视觉及外部验收未关闭，未提交或推送。

### 2026-12-17 · 电光瓷 VC-02 焦点容器与控件

- 交付可显式启用的实色焦点、拼接页脚和弹层隔离、反白入口与状态徽章、顶栏和菜单镜片、按钮、分段及 CJK 度量修正。对照后控件采用 1.75 描边，底座 32/10/19。底栏沿用原 1.5 和独立材质，13 个旧页面调用保留柔底。
- 定向 397 通过，全量 1539 通过、139 跳过、18 项既有失败。较 VC-01 消除 7 项、无新增。文案基线未扩大，分析和格式各余 1 处既有问题。双轴审查与回归修复见[实施记录](../implementation/volt-ceramic.md)。
- 组件 14 张、四页 32 张和滚动选车等 16 张存于 `build/volt-ceramic-implementation-renders/VC-02/`。待用户评审，工程和外部验收仍开放。下一票 VC-03，未提交、推送或部署。
- VC-02 评审修正。按原型重绘「车况详情」的车窗、车灯和车轮，车形纵向从 24 格中的 8 格恢复为居中的 14 格。同步顶栏与概览入口，底栏保留原字形。焦点胶囊按 HTML 恢复 1.45 行高和箭头光学间隔。定向 93 项、三文件分析和格式通过，已重出浅深组件样张。

### 2026-12-17 · VC-03 图表、环与 SOC

- 共享图表切换钴蓝选点，补足步进命中，实色 Mint 环采用 7.5 描边和浅白 16% / 深白 20% 轨道，实测 3.266 / 3.957。SOC 大字换行，构成环保留双档并补图例占比朗读。
- 定向 265 通过、1 跳过，全量 1547 通过、139 跳过、16 失败。分析和格式各余 1 处既有问题。见[样张与双轴记录](../implementation/volt-ceramic.md)。下一票 VC-04，未改底栏、提交或推送。

### 2026-12-17 · VC-04 概览 A

- 概览启用 Mint 实色车况、功率徽章、反白入口及亮弧，调整大字时间换行与趋势间距，保留今日卡、能力位和底栏。
- 定向 264 通过，全量 1553 通过、139 跳过、10 项既有失败。分析和格式各余 1 处既有问题。浅深、双倍字号与关键状态见[实施与双轴审查](../implementation/volt-ceramic.md)。待用户评审，下一票 VC-05。

### 2026-12-17 · VC-05 行程 B

- 行程汇总切换 Sky 实色，日期组内每趟独立成卡，长地址、跨日时间和大读数按宽度重排。修复横滑读数误触分页，保留期间、按日下钻、返回位置与冻结底栏。
- 定向 245 通过。全量复跑 1554 通过、139 跳过、10 项既有失败，分析及格式各余一处既有问题。浅深与空日等样张及双轴审查见[实施记录](../implementation/volt-ceramic.md)。待用户评审，下一票 VC-06，未提交或推送。

### 2026-12-17 · VC-06 充电 C

- 扩展与旧版费用头按覆盖切换 Coral 实色与中性回退，零费用保留。统一最近、全部、缺费记录卡，AC 用 Teal、DC 用 Mint，构成沿用 Mint 双档。保留原查询、返回、资格、权限与底栏。
- 定向 271 通过、1 跳过，全量 1564 通过、139 跳过、3 项既有失败。充电 7 项旧失败消除。分析无诊断，格式余既有 state_view.dart。浅深、缺费、未知、只读和模拟 403 样张见[实施与双轴审查](../implementation/volt-ceramic.md)。待用户评审，下一票 VC-07，未提交或推送。

### 2026-12-17 · VC-07 统计总览 D

- Sky 实色里程头与中性日图共用卡片，区分不可比原因、空桶与真零。四类专题入口按域标记读数，补能保留费用和覆盖，保留全部指标、旧版与嵌入导航。底栏冻结。
- 修复 200% 日期与单列回归。定向 277 通过、2 跳过，全量 1567 通过、139 跳过，余 VC-08 电量历史和车况 2 项既有失败。分析无诊断，票内格式与守卫通过，全仓格式余既有 state_view.dart。四页矩阵 32 张、统计状态 30 张及四页偏差见[实施与双轴审查](../implementation/volt-ceramic.md)。待用户评审，下一票 VC-08，未提交或推送。

### 2026-12-17 · VC-08 行程详情、地图与车辆

- 行程摘要按里程启用 Sky 实色，电量历史按有效读数启用 Mint，真实 `0%` 保留；车况统一电量 Mint、气温胎压 Sand、里程与固件 Slate。地图浮控改中性实底，移除玻璃，保留归属、隐私、空轨迹、失败速写、断点、事件、来源、时间与返回联动。
- 修改 `lib/src/drive_detail_page.dart`、`battery_history_page.dart`、`vehicle_detail_page.dart`、`map/map_panel.dart` 与 `activity_timeline_section.dart`，并同步定向测试；新增 opt-in 地图状态渲染入口。无专属原型，按 V11 推导。
- 定向十文件 197 通过、12 跳过，全量 1572 通过、151 跳过、0 失败，修复 VC-07 遗留的电量历史与车况两项既有失败。分析无诊断，本票格式 0 变更，全仓仍仅既有 `state_view.dart` 差异。23 张浅深与地图状态样张见[实施与双轴审查](../implementation/volt-ceramic.md)；模拟底图、速写与真机/真实站点/性能验收分开记录，#11、#16、#17 保持开放。下一票 VC-09，未提交、推送或部署。
- 2026-12-17 VC-08 复核修正全屏摘要遮挡、历史图选点与固件徽章，新增地图实际点击、失败重试和返回验证。分析通过，样张与 S12/S15 差异见[复核记录](../implementation/volt-ceramic.md)。最终全量复跑 1572 通过、151 跳过、0 失败。未提交或推送。

### 2026-12-17 · 电光瓷 VC-09 充电详情与补录

- 修改 `lib/src/charging_detail.dart`、`charging_cost.dart`：摘要按真实电量启用 Mint 实色焦点，缺值回中性；充入电量 Mint、费用与费用明细 Coral；DC Mint、AC Teal；缺费显示「未记录 + 钴蓝补录」，费用明细已知均价 Coral。补录弹层计费电量 Mint、预估金额 Coral；输入 52 高、钴蓝 2px 焦点环与 error 校验；保留资格、写入、重试、提交中锁定、关闭与返回刷新，底栏未改。
- 初版专用样张 28 张，记录的全量结果为 1580 通过、169 跳过、0 失败。初版对背景页面的键盘避让已处理，复核继续检查表单实际可用区域。

#### 2026-12-17 · VC-09 实施复核

- 对照充电原型 C、HTML、V09/V11 与仍有效的 Prism 和 P14。纠正复核中误用的旧补录规格 §4–6，恢复站点日历日期、单价标签、计费电量优先和 19 号预估金额，保留 ADR 0007 的资格、预检及单价写入规则。
- 修正缺失读数、跨年日期、窄屏读数与长明细溢出、宽屏固定操作区和表单键盘重复避让。补充按卡加载和失败恢复。输入外框原实测为 48，修正后常规、聚焦与报错均为 52。测试覆盖双入口、键盘底部单次确认、模拟失败与返回刷新。详情与弹层没有专属原型，按 V11 推导。未改变冻结底栏或共享组件。
- 11 个文件定向 133 通过、4 跳过，守卫 110 通过，最终全量 1584 通过、171 跳过、0 失败。分析无诊断，本票格式零变更。全仓只读格式仍有既存 `state_view.dart` 差异。专用场景 20 项及表单渲染入口 2 项通过，生成 154 张 Flutter 样张并抽查，见[实施与双轴审查](../implementation/volt-ceramic.md)。真机、真实写入与 #11/#16/#17 等验收仍开放。下一票 VC-10，未提交、推送或部署。

### 2026-12-17 · 电光瓷 VC-10 统计专题

- 完成五个统计专题页：节奏 Plum、能耗 Teal、补能 Coral（图表 Mint/Coral）、长期续航 Slate/Teal、停放 Slate；焦点卡仅在主值已知时实色化并反白，缺失、缺费用、缺月与无有效窗口回中性。自绘点图/折线/正负柱改域色图形与钴蓝选点，非零网格虚线、零基线实线，停放柱宽按 10/60%，状态分布在线改 Slate + 中性纹理。
- 修改 `lib/src/statistics_{usage,conditions,charging,range,parking}_page.dart` 及对应统计与 U09 测试；新增 opt-in 渲染入口 `test/volt_vc10_statistics_render_test.dart`。保留统计总览、全部指标、长期索引、旧版与嵌入导航，底栏、共享组件、API、权限、统计口径及 ADR 0007 写入边界未改。二级专题无专属原型，按 V10/V11 推导。
- 定向 21 文件 232 通过、5 跳过；全量首轮 5 项失败均为默认横向滚动定位或夹具日期假设，修正测试后最终 `1586` 通过、`215` 跳过、`0` 失败。`analyze --no-pub lib test` 无诊断，全仓格式仅既有 `state_view.dart` 差异，本票 16 个 Dart 文件 0 变更。渲染 44 张存于 `build/volt-ceramic-implementation-renders/VC-10/renders/`，已查看五专题浅深、嵌入、状态、长索引、全部指标、旧版及 320×200%/560 宽样张，见[实施与双轴审查](../implementation/volt-ceramic.md)。外部 gate #11/#16/#17、真机与用户评审保持开放。下一票 VC-11，未提交、推送或部署。

### 2026-12-17 · 电光瓷 VC-11 设置、接入与状态

- 完成设置、外观、地图设置、站点连接、接入/登录/初始化、会话车辆与共用状态/弹层：浮动与贴边弹层统一不透明 `surfaceRaised` 并移除玻璃与嵌套卡；`InlineBanner` 正文改 `text`、状态图标保留 warning/error 语义色并支持离线图标；`StateView` 加载态显示标题；地图清除确认改用共享弹层；大字设置值与连接副说明不再截断；HTTP 信任判断统一走 `SiteAddress.parse`；减少动效下加载改为静态进度线、主题切换零时长；保留凭据遮蔽、键盘避让、错误恢复、业务权限与冻结底栏。
- 修改 `lib/src/{settings_page,appearance_sheet,connection_management,connection_page,setup_page,session_pages}.dart`、`lib/src/design/components/{state_view,sheet}.dart`、`lib/src/map/{map_privacy_page,map_consent_sheet}.dart` 与 `lib/main.dart`；同步回归测试并新增 `test/volt_vc11_settings_test.dart`、`test/volt_vc11_settings_render_test.dart`。无专属原型，按 V04–V05、V11 与仍有效 S15–S16 推导。
- 定向六文件 `50` 通过，九个共享/守卫文件 `180` 通过；修复 U10 320×200% 键盘时初始化按钮的稳定布局与命中证据。最终全量 `1607` 通过、`226` 跳过、`0` 失败。`analyze --no-pub lib test` 无诊断，VC-11 Dart 文件定向格式检查 `0` 变更，文案基线未扩大。最终渲染 62 张存于 `build/volt-ceramic-implementation-renders/VC-11/review-2026-12-18/`（pages 36、sheets 6、keyboard 8、large 4、wide 2、states 6），已查看设置/外观/地图/连接/认证/车辆状态、键盘提交、浅深和减动效样张，见[实施与双轴审查](../implementation/volt-ceramic.md)。真机、真实站点、真实底图、性能与 #11/#16/#17 保持开放；下一票 VC-12，未提交、推送或部署。

### 2026-12-18 · VC-10 统计专题复核

- 对照 D 与 HTML 修正专题入口配色、图标、日期对齐和旧版多系列线型及图例。恢复文案守卫与大字提示宽度，底栏原路径保留。定向 231 通过，48 项渲染生成 64 张。全量 1605 通过、226 跳过、2 项 U10 接入失败，另有地图页警告和六文件格式差异。见[复核修订](../implementation/volt-ceramic.md)。未提交或推送。

### 2026-12-18 · 电光瓷 VC-12 集成、回归与评审

- 收束 13 处焦点调用及无域回退，修复主题切换中性面与文字不同步。360 宽、200% 浅色行程卡改用纵排指标内自适应换行，底栏选中文字从 4.3056 提升至 5.6541，冻结底栏未改。
- 21 文件定向 365 通过，全量 1608 通过、226 默认跳过、0 失败。显式出图 181 项通过，441 张 Flutter 样张含核心矩阵 32 张。最后移除无引用旧色并更正电量环注释后，复查分析无诊断、338 文件格式零变化、相关守卫 191 通过。详见[实施与双轴审查](../implementation/volt-ceramic.md)。
- 本地工程检查通过，用户视觉评审及外部验收仍开放。未提交、推送或部署。

### 2026-12-18 · 行笺 0.1.5+6 Android 真机验证包

- 按用户要求从 0.1.4+5 升至 0.1.5+6，同步 README、AGENTS。以当前工作区通过 tool/flutterw 隔离探针与 Android assembleRelease 单 ABI 构建，耗时 1 分 14 秒。产物 `build/app/outputs/apk/release/app-arm64-v8a-release.apk`，实测 versionCode 6，仅 arm64-v8a。签名校验和 ZIP 对齐检查通过，沿用与本地 0.1.4 包相同的调试签名。未安装、未代验、未发布。

### 2026-12-18 · 充电详情布局修正

- 按用户截图让充电过程指标组等宽铺满图表内容区，移除充电地点左、右、底部各 16 的内边距，由分组卡统一裁剪圆角。新增九指标轨道对齐与模拟地图四边重合检查。修前 360 宽轨道右缘比图表短 38，地图三边各差 16，修后两项均通过。定向含渲染 64 项通过，补断言后单文件 5 项通过，静态分析无诊断，格式检查零变更。全量 1609 通过、226 跳过、0 失败。未验证真机与真实底图。

### 2026-12-18 · 长期续航与停放观察同页展示

- 概览和统计均直接进入完整长期专题，取消分流，按电光瓷 V11.1 共享单焦点和页尾说明。保留独立刷新、时间窗口、分页、缺能力与异常，补齐续航空态月窗切换。双轴审查与 44 张本地样张见[实施记录](../implementation/volt-ceramic.md)。全量 1611 通过、226 跳过、0 失败，文案基线未扩大，格式零变更。lib/test 分析通过，全仓分析仍有 creator 私有脚本 MemoryTrustStore 两项诊断，未改动该目录。未验真机与真实站点。

### 2026-12-18 · 0.1.5+6 整合提交、推送 main 与真机验证包

- 按用户要求把工作区在途内容整合为两条提交：`63fa613` docs（ADR 0023／0024、Spec、票据、实施记录、三索引、AGENTS 与 README 状态）与 `7ee9ce4` feat（Prism 与电光瓷在 `lib/`、`test/` 的全部实施及 `pubspec.yaml` 0.1.5+6）；`main` 本地三条（含既有 `06fe5b7`）一并推送，`origin/main` 由 `8a03c68` 前进到 `7ee9ce4`。
- 推送过程：HTTPS 直连两次失败（`Error in the HTTP2 framing layer`、443 连接超时，DNS 正常），改经本机 Clash 代理 `127.0.0.1:7890` 一次成功；未改任何全局 git 或系统代理配置。
- 收口验证：`tool/flutterw analyze --no-pub lib test` 无诊断（此前的 `apple_polish_ap10_test.dart` 单条 info 随本轮测试改动消失）、`dart format` 338 文件 0 变更、全量 **1611 通过 / 226 跳过 / 0 失败**。
- Android arm64 Release 经 `tool/flutterw android assembleRelease -Ptarget-platform=android-arm64 -Psplit-per-abi=true -Pforce-version-code-ignoring-abi=true`（`MILEAF_HOST_ANDROID_SDK` 指主机 SDK，隔离探针通过，DSH 侧需一次 `danger-full-access`）构建成功，用时 41 秒。产物 `build/app/outputs/apk/release/app-arm64-v8a-release.apk`：`app.mileaf.mileaf`、versionCode 6 / versionName 0.1.5、仅 `arm64-v8a`、67,829,063 字节、SHA-256 `c9bb8475ef3e768f42f12f91d363618ce4e2d9765b135f9ab6a2e4153bf2a7d7`、`apksigner` 校验通过（沿用本地调试签名）、`zipalign` 对齐通过、compileSdk 36。交付副本 `build/releases/mileaf-0.1.5-6-arm64-v8a-release.apk`（忽略目录）。
- `adb devices -l` 无设备，安装与启动未进行，真机验证留给用户；外部 gate #11／#16／#17 与用户视觉评审不因本轮关闭。
