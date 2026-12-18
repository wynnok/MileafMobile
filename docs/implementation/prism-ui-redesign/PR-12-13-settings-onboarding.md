# PR-12 / PR-13 设置、连接·初始化·登录

- 票号：PR-12 设置 + PR-13 连接/初始化/登录（相邻票合并记录）
- 状态：已完成（2026-12-16，PR-13 含测试断言更新）
- 关联条款：S15.4–S15.6、S02（分类底座色相）、S07（32 底座 + 20 图标）、S08（表单与按钮）、S17（键盘避让）
- 最后更新：2026-12-16

## 改动文件

- 修改：`lib/src/settings_page.dart`、`lib/src/connection_management.dart`、`lib/src/connection_page.dart`、`lib/src/setup_page.dart`、`lib/src/session_pages.dart`。
- 修改测试：`test/apple_polish_ap13_test.dart` 按新页栏结构更新断言（其余既有断言未改）。
- 未改：连接/会话的存储与网络路径、设置项的读写边界。

## 实施要点

- **设置首页**：中性画布 + 两组 `MileafGroupCard`；行高 72；左侧 32 分类底座（地图 sky / 外观 plum / 站点 mint / 币种 coral / 服务 mutedPlum）+ 20 图标；右侧值 13；发丝线内缩。
- **连接管理**：两卡结构 + destructive 退出；车辆弹层为 72 高行 + check 标记。
- **连接页**：根页 32/600 单标题 + 品牌字 + 表单卡 + 卡内错误横幅 + `viewInsets` 键盘避让。
- **登录/初始化页**：页栏 `title2` 单标题 + 卡内表单与错误 + 卡外 ghost 动作。
- 设置项顺序与分组口径沿用 ADR 0009/0010，Prism 只换材质与几何。

## 测试与渲染

- 定向测试 `test/settings_navigation_test.dart`、`settings_render_test.dart`、`connection_management_test.dart`、`setup_test.dart`、`session_test.dart`，以及更新后的 `apple_polish_ap13_test.dart`；本轮未单独留存日志。
- 渲染：`build/prism-implementation-renders/settings/设置首页+外观·币种·服务信息·站点连接`、`authentication/连接页`、`sheets/日期选择·车辆弹层·外观弹层`（浅/深）。

## 双轴审查

- **Standards** 通过：设置项顺序与分组未改；测试只改结构断言，未放宽语义断言。
- **Standards** 偏差：`apple_polish_ap13_test.dart` 的断言更新属必要同步，已在文件内注明原因。
- **Spec** 通过：S15.4 设置层级与行高、S15.5–S15.6 认证页结构与实现一致；S17 键盘避让已落。
- **Spec** 偏差：无。

## 遗留与下一步

1. 真机键盘与安全区表现未验（外部 gate #11/#16）。
2. 最终视觉效果待用户评审。
