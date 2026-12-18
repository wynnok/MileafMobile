# PR-08 / PR-09 统计总览与六个专题

- 票号：PR-08 统计总览 + PR-09 统计专题（相邻票合并记录）
- 状态：已完成（2026-12-16）
- 关联条款：S14.1–S14.4、S02（energy/teal/coral/mutedPlum/sand）、S10（圆角柱、虚线网格）、S06（焦点卡 + 内容面两段式）
- 最后更新：2026-12-16

## 改动文件

- 修改：`lib/src/statistics_page.dart`、`lib/src/statistics_insights_page.dart`、`lib/src/statistics_usage_page.dart`、`lib/src/statistics_conditions_page.dart`、`lib/src/statistics_charging_page.dart`、`lib/src/statistics_range_page.dart`、`lib/src/statistics_parking_page.dart`。
- 未改：`statistics_*_contract.g.dart` 生成物、`lib/src/statistics_period.dart` 的区间语义。

## 实施要点

- **统计总览两段式一体化里程趋势卡**：上段 journey 面（期间 / 36 里程 / 同期对比 / 「对比明细」），下段内容面（图卡头 + 圆角柱 + 虚线网格）。这是 S06 焦点卡与内容面同卡叠放的唯一页面级用法。
- **2×2 专题入口**：节奏（plum）、能耗（teal）、补能（mint）、长期（中性），入口卡走内容面色面而非玻璃。
- **六个专题刻意不复用同一模板**：用量紫热力、条件青温度分组、补能 coral 账目、续航中性 + 6/12 芯片、停放中性 + 正负柱；保持各自原有信息架构，仅统一材质、读数层级与图表参数。
- 图表统一落到 S10：柱 solid 色、圆角 4、柱宽上限 10、虚线网格。

## 测试与渲染

- 定向测试 `test/statistics_test.dart` 与七个 `statistics_*_test.dart` 的复跑要求见票据；本轮未单独留存日志。
- 渲染：`build/prism-implementation-renders/roots/*-统计-扩展`、`statistics/专题-节奏·能耗·补能·长期`（浅/深）。
- 守卫：`chromatic_intensity_guard` 的专题入口口径已改 Prism 内容卡面；文案守卫 `statistics_insights_page` 基线 105 未抬升。

## 双轴审查

- **Standards** 通过：专题页各自文件内收口，无跨页复制模板；图表全部走共用组件。
- **Standards** 偏差：无新增。
- **Spec** 通过：S14.1 两段式结构、S14.2–S14.4 专题形态与入口色相逐项一致。
- **Spec** 偏差：无。

## 遗留与下一步

1. 真实数据形态（异常密集点、极端月份）未在真实站点验证；外部 gate #11/#17 不关闭。
2. 最终视觉效果待用户评审。
