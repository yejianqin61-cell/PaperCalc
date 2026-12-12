# P2-2 结果卡片和检查提示卡片

## 1. 这个任务在哪

- **阶段 2 新主屏**，目标是主屏上半部分装满内容、结果按公式排版。
- **本任务落地 R-3 结果区像成品**：结果按公式显示、分段切换、长按复制、预览行不再露源码。
- **前置**：P2-1 结果字符串排版成公式。**等它的**：P2-3 导航栏和编辑区。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/App/CalculatorScreen.swift` 的 `body` 和 `previewRow` — 现在哪些东西在什么条件下出现。
- `Sources/PaperCalcUI/Editor/MathEditorView.swift` — 怎么把 SwiftMath 标签包进 SwiftUI（两个平台）。
- `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` 里的 `calculation-` 和 `formula-preview` — 测试依赖哪些标识和文字。

**已定**

- 现有标识一个不删；结果元素的无障碍文字仍是原始结果字符串，并带「静态文字」属性。
- 超过 32 个字符的结果放进横向滚动区 `calculation-result-scroll`。
- 状态判断放进纯函数，视图只负责画。

**边界与接缝**

- 接缝：`ResultPanelState.make(result:preview:isCalculating:isBlocked:formula:)`
- 不动键盘和顶部工具栏。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.ResultPanelStateTests`
- `python scripts/gate/gate.py --only rules --only typecheck`

**会卡的地方**

- 类型检查缺某个系统接口的桩时，先确认它在 iOS 17 和 macOS 14 上存在，再补桩并单独提交。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 写状态函数的失败测试，再实现。
3. 做公式显示组件，包住 SwiftMath 标签。
4. 做结果卡片和检查提示卡片，换掉主屏的结果行和预览行。
5. 改 UI 测试：切换格式点分段控件的「小数」；`formula-preview` 断言 `3/(x+1)`。
6. 跑门禁，提交。

## 4. 测试用例

| 输入 | 期望 |
|---|---|
| 正在计算，没有被阻止 | `.calculating` |
| 有结果 `579` | `.result("579")` |
| 有结果，同时被阻止 | `.result(原结果)` |
| 没有结果，被阻止 | `.hidden` |
| 被阻止且正在计算，没有结果 | `.hidden` |
| 没有结果，有预览 `-9` | `.preview("-9")` |
| 没有结果和预览，公式为空 | `.hidden` |
| 没有结果和预览，公式是分数 3 over x+1 | `.hint("3/(x+1)")` |
