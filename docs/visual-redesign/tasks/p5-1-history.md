# P5-1 历史半屏面板，条目按公式排版

## 1. 这个任务在哪

- **阶段 5 历史、设置、图像**，目标是三个页面像正式产品。
- **本任务落地 R-8 历史页和设置页做成原生样式** 的历史部分。
- **前置**：无。**等它的**：阶段总结。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/App/CalculatorScreen.swift` 的历史面板和 `historySidebar` — 两处直接显示 `formulaText`，`3/(x+1)` 会显示成 `3/x+1`。
- `Sources/PaperCalcUI/Components/RecentHistoryList.swift` — 主屏最近记录已经按结构排版和念读。
- `CalculatorScreen.swift` 的 `noticePanel` — 读失败和写失败两种重试提示。

**已定**

- 主屏最近记录、历史面板、侧栏三处用同一个公式排版和念读文字。
- 历史面板从半屏起，可拉到全屏。搜索和左滑删除照旧，删除按钮念“删除历史记录”。
- 读失败重试和写失败重试三处都有。标识：主屏沿用 `history-retry-read`、`history-retry-save`；面板沿用 `history-sheet-retry-read`、新增 `history-sheet-retry-save`；侧栏沿用 `history-sidebar-retry-read`、新增 `history-sidebar-retry-save`。

**边界与接缝**

- 接缝：`HistoryEntryText.formula(for:)`、`spoken(for:)`，放 `Sources/PaperCalcUI/Display/HistoryEntryText.swift`。
- 不改历史存储。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.HistoryEntryTextTests`
- `python scripts/gate/gate.py --only typecheck --only rules`

**会卡的地方**

- 如果现有 `RecentHistoryTests` 的期望值要改，停下来报告。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 写 `HistoryEntryTextTests`，跑一次确认失败。
3. 写 `HistoryEntryText`，让最近记录改用它。
4. 抽出共用的公式视图和重试提示视图，接到三处。
5. 面板加半屏高度。
6. 跑类型检查和规则检查，提交。

## 4. 测试用例

| 条目 | 期望的公式文字 | 期望的念读 |
|---|---|---|
| 结构是分子 3、分母 x+1，结果 `1` | `3/(x+1)` | `3/(x+1) 等于 1` |
| 嵌套 100 层括号，`formulaText` 是 `深层算式`，结果 `1` | `深层算式` | `深层算式 等于 1` |
