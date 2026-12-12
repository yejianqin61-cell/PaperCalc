# P2-4 主屏显示最近历史

## 1. 这个任务在哪

- **阶段 2 新主屏**，目标是主屏上半部分装满内容、结果按公式排版。
- **本任务落地 R-2 主屏重排** 里的「点最近历史插回公式」，填掉编辑区和键盘之间的空白。
- **前置**：P2-3 导航栏和编辑区。**等它的**：阶段 3 原生键盘。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/App/AbsorbAnimator.swift` 的 `historySearch`、`restoreHistory` — 读历史有什么副作用。
- `Tests/PaperCalcUITests` 里带 History 的测试 — 怎么造一个带历史存储的模型。
- `design/visual-redesign/prototype.png` 第 1、3 屏 — 这块长什么样。

**已定**

- 最多显示 3 条，新的在上。
- 读最近历史不改动错误提示状态。
- 每行是一个按钮，不暴露单独的静态文字，避免和历史页的搜索结果撞名。

**边界与接缝**

- 接缝：`CalculatorScreenModel.recentHistory(limit:)`
- 历史页和侧栏本阶段不改外观。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.RecentHistoryTests`
- `python scripts/gate/gate.py`

**会卡的地方**

- 如果存储返回的顺序不是新的在前，停下来报告。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 写模型方法的失败测试，再实现。
3. 做最近历史列表，公式按数学排版，点一行就插回。
4. 历史变化时刷新列表。
5. 跑完整门禁，提交。

## 4. 测试用例

| 输入 | 期望 |
|---|---|
| 没有历史存储 | 空列表 |
| 依次算出 5 个结果，`limit: 3` | 3 条，第一条是最后算的 |
| 只有 1 条历史，`limit: 3` | 1 条 |
| `limit: 0` | 空列表 |
| 存储读取抛错 | 空列表，`historyError` 保持原值 |
