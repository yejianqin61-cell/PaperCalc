# P2-3 原生导航栏，编辑区高度随内容伸缩

## 1. 这个任务在哪

- **阶段 2 新主屏**，目标是主屏上半部分装满内容、结果按公式排版。
- **本任务落地 R-5 顶部工具栏改成原生样式** 和 **R-2 主屏重排** 的编辑区部分。
- **前置**：P2-2 结果卡片。**等它的**：P2-4 最近历史。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/App/CalculatorScreen.swift` 的 `topToolbar` — 每个按钮点下去做什么。
- `Sources/PaperCalcUI/App/CalculatorLayout.swift` — 现有布局规则放哪。
- `Sources/PaperCalcUI/Editor/MathEditorView.swift` 末尾 — 最小高度 140 写死在哪。
- `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` 里的 `linear-system-open`、`open-graph-demo-button`。

**已定**

- 系统导航栏：左边角度胶囊；右边撤销、重做、历史、工具、设置五个图标。
- 本阶段工具和设置先用菜单：方程组、函数图像进工具菜单，精度进设置菜单。阶段 4、5 换成整页。
- 设置菜单沿用标识 `calculation-precision`。撤销、重做的无障碍名称不变。

**边界与接缝**

- 接缝：`CalculatorLayout.formulaRows(_:)` 和 `CalculatorLayout.editorHeight(rows:availableHeight:)`
- 键盘不动。macOS 的实体键盘处理照旧。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.EditorHeightTests`
- `python scripts/gate/gate.py --only rules --only typecheck`

**会卡的地方**

- 吸入动画靠编辑区坐标。发现要改动画数据流才能完成时，停下来报告。

## 3. 步骤

1. 读上面四处，用一句话复述任务。
2. 写高度规则的失败测试，再实现。
3. 换导航栏，移动方程组、函数图像、精度的入口。
4. 编辑区高度接上规则。
5. 改 UI 测试：点方程组、函数图像之前先点工具。
6. 跑门禁，提交。

## 4. 测试用例

行数：并排取最大；分数是上下相加；积分、求和至少 3；导数至少 2。

| 输入 | 期望 |
|---|---|
| 空公式 | 1 行 |
| 1/3 + 1/6（两个分数） | 2 行 |
| 分子本身是分数 | 3 行 |
| 根号里是分数 | 2 行 |
| 积分 | 3 行 |
| `editorHeight(rows: 1, availableHeight: 800)` | 96 |
| `editorHeight(rows: 2, availableHeight: 800)` | 136 |
| `editorHeight(rows: 9, availableHeight: 800)` | 216（最多按 4 行算） |
| `editorHeight(rows: 4, availableHeight: 500)` | 150（不超过可用高度的三成） |
| `editorHeight(rows: 1, availableHeight: 100)` | 96（不低于一行） |
