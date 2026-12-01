# T-P305-02：实现键盘触控板状态机与屏幕模型拖动映射

## 1. 任务位置

- **Phase 1 点选公式定位与键盘触控板拖动闭环**，目标是点击公式任意位置或长按键盘拖动即可定位光标且不污染其他状态。
- **本任务推进 R-3 长按键盘区进入触控板模式并随拖动更新光标、R-4 结束拖动退出触控板模式且不污染按键分页与撤销栈**。
- **开始前**：`T-P305-01` 光标直达入口与覆盖层坐标命中已完成。**等待本任务**：`T-P305-03` 视图手势接线与模拟器验证。

## 2. 开发者须知

**先读**

- `Sources/PaperCalcUI/Keyboard/KeyboardModel.swift` — 现有分页切换、长按变体与按键激活状态机。
- `Sources/PaperCalcUI/App/AbsorbAnimator.swift` — `CalculatorScreenModel` 如何持有编辑器并分发界面事件。
- `Tests/PaperCalcUITests/KeyboardTests.swift` — 键盘交互状态机的模型层单测写法。
- `Tests/PaperCalcUITests/MathEditorViewTests.swift` — 结合 `MTMathUILabel` 的编辑框测试接缝。

**已定**

- 长按激活阈值默认取 `0.45` 秒（对齐 iOS 原生空格触控板手势体感，`m1-p3-05-plan.md` 默认约定）。
- 挂载 `MTMathUILabel` 时，触控板拖动以起始光标矩形中心为锚点叠加 `(dx, dy)` 走 `CellOverlayModel.hitTestCursor`；未挂载视图时按每 `18pt` 一步沿书写顺序回退步进（`m1-p3-05-plan.md` 默认约定）。
- 触控板激活期间收起已展开的变体浮层，禁止触发普通键输出与水平切页，且全过程不修改编辑器撤销/重做栈（`m1-p3-05-cursor-interaction.md` §2）。

**边界与接缝**

- 涉及 `Sources/PaperCalcUI/Keyboard/KeyboardModel.swift`、`Sources/PaperCalcUI/App/AbsorbAnimator.swift`。
- 测试接缝：复用既有 `MathEditorViewTests`、`KeyboardTests` 与 `PrototypeWiringTests`。

**运行**

- `./scripts/test-linux.ps1`
- `swift build`

**未知**

- 若触控板结束后的同帧切页抑制标志未能一次性消费，可能导致后续正常横滑失灵；单测须验证结束后下一次横滑立即恢复正常。

## 3. 工作步骤

1. 阅读第 2 部分并用一句话复述本任务范围。
2. 在 `KeyboardTests` 与 `PrototypeWiringTests` 写失败测试：验证触控板开始、拖动位移、结束复位、抑制切页与按键输出、结束后正常切页恢复及无撤销栈污染。
3. 在 `KeyboardInteractionState` 增加 `TrackpadEvent`、`isTrackpadActive`、`beginTrackpad`、`updateTrackpad`、`endTrackpad` 与 `consumeSwipeSuppression`。
4. 在 `CalculatorScreenModel` 增加 `isTrackpadActive` 与 `handleTrackpad(_:in:)`，支持排版视图二维投影与无视图书写顺序步进。
5. 在 `MathEditorViewTests` 增加结合真实 `MTMathUILabel` 排版的长按拖动跨原子/跨分子分母定位与松手结束测试。
6. 运行 `./scripts/test-linux.ps1` 与 `swift build`，确认测试通过后提交。

## 4. 测试用例

| 用例 | 输入 | 预期 | 接缝 |
|---|---|---|---|
| 1 | `3/(x+1)` 光标在分母末尾，触发触控板 `.began` 后向左拖动 `.moved(dx: -36, dy: 0)` | `isTrackpadActive == true`，光标左移进入分母内部（位置小于 3） | `MathEditorViewTests` |
| 2 | 同一分母末尾起点触发 `.began` 后向上拖动至分子高度 | 光标跨过分数线落入 `[0:numerator]` | `MathEditorViewTests` |
| 3 | 发送 `.ended` 结束拖动 | `KeyboardInteractionState` 与 `CalculatorScreenModel` 的 `isTrackpadActive` 均为 `false`，光标保持更新后位置 | `MathEditorViewTests` |
| 4 | 触控板激活期间调用 `activateKey` 与切页抑制消费，结束后再横滑 `-60` | 激活期不发出键值、同次释放不切页，下一次横滑正常切到 `函数` 页 | `KeyboardTests` |
| 5 | 输入 `1+2+3` 后无标签模式下拖动 `dx: -40` 并结束，再按一次 `undo` | 拖动后光标左移 2 步到 `[]@3`；一次 `undo` 撤销字符 `3`（证明拖动未占撤销步） | `PrototypeWiringTests` |
