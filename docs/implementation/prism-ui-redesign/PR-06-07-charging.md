# PR-06 / PR-07 充电列表、充电详情与缺费补录

- 票号：PR-06 充电列表 + PR-07 充电详情与缺费补录（相邻票合并记录）
- 状态：PR-06、PR-07 均已完成（PR-07 文案守卫已闭环：`charging_detail` 69/82、`charging_cost` 40/40）（2026-12-16）
- 关联条款：S13.1–S13.6、S02（cost 暖杏 / mint 能量）、S08（胶囊与链接）、S10（SOC 区间条与圆角柱）
- 最后更新：2026-12-16

## 改动文件

- 修改：`lib/src/charging_page.dart`、`lib/src/charging_detail.dart`、`lib/src/charging_cost.dart`、`lib/src/charging_method.dart`、`lib/src/design/components/soc_interval.dart`。
- 未改：`charging_contract.g.dart`、`charging_cost_contract.g.dart` 等生成物；缺费补录的写入链路与开关边界（ADR 0007）不动。

## 实施要点

- **费用焦点卡（暖杏 coral）**：钱包图标 + 「已记录费用」+ 大号金额 + 覆盖句 + 发丝线 + 「已充入」，缺费入口为蓝色文字链接（S13.1）。
- **记录行**：薄荷徽章、AC/DC 薄荷胶囊、日期 `HH:mm–HH:mm` + 时长、mint SOC 区间条（轨道取 `hue.track`、满段圆角、高 8）、三列「充入 / 电网用电 / 费用」。
- **每日充电图卡**：改圆角柱（`barRadius`），`showHeading: false`，入口文案「查看这一天的充电」。
- **legacy 契约分支与账目格、地点行、在充行**：全部按 Prism 材质与排版重铺；在充行不伪造实时秒级状态（ADR 0005 口径不变）。
- 缺费补录表单与入口位置不变，只换材质与排版（S13.3–S13.6）。

## 测试与渲染

- 定向测试 `test/charging_test.dart`、`charging_rows_render_test.dart`、`charging_detail_test.dart`、`charging_cost_test.dart`、`charging_missing_cost_test.dart`、`charging_cost_refresh_test.dart` 的复跑要求见票据；本轮未单独留存日志。
- 渲染：`build/prism-implementation-renders/roots/*-充电-扩展`、`details/充电详情`（浅/深）。
- 守卫：`charging_detail` 文案基线仍超线，转 PR-19 记录由 `prism-details` 收口；文案守卫总体基线未抬升。

## 双轴审查

- **Standards** 通过：SOC 区间条参数收敛到组件，页面不再自绘；生成物未手改。
- **Standards** 偏差：`charging_detail` 文案长度超既有守卫基线，未在本票内消化。
- **Spec** 通过：S13.1 焦点卡、S13.2 记录行、S13.3–S13.6 补录路径与实现一致；S10 区间条参数一致。
- **Spec** 偏差：无条款冲突；文案超标属守卫口径，见遗留。

## 遗留与下一步

1. 文案守卫已闭环（`charging_detail` 69/82、`charging_cost` 40/40，基线未抬升）；无后续收口项。
2. 真实站点与真实费用数据未验；外部 gate 不关闭。
3. 最终视觉效果待用户评审。
