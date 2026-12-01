# T-P305-03：接通编辑框点击与键盘长按拖动手势并补充模拟器验证

## 1. 任务位置

- **Phase 1 点选公式定位与键盘触控板拖动闭环**，目标是点击公式任意位置或长按键盘拖动即可定位光标且不污染其他状态。
- **本任务完成 R-1 点击公式任意位置定位光标、R-3 长按键盘区进入触控板模式并随拖动更新光标、R-4 结束拖动退出触控板模式且不污染按键分页与撤销栈在界面层与模拟器层的闭环**。
- **开始前**：`T-P305-01` 与 `T-P305-02` 已提交。**等待本任务**：`easy-summary` 总结与开放 PR 提审。

## 2. 开发者须知

**先读**

- `Sources/PaperCalcUI/Editor/MathEditorView.swift` — 编辑框包装层、闪烁计时重置与标签持有方式。
- `Sources/PaperCalcUI/Keyboard/KeyboardView.swift` — 键盘按钮网格、`contextMenu` 长按变体与左右滑手势。
- `Sources/PaperCalcUI/App/CalculatorScreen.swift` — 主界面如何连接 `MathEditorView`、`KeyboardView` 与 `CalculatorScreenModel`。
- `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` — 模拟器端到端触控手势与 `formula-diagnostic` 断言约定。

**已定**

- `formula-diagnostic` 字符串格式保持 `latex=...|cursor=...` 不变，确保既有模拟器用例零回归（`CalculatorScreen.swift:200`）。
- 函数页（`.functions`）上静止长按移动未满 `5pt` 时不进入触控板模式，确保 `sin` / `log` 的 `.contextMenu` 长按变体菜单正常弹出（`PaperCalcAppUITests.swift:379`）。
- 编辑框底层 `MTMathUILabel` 在 UIKit 下关闭直接触摸拦截，由外层 SwiftUI 统一接收点击坐标并重置光标常亮计时（`design/editor-visual-spec.md` §2）。
- 模拟器测试并非物理 iPhone 真机验证，总结与汇报中须如实区分（`m1-p3-05-cursor-interaction.md` §2）。

**边界与接缝**

- 涉及 `Sources/PaperCalcUI/Editor/MathEditorView.swift`、`Sources/PaperCalcUI/Keyboard/KeyboardView.swift`、`Sources/PaperCalcUI/App/CalculatorScreen.swift`、`ios/PaperCalcAppUITests/PaperCalcAppUITests.swift`。
- 测试接缝：`PaperCalcUITests`、`PaperCalcAppUITests`（由 macOS CI 运行模拟器触控录制）与本机 Linux 容器回归。

**运行**

- `./scripts/test-linux.ps1`
- `swift build`
- `python -I tests-spec/input-order/validate_input_order_cases.py`

**未知**

- 若系统手势中断未触发 `onEnded`，须由 `@GestureState` 复位回调兜底调用 `endTrackpad`，防止键盘停留于触控板态；若模拟器手势与按钮冲突，停止并排查原因。

## 3. 工作步骤

1. 阅读第 2 部分并用一句话复述本任务范围。
2. 在 `MathEditorView` 增加可选 `onSelectCursor` 回调，关闭 UIKit 标签自身命中拦截，接通点击坐标到 `CellOverlayModel.hitTestCursor` 并重置闪烁计时。
3. 在 `KeyboardView` 增加可选 `onTrackpad` 回调，接入长按序列拖动手势、`@GestureState` 取消兜底、同帧抬手防误触、触控板态键帽降透明度及无障碍状态值。
4. 在 `CalculatorScreen` 连接 `MathEditorView` 的点选回调与 `KeyboardView` 的触控板回调至 `CalculatorScreenModel`。
5. 在 `PaperCalcAppUITests` 新增 `testPhase3CursorTapAndTrackpadDrag`，在模拟器上实测点击 `1+2+3` 中间定位光标、长按键盘左拖移动光标且不误输按键或切页、松手后继续按键输入。
6. 运行 `./scripts/test-linux.ps1`、`swift build`、`python -I tests-spec/input-order/validate_input_order_cases.py` 与 `git diff --check`，通过后提交。

## 4. 测试用例

| 用例 | 输入 | 预期 | 接缝 |
|---|---|---|---|
| 1 | 模拟器输入 `1+2+3` 后点击 `math-editor-view` 水平 `x=55pt` 处 | `formula-diagnostic` 光标从 `@5` 移入式子中间（`0 < pos < 5`），随后按键插入在中间位置 | `PaperCalcAppUITests` |
| 2 | 模拟器输入 `1+2+3+4` 后在 `keyboard-view` 长按 `0.65s` 并向左拖动 | 公式保持 `1+2+3+4`（未误触数字键），仍停留在基础页（未误切页），光标从 `@7` 左移（`pos < 7`） | `PaperCalcAppUITests` |
| 3 | 模拟器拖动松手后点击 `key-9` | `keyboard-view` 退出触控板态，`9` 正常插入在更新后的光标位置 | `PaperCalcAppUITests` |
| 4 | 模拟器既有 `testPhase3KeyboardAndStructuredCells`（含横滑切页与 `sin`/`log` 长按菜单） | 全部既有断言继续通过，无手势冲突回归 | `PaperCalcAppUITests` |
