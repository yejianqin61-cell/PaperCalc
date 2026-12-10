# P4-4 套到其余数值功能页

## 1. 这个任务在哪

- **阶段 4 工具页与统一模板**，目标是任一功能页外观一致。
- **本任务落地 R-7 所有工具页用同一套视觉模板**：向量、复数、统计、二项分布、几何分布、单位换算、方程组、两个区间求根页。
- **前置**：P4-2 共用组件。**等它的**：P4-6 UI 测试。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/App/StatisticsView.swift` — 结果是十来行文字，各有缺值时的说法。
- `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` 里 `geometric-result`、`vector-result`、`linear-system-result`、`numeric-equation-result` — 断言的是哪句话。
- `Sources/PaperCalcUI/Components/ToolTemplate.swift` — 三个组件怎么用。

**已定**

- 每页：页头、输入区照旧、主按钮、结果卡。
- 念读文字和改版前整句一致，比如 `P(X = k) = 4/27`、`x = 1/3，y = 1/6`。
- 统计结果改成“名称—值”行，缺值时的说法逐字沿用。

**边界与接缝**

- 接缝：`StatisticsRows.rows(for:)`，单变量和配对各一个，返回 `[LabeledResult]`（`label`、`value`），放 `Sources/PaperCalcUI/Display/StatisticsRows.swift`。
- 不改任何模型。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.StatisticsRowsTests`
- `python scripts/gate/gate.py --only typecheck --only rules`

**会卡的地方**

- 如果某页的结果标识原来挂在整个分区上，换组件后仍要能用原来的查询找到；做不到就停下来报告。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 写统计行测试，跑一次确认失败。
3. 写 `StatisticsRows`，提交。
4. 九个页面逐个套组件。
5. 跑类型检查和规则检查，提交。

## 4. 测试用例

| 输入 | 期望 |
|---|---|
| 单变量 `1, 2, 3` | 依次十行：数量 3、均值 2、最小值 1、中位数 2、最大值 3、极差 2、总体方差 2/3、样本方差 1，另有两行标准差 |
| 单变量 `5` | 样本方差行是“至少需要两个数据”，样本标准差行同样 |
| 配对 X `1,2,3`、Y `2,4,6` | 回归行是 `y = (2)x + (0)`，相关系数行是 `1` |
| 配对 X `1,1,1`、Y `1,2,3` | 回归行是“不可确定：X 数据没有变化” |
