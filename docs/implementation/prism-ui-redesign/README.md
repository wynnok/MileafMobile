# Prism 分包记录目录

本目录存放 Prism 全量 UI 重构（[ADR 0023](../../adr/0023-prism-ui-system.md)、[Spec S01–S18](../../specs/prism-ui-system.md)、[Tickets PR-00…PR-19](../../specs/prism-ui-system-tickets.md)）的**分包细节记录**。总账、状态表与基线在 [prism-ui-redesign.md](../prism-ui-redesign.md)；本目录只放单票的实施细节。

## 命名约定

- 一个票一个文件：`<票号>-<slug>.md`，票号两位补零，slug 为 kebab-case 英文。

| 票号 | 约定文件名 | 主题 |
| --- | --- | --- |
| PR-00 | `PR-00-docs.md` | 文档与索引 |
| PR-01 | `PR-01-design-system.md` | 设计系统基础层 |
| PR-02 | `PR-02-components.md` | 共用控件与表面收口 |
| PR-03 | `PR-03-overview.md` | 概览 |
| PR-04 | `PR-04-drives.md` | 行程列表 |
| PR-05 | `PR-05-drive-detail-map.md` | 行程详情与地图 |
| PR-06 | `PR-06-charging.md` | 充电列表 |
| PR-07 | `PR-07-charging-detail-cost.md` | 充电详情与缺费补录 |
| PR-08 | `PR-08-statistics.md` | 统计总览 |
| PR-09 | `PR-09-statistics-topics.md` | 统计专题 |
| PR-10 | `PR-10-battery-history.md` | 电量历史 |
| PR-11 | `PR-11-vehicle-firmware.md` | 车况与固件履历 |
| PR-12 | `PR-12-settings.md` | 设置 |
| PR-13 | `PR-13-onboarding.md` | 连接·初始化·登录 |
| PR-14 | `PR-14-states.md` | 状态与空态统一 |
| PR-15 | `PR-15-a11y.md` | 可访问性与大字 |
| PR-16 | `PR-16-responsive.md` | 响应式与宽屏 |
| PR-17 | `PR-17-charts.md` | 图表统一 |
| PR-18 | `PR-18-motion.md` | 动效 |
| PR-19 | `PR-19-final.md` | 收口与验收 |

以上文件名是**前缀约定**；相邻票可合并为一份记录。已建 8 份合并记录，实际文件名与覆盖票号如下（未创建的票不建空文件，状态以总账为准）：

| 已建记录 | 覆盖票 |
| --- | --- |
| `PR-04-drives.md` | PR-04 |
| `PR-05-drive-detail-map.md` | PR-05 |
| `PR-06-07-charging.md` | PR-06、PR-07 |
| `PR-08-09-statistics.md` | PR-08、PR-09 |
| `PR-10-11-history-vehicle.md` | PR-10、PR-11 |
| `PR-12-13-settings-onboarding.md` | PR-12、PR-13 |
| `PR-14-18-system.md` | PR-14、PR-15、PR-16、PR-17、PR-18 |
| `PR-19-renders.md` | PR-19 |

## 写作约定

每份分包记录首部固定四行：

1. 票号与主题；
2. 状态：已完成 / 进行中 / 待开始；
3. 关联条款：Spec 的 S 编号（与票据表一致）；
4. 最后更新日期 `YYYY-MM-DD`。

正文固定五节，缺一节视为未收口：

```markdown
## 改动文件
## 实施要点
## 测试与渲染
## 双轴审查
## 遗留与下一步
```

- `改动文件`：列真实路径（`lib/src/...`），新增/修改分开写。
- `实施要点`：对应条款号逐条写「怎么落的」，引用 token 与组件名，不写感受。
- `测试与渲染`：写实际执行的命令与结果（通过/失败数、产物目录 `build/prism-implementation-renders/PR-xx-*/`）；未执行不写。
- `双轴审查`：`Standards`（仓库规范、token 使用、命名）与 `Spec`（条款逐条）分开，各列「通过项 / 偏差项 / 处理」；偏差不得隐藏。
- `遗留与下一步`：未完成项、依赖票号、是否阻塞外部 gate。

## 与总账的关系

- 总账 [prism-ui-redesign.md](../prism-ui-redesign.md) 的 §1 状态表是唯一权威；分包记录完成后回写状态，两处不得矛盾。
- 本目录文件只增不改历史结论；需要推翻旧结论时追加「接续记录：日期 + 原因」，不删除旧段落。
- 渲染图不入库；需要入库的评审样张按 [render-archive.md](../render-archive.md) 政策处理。
- 文档同步顺序：Spec 条款 → ADR 0023 接续记录 → 总账 → 本目录分包记录 → 三索引。
