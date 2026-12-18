# PR-05 行程详情与地图

- 票号：PR-05（行程详情与地图）
- 状态：已完成（2026-12-16，含一项待复核遗留）
- 关联条款：S12.3–S12.5、S06（玻璃白名单）、S07（图标底座）、S10（采样曲线）
- 最后更新：2026-12-16

## 改动文件

- 修改：`lib/src/drive_detail_page.dart`、`lib/src/map/drive_map_page.dart`、`lib/src/map/map_panel.dart`、`lib/src/map/sketch_platform.dart`、`lib/src/design/components/map_frame.dart`。
- 未改：`lib/src/map/amap_android_platform.dart`、`amap_ios_platform.dart`、`map_key.dart`、`map_consent*.dart`（原生通道与合规路径不动）、`drive_detail_contract.g.dart`。

## 实施要点

- 地图卡高度统一 240；卡内五个动作按钮换用 `MileafButton`，尺寸与层级按 S08。
- 全屏地图圆角 0（地图是视口，不套内容面圆角）。
- Sketch 回退态改用 token 取色，不再写裸色值。
- 行程详情读数区沿用 S12.3–S12.5 的「对照电量 / 驾驶与环境」结构，图表按 S10 的圆角柱与虚线网格。
- 本票由子代理实施并回报；本记录只登记可核对的结果，不复述其实施过程。

## 测试与渲染

- 定向测试 `test/drive_detail_test.dart`、`test/drive_detail_reading_test.dart`、`test/amap_map_test.dart` 的复跑要求见票据；本轮未单独留存日志。
- 渲染：`build/prism-implementation-renders/details/行程详情`（浅/深）。
- 守卫：`drive_detail` 文案基线仍超线，转 PR-19 记录（`prism-details` 收口）。

## 双轴审查

- **Standards** 通过：地图原生平台文件未动；sketch 路径改为 token；无裸色值新增。
- **Standards** 偏差：底部摘要浮层由子代理回报，未在本记录展开，属未复核项。
- **Spec** 通过：S12.3 地图卡与按钮口径一致；全屏圆角 0 与 S05 视口例外的写法一致。
- **Spec** 偏差：底部摘要浮层与 S12.4 的收口关系待复核（见遗留）。

## 遗留与下一步

1. 底部摘要浮层：子代理已回报问题，具体表现与修法未并入本记录；由 `prism-details` 收口并在本文件追加「接续记录」。
2. 地图双端真机、真实底图未验（外部 gate #11），不因渲染通过而关闭。
3. 最终视觉效果待用户评审。
