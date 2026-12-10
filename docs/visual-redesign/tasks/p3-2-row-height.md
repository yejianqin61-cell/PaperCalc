# P3-2 键少的页把行拉高

## 1. 这个任务在哪

- **阶段 3 原生键盘**，目标是所有分页没有空键和灰键。
- **本任务落地 R-4 键盘有原生质感** 里的“键少的页把行拉高”。
- **前置**：P3-1 键位表。**等它的**：P3-3 按压反馈。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/Keyboard/KeyboardView.swift` 的 `KeyboardMetrics`、`totalHeight`、`keyGrid` — 现在每行高度从哪来。
- `Sources/PaperCalcUI/Keyboard/KeyboardModel.swift` — 纯逻辑放这里，Linux 测试才编得到。

**已定**

- 键盘总高度不变，仍按 4 行功能行加 2 行固定行计算。
- 运算行和常驻行高度不变，换页时这两行的位置不动。
- 功能行平分原来 4 行占的高度。

**边界与接缝**

- 接缝：新增 `KeyboardLayout.pageRowHeight(rowCount:keyHeight:gap:) -> Double`，写在 `KeyboardModel.swift`。
- `KeyboardMetrics` 的数值不变。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.KeyboardRowHeightTests`
- `python scripts/gate/gate.py --only typecheck --only rules`

**会卡的地方**

- `KeyboardView.swift` 整个在 `#if canImport(SwiftUI)` 里，Linux 测不到；高度公式不要写在那里。

## 3. 步骤

1. 读上面两处，用一句话复述任务。
2. 写下表的失败测试。
3. 实现高度公式。
4. 让键盘视图按页的行数取行高。
5. 跑门禁，提交。

## 4. 测试用例

`pageRowHeight(rowCount, keyHeight, gap)`，误差 0.001：

| 输入 | 期望 |
|---|---|
| `(4, 44, 5)` | `44` |
| `(3, 44, 5)` | `181 / 3` |
| `(2, 44, 5)` | `93` |
| `(3, 54, 6)` | `74` |
| `(2, 50, 6)` | `106` |
| `(0, 44, 5)` | 同 1 行：`191` |
| `(9, 44, 5)` | 同 4 行：`44` |
