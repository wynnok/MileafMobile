# PR-04 行程列表

- 票号：PR-04（行程列表）
- 状态：已完成（2026-12-16）
- 关联条款：S12.1–S12.2、S02、S03（metricXl 36 / metricMd 22 / control 14）、S07（徽章）
- 最后更新：2026-12-16

## 改动文件

- 修改：`lib/src/drives_page.dart`（焦点汇总卡、日期分组记录行、大字里程分支 `_distanceReading`）。
- 未改：`lib/src/drives_contract.g.dart`（生成物）、分页与筛选逻辑、`lib/src/sample_chart.dart` 的数据窗口语义。

## 实施要点

- **journey 焦点汇总卡**：裸路线图标（不加底座）+ 期间名 + 36 里程主值 + 发丝线 + 三列 `MetricStrip`（行程数 / 里程 / 时长口径沿用页面既有字段）。色相取 S02 的 journey（sky），卡面取 S06 焦点卡材质。
- **日期分组白卡记录行**：每组一张 `surface` 卡；行内 32 徽章、时刻、22 里程 + 行尾 chevron、起终点圆点与竖虚线、三列「时长 / 电耗 / 估算耗电」。
- **大字重排**：200% 字号时里程另起一行，由 `drives_page.dart` 的 `_distanceReading` 分支承担（S17 大字规则）。
- 玻璃未进入内容卡；底栏仍按 S18.3 冻结，未改。

## 测试与渲染

- 定向测试 `test/drives_test.dart` 的复跑要求见票据；本轮实施会话未单独留存该票测试日志。
- 渲染：四根页矩阵中的「行程」浅/深两版，见 `build/prism-implementation-renders/roots/360-1`、`roots/390-1`（生成物，不入库）。
- 组件与守卫级验证见总账 §9：`analyze --no-pub lib` 0 issues、`test/design_tokens_test.dart` 23 例绿、文案守卫基线未抬升。

## 双轴审查

- **Standards** 通过：页面只消费 token 与共用组件，未新增裸色值；记录行结构与既有分页/无障碍语义未变。
- **Standards** 偏差：无新增偏差登记。
- **Spec** 通过：S12.1 汇总卡结构与 S12.2 记录行要素逐项一致；S03 的 36/22/14 档与本页读数一致。
- **Spec** 偏差：无；事项交接见 PR-19 记录。

## 遗留与下一步

1. 本票无独立遗留；页面在 560 宽屏与横屏的表现归 PR-16（未验）。
2. 最终视觉效果待用户评审，评审前不写「已验收」。
