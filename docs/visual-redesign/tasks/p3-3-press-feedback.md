# P3-3 按键加按压反馈和系统图标

## 1. 这个任务在哪

- **阶段 3 原生键盘**，目标是所有分页没有空键和灰键。
- **本任务落地 R-4 键盘有原生质感** 里的“按键有按压反馈”。
- **前置**：P3-2 行高。**等它的**：P3-4 分段标签。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/Keyboard/KeyboardView.swift` 的 `keyCell` — 按键怎么画、手势怎么挂。
- `Sources/PaperCalcUI/Keyboard/KeyboardModel.swift` 的 `accessibilityLabel` — 图标键的朗读名从哪来。
- `scripts/gate/stubs/SwiftUI` — 用到的新接口桩里有没有。

**已定**

- 按下时缩到 0.94，打开“减弱动态效果”时不做动画。
- 触感用 `sensoryFeedback`，每次按键触发一次轻冲击。
- 只有 `⌫`、`←`、`→` 换成系统图标。无障碍标识和朗读名不变。

**边界与接缝**

- 接缝：新增 `KeyDef.symbolName: String?`。按压效果只做类型检查。
- 长按变体菜单、长按移动光标、左右滑动翻页都不能受影响。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.KeyboardSymbolTests`
- `python scripts/gate/gate.py --only typecheck --only rules`

**会卡的地方**

- 桩里缺接口时单独提交补桩，只补 iOS 17 / macOS 14 就有的接口。
- 如果自定义按钮样式会吃掉长按手势，停下来报告。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 写 `symbolName` 的失败测试，再实现。
3. 补桩（如需要），单独提交。
4. 加按钮样式、触感和图标。
5. 跑门禁，提交。

## 4. 测试用例

| 输入（键标签） | `symbolName` |
|---|---|
| `⌫` | `delete.left` |
| `←` | `arrow.left` |
| `→` | `arrow.right` |
| `AC`、`=`、`7`、`sin`、`ANS` | `nil` |
