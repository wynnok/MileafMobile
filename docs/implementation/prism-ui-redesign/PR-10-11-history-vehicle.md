# PR-10 / PR-11 电量历史、车况与固件履历

- 票号：PR-10 电量历史 + PR-11 车况与固件履历（相邻票合并记录）
- 状态：已完成（2026-12-16）
- 关联条款：S15.1–S15.3、S02（mint 电量 / sand 环境）、S10（断点不连线）、S07（图标底座）
- 最后更新：2026-12-16

## 改动文件

- 修改：`lib/src/battery_history_page.dart`、`lib/src/battery_history.dart`、`lib/src/battery_history_chart.dart`、`lib/src/vehicle_detail_page.dart`、`lib/src/vehicle_detail.dart`、`lib/src/firmware_history_page.dart`、`lib/src/environment_history_chart.dart`。
- 未改：相关 `.g.dart` 生成物、`lib/src/copy/battery.dart`、`copy/vehicle_detail.dart`、`copy/firmware.dart` 的文案口径（只随页面结构对齐，不新增结论性措辞）。

## 实施要点

- **电量历史**：mint 焦点读数卡 + 系列胶囊（EPA/理想/其他口径）+ 断点不连线曲线（S10：缺测处断开，不插值）。
- **车况**：mint（电量/续航）与 sand（环境/温度）图标底座 + 三列指标；温度独立三列。
- **固件履历**：记录行改为内容面 + 徽章 + 时刻，保持只读。
- 三页均无玻璃内容卡；底栏冻结不动。

## 测试与渲染

- 定向测试 `test/battery_history_page_test.dart`、`battery_history_test.dart`、`firmware_history_page_test.dart`、`vehicle_detail_page_test.dart` 的复跑要求见票据；本轮未单独留存日志。
- 渲染：`build/prism-implementation-renders/vehicle/车况详情·电量历史·固件履历`，本轮共 6 张（浅/深）。

## 双轴审查

- **Standards** 通过：曲线断点语义只在图表组件实现，页面不重算；文案文件未引入新判断。
- **Standards** 偏差：无新增。
- **Spec** 通过：S15.1 焦点卡与系列胶囊、S15.2 车况三列、S15.3 履历行与实现一致。
- **Spec** 偏差：无。

## 遗留与下一步

1. 真实断点密度与长期数据未验；外部 gate 不关闭。
2. 最终视觉效果待用户评审。
