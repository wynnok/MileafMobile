# PR-19 收口与渲染矩阵

- 票号：PR-19（收口与验收）
- 状态：进行中（渲染图集已重出；CL20/CL21/CL22 刻度按 Prism 改写；文案守卫已闭环；最终视觉效果待用户评审）（2026-12-16）
- 关联条款：S18.1–S18.3、S18.5（差异红线）、S17.5（渲染矩阵）
- 最后更新：2026-12-16

## 改动文件

- 本票不新增页面源码；渲染入口与图册路径在既有测试文件中驱动。
- 图册根目录：`build/prism-implementation-renders/`（生成物，可整目录删，不入库）。
- 渲染字体目录：`build/prism-render-fonts/`（生成物，不入库）。

## 实施要点

- **渲染字体**：测试机无多字重 CJK，本轮从 `/System/Library/Fonts/Hiragino Sans GB.ttc` 提取 W3/W6 两个 face 为 `build/prism-render-fonts/PingFangStyle-Regular.otf` 与 `-Bold.otf`；`test/support/render_fonts.dart` 的 `loadRenderFonts({cjkFontPath, cjkHeavierPaths})` 按 OS/2 字重匹配注册，避免单一字重被合成粗体（此前「量」字在 600/700 下糊成黑块）。渲染图中文形态由该字体决定，真机走系统 CJK 字体。
- **四根页矩阵**：`roots/` 16 张，360/390 × 字号 100%/200% × 浅/深 × 概览/行程/充电/统计；另有充电-扩展、统计-扩展 4 张。
- **详情与扩展**：`details/` 4 张（行程详情、充电详情）；`statistics/` 8 张（专题-节奏·能耗·补能·长期）；`vehicle/` 6 张（车况详情、电量历史、固件履历）；`settings/` 12 张；`authentication/` 2 张；`sheets/` 6 张（日期选择、车辆弹层、外观弹层）。
- **广屏**：`comparison/` 2 张（700 宽概览浅/深，验证 560 内容列居中）。
- **原型目录**：`build/mileaf-prism-renders/` 未被覆盖。
- **生成入口**（三个 opt-in 测试）：`test/chromatic_intensity_render_test.dart`（根页面矩阵，`MILEAF_ROOT_MATRIX=true`）、`test/prism_render_test.dart`（详情/设置/认证/专题/弹层/广屏）、`test/prism_surfaces_render_test.dart`（车况/电量历史/固件履历）。
- 未出横屏与平板样张；真实数据形态仍待真实站点。

## 测试与渲染

- `analyze --no-pub lib` → `No issues found!`；`analyze --no-pub lib test` 仍只有既有 1 条 info（`test/apple_polish_ap10_test.dart:342:48`）。
- `test/design_tokens_test.dart` 23 例绿。
- 守卫：CL20/CL21/CL22 已按 Prism 刻度改写；`chromatic_contrast_guard` 与 `chromatic_intensity_guard` 口径已更新。
- 文案守卫：`tool/flutterw test --no-pub test/apple_polish_copy_guard_test.dart` → 2 tests All tests passed；`git diff test/apple_polish_copy_guard_test.dart` 为空（基线未抬高）；实测 `charging_detail` 69（基线 82）、`drive_detail_page` 64（基线 67）、`charging_cost` 40（基线 40）、`drive_map_page` 1（基线 1），基线只降未升。
- 全量 `tool/flutterw test` 的收口轮结果以复跑记录为准，本记录不预写未执行的数字。

## 双轴审查

- **Standards** 通过：渲染产物全部在 `build/`，无图册入库；渲染入口未改业务代码。
- **Standards** 偏差（已消解）：文案守卫回到基线内；CL20/CL21/CL22 刻度按 Prism 改写。
- **Spec** 通过：S18.1 工程验收项已跑 analyze 与 design_tokens；S18.2 视觉验收口径覆盖 360/390 × 浅深、200% 字号与 560/700 宽；S18.5 差异红线未被违反（玻璃仅存于白名单四处，普通内容卡无玻璃）。
- **Spec** 偏差：横屏与平板样张未出；最终视觉效果待用户评审。

## 遗留与下一步

1. 最终视觉效果待用户评审；评审前任何文档不写「用户已验收」。
2. 横屏与平板样张按用户评审结论决定是否补做。
3. 外部 gate #11/#16/#17 不因渲染矩阵完成而关闭。
4. 审查处置（B1、C1–C4 判定为条文偏差并修订 Spec）见总账 §10。
