# P5-4 画不出的算式显示说明页

## 1. 这个任务在哪

- **阶段 5 历史、设置、图像**，目标是三个页面像正式产品。
- **本任务落地 R-9 函数图像页像正式功能** 的“不支持时显示说明页”。
- **前置**：P5-3。**等它的**：阶段总结。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/Graph/GraphView.swift` 里 `editorUnsupported` — 现在只是换一行小字。
- `Sources/PaperCalcUI/Graph/GraphModel.swift` 的 `TrigonometricGraph.init` — 支持范围的边界在这里。

**已定**

- 算式为空：照旧直接看示例曲线。
- 算式画不出：整页说明，列出支持的三类（多项式；sin、cos 套多项式；tan 套有理常数或一次式），按钮“看示例曲线”进入示例。
- 标识：说明页 `graph-unsupported`，按钮 `graph-show-examples`，关闭按钮沿用 `close-graph-demo-button`。

**边界与接缝**

- 接缝：`GraphSource(snapshot:degrees:)`，三种结果 `empty`、`plottable`、`unsupported`，放 `Sources/PaperCalcUI/Graph/GraphSource.swift`。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.GraphSourceTests`
- `python scripts/gate/gate.py --only typecheck --only rules`

**会卡的地方**

- 如果现有图像 UI 用例是从“画不出的算式”进入的，停下来报告。

## 3. 步骤

1. 读上面两处，用一句话复述任务。
2. 写 `GraphSourceTests`，跑一次确认失败。
3. 写 `GraphSource`，页面按它分支。
4. 写说明页。
5. 跑门禁，提交。

## 4. 测试用例

| 算式 | 期望 |
|---|---|
| x² | plottable |
| sin(x) | plottable |
| √x | unsupported |
| 空 | empty |
