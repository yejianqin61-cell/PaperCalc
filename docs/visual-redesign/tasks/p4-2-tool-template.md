# P4-2 共用组件，先套矩阵页

## 1. 这个任务在哪

- **阶段 4 工具页与统一模板**，目标是任一功能页外观一致。
- **本任务落地 R-7 所有工具页用同一套视觉模板**：页头、主按钮、结果卡三个组件，矩阵页打头。
- **前置**：P4-1 功能目录模型。**等它的**：P4-4 数值页、P4-5 符号页。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/App/MatrixCalculatorView.swift` — 第一个要换外观的页面。
- `Sources/PaperCalcUI/Components/ResultPanel.swift` 的 `resultElement` — 结果元素怎么对辅助功能暴露。
- `Sources/PaperCalcUI/Display/ResultTypesetter.swift` — 什么字符串能排版，不能时返回 `nil`。

**已定**

- 结果分两种：`ToolResultContent.formulas([String], note: String?)` 和 `.text(String)`。
- 页面结构仍是 `Form`；标识写在调用处，不当参数传进组件。
- 结果元素忽略子元素，念读文字是改版前那一整句，带静态文本特征。公式过宽时横向滚动，纯文字可换行，长按复制。

**边界与接缝**

- 接缝：`ToolResultFormatter.content(for:)`、`content(forMatrix:)`、`spokenMatrix(_:)`，放 `Sources/PaperCalcUI/Display/ToolResultFormatter.swift`。
- 视图放 `Sources/PaperCalcUI/Components/ToolTemplate.swift`：`ToolHeader`、`ToolPrimaryButton`、`ToolResultView`。
- 不改 `ResultTypesetter`，不改任何模型的结果字符串。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.ToolResultFormatterTests`
- `python scripts/gate/gate.py --only typecheck --only rules`

**会卡的地方**

- 如果桩模块缺组件要用的接口，先单独提交桩，只加 iOS 17 / macOS 14 就有的接口。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 写格式化测试，跑一次确认失败。
3. 写 `ToolResultFormatter`：先按第一个 `；` 分出条件说明，再按 `，` 分多条结果，再认“外层一对括号且顶层有逗号”的向量，其余交给 `ResultTypesetter`。任一段排不出来，整条按原文显示。
4. 提交格式化器。
5. 写三个组件，套到矩阵页。
6. 跑类型检查和规则检查，提交。

## 4. 测试用例

| 输入 | 期望 |
|---|---|
| `4/27` | 一条公式 `\frac{4}{27}`，无说明 |
| `x = 1/3，y = 1/6` | 两条公式 `x=\frac{1}{3}`、`y=\frac{1}{6}` |
| `(5, 7, 9)` | 一条公式 `\left(5,\;7,\;9\right)` |
| `(x - 1)(x + 1)` | 一条公式 `\left(x-1\right)\left(x+1\right)`（不当成向量） |
| `x + 1；x ≠ 1` | 公式 `x+1`，说明 `x ≠ 1` |
| `无解` | 原文 |
| 矩阵 `[["1","2"],["3","4"]]` | `\begin{bmatrix}1&2\\3&4\end{bmatrix}` |
| 矩阵 `[["1/2"]]` | `\frac{1}{2}`，不加方括号 |
| 念读上面的 2×2 | `第 1 行：1，2；第 2 行：3，4` |
