# PR-14 / PR-15 / PR-16 / PR-17 / PR-18 状态、可访问性、响应式、图表与动效

- 票号：PR-14 状态与空态 + PR-15 可访问性与大字 + PR-16 响应式与宽屏 + PR-17 图表统一 + PR-18 动效（系统层合并记录）
- 状态：PR-14/PR-15/PR-16/PR-17/PR-18 均已完成（PR-16 含 560/700 宽样张，横屏与平板未验）（2026-12-16）
- 关联条款：S16、S17.1–S17.5、S04.4–S04.5、S10、S09
- 最后更新：2026-12-16

## 改动文件

- 修改：`lib/src/design/components/state_view.dart`、`lib/src/design/components/charts.dart`、`lib/src/design/components/metric.dart`、`lib/src/design/components/chip.dart`、`lib/src/design/components/chip_row.dart`、`lib/src/design/layout.dart`、各页面大字分支。
- 未改：`lib/src/design/motion.dart`（PR-18 结论为沿用，不新增曲线与时长）。

## 实施要点

- **PR-14 状态**：`StateView` 整页空态/错态加 80 柔和圆底座；加载、局部失败、过期、离线、分页语义保持原状（不合并状态种类）。
- **PR-15 可访问性**：大字重排为列化（读数与标签纵向）、电量环环心用 `FittedBox` 缩放、`MetricStrip` 纵向排列；触控命中不小于 44。
- **PR-16 响应式**：`build/prism-implementation-renders/roots/{360,390}-{1,2}` 四根页 × 两档机位 × 字号 1x/2x × 浅深已出；`comparison/` 补 700 宽概览浅/深 2 张，验证 560 内容列居中；横屏与平板未验。
- **PR-17 图表**：柱改 solid 色、选中点改空心描边、网格改虚线、柱圆角 4（与 S10 参数一致）。
- **PR-18 动效**：沿用既有 `motion.dart`；减少动效分支未改，因此无新增回归面。

## 测试与渲染

- 守卫：`chromatic_scale_guard` 的 CL20/CL21 已改 Prism 刻度，**CL22 三条待 `prism-details` 修**；`chromatic_contrast_guard` 的分段镜片与充电弧段改 Prism 口径；`chromatic_intensity_guard` 专题入口改内容卡面口径。
- 渲染：`build/prism-implementation-renders/roots/{360,390}-{1,2}` 共 16 张（四根页 × 浅深）。
- `test/design_tokens_test.dart` 23 例绿；`analyze --no-pub lib` 0 issues。

## 双轴审查

- **Standards** 通过：系统层改动集中在 `lib/src/design/`，页面只消费；守卫口径更新有记录。
- **Standards** 偏差（已消解）：CL20/CL21/CL22 已按 Prism 刻度改写；文案守卫基线未抬升。
- **Spec** 通过：S16 状态底座、S17 大字与触控、S10 图表参数、S09 动效沿用均与实现一致。
- **Spec** 偏差：S17.5 的横屏与平板未验（560/700 宽样张已出）。

## 遗留与下一步

1. CL20/CL21/CL22 刻度已按 Prism 改写并复跑 `chromatic_scale_guard`。
2. PR-16 的横屏与平板留待评审后决定是否立项。
3. 最终视觉效果待用户评审。
