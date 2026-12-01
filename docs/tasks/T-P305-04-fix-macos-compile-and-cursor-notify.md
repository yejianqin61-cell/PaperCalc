# T-P305-04：修复覆盖层 macOS 编译错误并统一公开光标入口去重通知

## 1. 任务位置

- **Phase 2 修复覆盖层编译阻塞并收口光标状态通知**，目标是消除 macOS 编译阻塞、收口单次状态通知并保障模拟器定位稳定。
- **本任务推进 R-5 消除覆盖层 macOS 编译错误与光标移动重复状态通知**，同时加固 R-1 点击公式任意位置定位光标、R-3 长按键盘区进入触控板模式并随拖动更新光标、R-4 结束拖动退出触控板模式且不污染按键分页与撤销栈。
- **开始前**：Phase 1 已提交（`ece81d3`），CI Run `#46624895063` 指出 `CellOverlay.swift:467` 与 `:826` 编译错误。**等待本任务**：`easy-summary` 更新与 PR #14 远端复核。

## 2. 开发者须知

**先读**

- `Sources/PaperCalcUI/Editor/CellOverlay.swift` — `formulaNodes` 的 `.sum` 模式匹配与 `handleTrackpad(_:in:)` 如何更新光标。
- `Sources/PaperCalcUI/App/AbsorbAnimator.swift` — `CalculatorScreenModel.editor` 访问级别、`moveCursor(to:)` 与无标签 `handleTrackpad(_:)` 通知时机。
- `Sources/PaperCalcUI/App/CalculatorScreen.swift` — `onTrackpad` 与 `onSelectCursor` 是否与 `model.onStateChange` 重复递增 `revision`。
- `Sources/PaperCalcUI/Editor/MathEditorView.swift` — 无子无障碍元素的编辑框如何向 XCUITest 暴露 `math-editor-view`。
- `Sources/PaperCalcUI/Keyboard/KeyboardView.swift` — 触控板结束时 `consumeSwipeSuppression()` 在不同手势回调顺序下是否必被消费。

**已定**

- `FormulaNode.sum` 定义为 `sum(lower:upper:body:)` 三参数（`Sources/MathEditorCore/MathEditor.swift:38`），上限分支须匹配 `(.sum(_, upper, _), .upper)`。
- `CalculatorScreenModel.editor` 保持 `public private(set)` 封装（`AbsorbAnimator.swift:213`），跨文件与同类内触控板移动统一调用公开 `moveCursor(to:)`。
- `CalculatorScreenModel.moveCursor(to:)` 仅在 `editor.snapshot` 实际变化时触发一次 `onStateChange?()`，`CalculatorScreen` 依赖该回调而不重复手写 `revision &+= 1`。
- `MathEditorView` 对齐 `GraphDemoView.swift:203` 采用 `.accessibilityElement(children: .ignore)` 搭配标签暴露叶节点，确保模拟器 `math-editor-view` 稳定可点。

**边界与接缝**

- 仅修改 `Sources/PaperCalcUI/{Editor,App,Keyboard}` 相关文件与 `Tests/PaperCalcUITests/{PrototypeWiringTests,MathEditorViewTests}.swift`，不触碰 `MathEditorCore` 或主工作树。
- 测试接缝：复用既有 `PrototypeWiringTests`（本机双平台可跑）与 `MathEditorViewTests` / `PaperCalcAppUITests`（macOS 与模拟器可跑）。

**运行**

- `swift test --scratch-path C:\Temp\papercalc-p305-build`
- `powershell -ExecutionPolicy Bypass -File scripts/test-linux.ps1`
- `python -I tests-spec/input-order/validate_input_order_cases.py`

**未知**

- 若本机 Docker 守护进程未启动导致 `scripts/test-linux.ps1` 无法连接容器，记录实际错误并以 Windows `swift test` 加远端 Linux CI 核对，禁止伪造本地容器通过。

## 3. 工作步骤

1. 阅读第 2 部分并用一句话复述本任务：修正覆盖层 `.sum` 元数与私有写属性越权调用，统一经公开 `moveCursor(to:)` 单次通知状态，并加固测试与无障碍暴露。
2. 在 `PrototypeWiringTests` 先写失败单测，断言原位点击/微移不触发 `onStateChange`、有效跨位移动仅触发 1 次通知；同步在 `MathEditorViewTests` 补充 `.sum` 上下限与主体点选及带视图拖动单次通知断言，提交测试。
3. 在 `CellOverlay.swift` 修正 `:467` 为 `.sum(_, upper, _)`，并将 `:826-827` 改为 `_ = moveCursor(to: targetCursor)`。
4. 在 `AbsorbAnimator.swift` 收口 `moveCursor(to:)` 仅当快照变更时通知一次，并在无标签 `handleTrackpad(_:)` 复用 `moveCursor(to:)`；在 `CalculatorScreen.swift` 移除 `onTrackpad` 与 `onSelectCursor` 重复的 `revision &+= 1`。
5. 在 `MathEditorView.swift` 改为叶节点无障碍暴露，在 `KeyboardView.swift` 确保 `consumeSwipeSuppression()` 不因短路遗留到下一次滑动。
6. 运行 Windows `swift test`、Linux 容器测试、Python 参考题校验与 `git diff --check`，通过后独立提交修复并转入 `easy-summary`。

## 4. 测试用例

| 用例 | 输入 | 预期 | 接缝 |
|---|---|---|---|
| 1 | `1+2+3`（光标 `@5`），调用 `moveCursor(to: []@5)`、越界 `[]@9`、再调用 `moveCursor(to: []@2)` | 前两次 `onStateChange` 计数增 0，第 3 次移至 `@2` 且计数仅增 1 | `PrototypeWiringTests` |
| 2 | 无标签触控板依次发送 `.began`、`.moved(-5)`、`.moved(-40)`、`.moved(-42)`、`.ended` | 光标落在 `@3`，`onStateChange` 总计精确触发 3 次（开始、跨步、结束） | `PrototypeWiringTests` |
| 3 | 含非空上下限与主体的 `Σ` 公式，分别点击 `lower`、`upper`、`body` 子格内部 | 均编译通过并分别落入 `[0:lower]`、`[0:upper]`、`[0:body]` 对应位置 | `MathEditorViewTests` |
| 4 | 挂载 `MTMathUILabel` 时触控板微移 `dx: -0.5` 后再左拖跨过分母原子并结束 | 微移不触发通知，跨原子移动仅触发 1 次通知（无重复通知），结束触发 1 次 | `MathEditorViewTests` |
| 5 | 模拟器启动应用查询 `math-editor-view` 点击公式并长按键盘左拖后松手 | 控件 3 秒内命中，光标左移且不误输数字或切页，松手后按键恢复 | `PaperCalcAppUITests` |
