# Task Brief: p1-1-graph-polish

## 1. Where this task sits

- **Phase 1 — 界面高级感与布局缺陷收口**，目标是修复 4 处实机截图瑕疵并提升原生质感，且本机三关门禁全绿。
- **本任务推进 R-2 函数图像标注避让、统一顶栏与美观公式显示**：新增纯函数处理公式上标美化与边缘/极值标注方位，并接入 `GraphView`。
- **Starts after**：无。**Waits on it**：`p1-4-phase1-verify`。

## 2. What the developer needs to know

**Read first**

- `Sources/PaperCalcUI/Graph/GraphView.swift` — 顶栏 `functionSelector`、左上 `formulaChip` 与 `Chart` 特征点标注的现有写法。
- `Sources/PaperCalcUI/Graph/GraphModel.swift` — `GraphViewport` 视口区间字段与 `editorFeatureAnnotations` 结构。
- `scripts/gate/stubs/Charts/Charts.swift` — 门禁 Linux 类型检查桩支持的 `.annotation(position:alignment:)` 签名。

**Settled**

- 保留所有既有无障碍标识（`func-editor-polynomial`、`graph-function-subtitle`、`graph-viewport-summary`、`close-graph-demo-button` 等）。
- 不改动 `MathEditorCore` 与 `MathSolverCore`；不在 `Graph/` 引入 `.system(size:` 固定字号。

**Edges and seam**

- 仅修改 `Sources/PaperCalcUI/Graph/` 及对应 `Tests/PaperCalcUITests/`。
- Seam：新增纯 Swift 格式化与标注方位测试，以及本机三关门禁 `typecheck` + `swift`。

**Run**

- `python3 scripts/gate/gate.py --only rules --only typecheck`
- `python3 scripts/gate/gate.py --only swift --filter GraphAnnotationLayoutTests`

**Unknowns**

- Linux 门禁 `Charts` 桩是否完整包含 `AnnotationPosition.bottom` / `Alignment.leading` / `Alignment.trailing`。若缺项则先查桩再定方案。

## 3. The workflow

1. 阅读第 2 节文件并确认 `GraphViewport` 与 `Charts` 桩签名，用一句话复述任务。
2. 先写红测试 `GraphAnnotationLayoutTests`（覆盖公式上标美化与左右边缘/极小值标注方位）。
3. 新增 `GraphPresentation.swift`（纯函数 `GraphFormulaFormatter.pretty(_:)` 与 `GraphAnnotationPlacement.resolve(label:x:viewport:)`）使测试变绿。
4. 将美化公式、统一选中的「当前算式」胶囊按钮与避让毛玻璃胶囊标注接入 `GraphView.swift`。
5. 跑规则、双端类型检查与 `GraphAnnotationLayoutTests`。
6. 提交 commit。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | `x^(3)-3x` | `x³ − 3x` | `GraphFormulaFormatter.pretty(_:)` |
| 2 | `x^(2)+2x-1` | `x² + 2x − 1` | `GraphFormulaFormatter.pretty(_:)` |
| 3 | `x^(12)+1` | `x¹² + 1` | `GraphFormulaFormatter.pretty(_:)` |
| 4 | 左边缘根 `x = -1.73`, `vp = [-2, 2]` | 方位 `.top`，对齐 `.leading` | `GraphAnnotationPlacement.resolve` |
| 5 | 右边缘根 `x = 1.73`, `vp = [-2, 2]` | 方位 `.top`，对齐 `.trailing` | `GraphAnnotationPlacement.resolve` |
| 6 | 极小值 `label = "极小"`, `x = 1`, `vp = [-2, 2]` | 方位 `.bottom`，对齐 `.center` | `GraphAnnotationPlacement.resolve` |
