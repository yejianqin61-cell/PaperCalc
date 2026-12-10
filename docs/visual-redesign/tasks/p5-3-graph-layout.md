# P5-3 图像页去掉 Demo 命名，改全屏和浮动控件

## 1. 这个任务在哪

- **阶段 5 历史、设置、图像**，目标是三个页面像正式产品。
- **本任务落地 R-9 函数图像页像正式功能** 的命名和布局。
- **前置**：无。**等它的**：P5-4 说明页。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/Graph/GraphDemoView.swift` — 页面现在从上到下：标题、示例选择、说明条、图、缩放按钮、脚注。
- `Sources/PaperCalcUI/Graph/GraphDemoModel.swift` — 要改名的两个类型。
- `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` 里 `graph-`、`func-` 开头的标识 — 一个都不能丢。

**已定**

- 改名：`GraphDemoModel`→`GraphModel`，`DemoFunction`→`ReferenceCurve`，`GraphDemoSheet`→`GraphSheet`，`GraphDemoContentView`→`GraphContentView`，`intersectionsWithQuadraticDemo`→`intersectionsWithReferenceQuadratic`，`isShowingGraphDemo`→`isShowingGraph`，`initiallyShowingGraphDemo`→`initiallyShowingGraph`，文件名跟着改。
- 标识不改，`open-graph-demo-button`、`close-graph-demo-button` 里的 demo 用户看不到。
- 图占掉剩下的全部高度；放大、缩小、复位是图右下角的浮动圆按钮，各有中文辅助功能标签。

**边界与接缝**

- 接缝：无新增。不改绘图能力。
- 改名一次提交，布局一次提交。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.GraphModelTests --filter PaperCalcUITests.PolynomialGraphTests`
- `python scripts/gate/gate.py --only typecheck --only rules`

**会卡的地方**

- 现有图像测试的期望值如果要改，停下来报告。注释行不要改动，门禁会把改过的注释当成新注释。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. `git mv` 改文件名，改类型名，跑两组图像测试，提交。
3. 改布局和浮动控件。
4. 跑类型检查和规则检查，提交。

## 4. 测试用例

| 输入 | 期望 |
|---|---|
| 改名后的两组图像测试 | 全过，期望值一个不改 |
| 在 `Sources` 里搜 `Demo` | 只剩两个标识字符串 |
| 规则检查 | 没有丢失的无障碍标识 |
