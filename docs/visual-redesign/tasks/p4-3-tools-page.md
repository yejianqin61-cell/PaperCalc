# P4-3 分组工具页

## 1. 这个任务在哪

- **阶段 4 工具页与统一模板**，目标是主屏一键进工具页。
- **本任务落地 R-6 功能入口一目了然** 的界面：下拉菜单换成分组工具页，两次点击打开任一功能。
- **前置**：P4-1 功能目录模型。**等它的**：P4-6 UI 测试。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/App/CalculatorScreen.swift` 的 `toolsMenu` — 每个入口打开前要做哪些准备（快照、角度、精度）。
- 同文件的 `.sheet` 链 — 各功能页怎么呈现。
- `design/visual-redesign/prototype.png` — 工具页长什么样。

**已定**

- 工具页是一张半屏面板：每组一个标题加自适应网格，每格是图标、名称、一句说明。
- 点一格：先关工具页，在它的 `onDismiss` 里打开目标页。两个面板叠着开会丢一个。
- `advanced-tools-open` 保留在工具栏按钮上；16 个打开标识沿用旧值。
- 不能点的格子置灰；公式过复杂时底部写明原因。

**边界与接缝**

- 新文件 `Sources/PaperCalcUI/Tools/ToolsView.swift`。
- `CalculatorScreen` 新增 `open(_ tool: CalculatorTool)`，`switch` 不写 `default`。
- 不改任何功能页内部。

**运行**

- `python scripts/gate/gate.py --only typecheck --only rules`

**会卡的地方**

- 如果某个入口的准备步骤依赖菜单本身（比如焦点），停下来报告。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 写 `ToolsView`，打开标识用一个不带 `default` 的 `switch` 逐个写字面量。
3. 把 `toolsMenu` 换成按钮，加面板和 `onDismiss`。
4. 逐个对照旧菜单，把准备步骤搬进 `open(_:)`。
5. 跑类型检查和规则检查，提交。

## 4. 测试用例

| 输入 | 期望 |
|---|---|
| 类型检查两个平台 | 通过 |
| 规则检查 | 16 个打开标识和 `advanced-tools-open` 一个不少 |
| 逐项对照 `open(_:)` 与旧菜单 | 快照、角度、精度的准备步骤一致 |
