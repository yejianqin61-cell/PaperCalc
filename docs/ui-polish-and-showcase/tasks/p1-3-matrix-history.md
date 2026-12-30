# Task Brief: p1-3-matrix-history

## 1. Where this task sits

- **Phase 1 — 界面高级感与布局缺陷收口**，目标是修复 4 处实机截图瑕疵并提升原生质感，且本机三关门禁全绿。
- **本任务推进 R-3 矩阵二维网格输入与紧凑历史列表**：矩阵页改为带括号装饰的二维网格并合并行列选择器；历史列表行改为紧凑横向布局。
- **Starts after**：无。**Waits on it**：`p1-4-phase1-verify`。

## 2. What the developer needs to know

**Read first**

- `Sources/PaperCalcUI/App/MatrixCalculatorView.swift` — 当前矩阵维度选择器和单元格渲染。
- `Sources/PaperCalcUI/Components/HistoryEntryRow.swift` — 历史面板条目行布局。
- `ios/PaperCalcAppUITests/VisualBaselineUITests.swift` — 矩阵输入标识（`matrix-A-0-0` 等）与历史行（`history-row`）查找方式。

**Settled**

- 保留所有 `matrix-\(name)-\(row)-\(column)`、`matrix-calculate`、`matrix-result` 标识与 `.scrollDismissesKeyboard(.immediately)`。
- `HistoryEntryRow` 必须继续使用 `TruncateIfTooWide` 包裹 `HistoryFormula` 和 `ResultValue`，禁止 `.clipped()`。

**Edges and seam**

- 仅修改 `Sources/PaperCalcUI/App/MatrixCalculatorView.swift` 与 `Sources/PaperCalcUI/Components/HistoryEntryRow.swift`。
- Seam：本机三关门禁（`rules`、`typecheck`、`swift`）。

**Run**

- `python3 scripts/gate/gate.py --only rules --only typecheck`
- `python3 scripts/gate/gate.py --only swift --filter Matrix`

## 3. The workflow

1. 阅读第 2 节文件，用一句话复述任务。
2. 在 `MatrixCalculatorView.swift` 中将行数/列数选择器合并为紧凑顶行，并将每行单元格放入横向 `HStack`，外侧加简洁矩阵括号视觉边框。
3. 在 `HistoryEntryRow.swift` 中将公式与结果改为紧凑横向 `HStack` 居中对齐，压缩行高并保留无障碍与截断容器。
4. 跑规则、双端类型检查与相关 Swift 单测。
5. 提交 commit。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | 矩阵页保留 `.scrollDismissesKeyboard(.immediately)` 与全部 `matrix-A-r-c` 标识 | `rules` 0 问题 | `gate.py --only rules` |
| 2 | 矩阵二维网格与历史横向行双端编译 | iOS / macOS 桩全绿 | `gate.py --only typecheck` |
| 3 | 矩阵与历史单元测试 | 全量通过 | `gate.py --only swift` |
