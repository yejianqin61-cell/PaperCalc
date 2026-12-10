# P3-1 键位表去掉空键、锁定键和矩阵页

## 1. 这个任务在哪

- **阶段 3 原生键盘**，目标是所有分页没有空键和灰键。
- **本任务落地 R-4 键盘有原生质感** 里的“不留空键”。
- **前置**：阶段 2 新主屏。**等它的**：P3-2 行高、P3-4 分段标签。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/Keyboard/KeyboardModel.swift` — 键位表和分页状态怎么写的。
- `Tests/PaperCalcUITests/KeyboardTests.swift` — 哪些断言依赖锁定页和空键。
- `Sources/PaperCalcUI/Keyboard/KeyboardView.swift` — 哪里画空键和锁定键。

**已定**

- 删掉“矩阵·统计”页；矩阵和统计功能在工具菜单里。
- 删掉 `Rand`、`⌊x⌋`、`⌈x⌉`、`gcd`、`lcm`、`lim` 这六个锁定键，不实现它们。
- `KeyCategory` 不再有 `lock` 和 `empty`；`KeyboardPage` 不再有 `matrixStats` 和 `isLockedInM1`。
- 运算行和常驻行不变，仍是每页最下面两行。

**边界与接缝**

- 接缝：`KeyboardPage.pageRows`、`KeyboardPage.allCases`、`KeyboardInteractionState`。
- 不改手势、长按变体、自动回到基础页的行为。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.KeyboardTests`
- `python scripts/gate/gate.py --only typecheck --only rules`

**会卡的地方**

- 如果某个被删的键在 `KeyMap` 或模型里还有别的入口依赖它，停下来报告。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 按下表改测试，看它失败。
3. 改键位表和分页状态。
4. 删掉键盘视图里画空键、锁定键的分支。
5. 跑门禁，提交。

## 4. 测试用例

分页和顺序固定为 基础、函数、微积分、变量。各页的功能行（不含运算行和常驻行）：

| 页 | 行 |
|---|---|
| 基础 | `▭/▭ xⁿ x² 7 8 9` / `√ ⁿ√ \|x\| 4 5 6` / `π e % 1 2 3` / `×10ⁿ x⁻¹ n! 0 . (−)` |
| 函数 | `sin cos tan log logₐ eˣ` / `10ˣ nPr nCr mod \|x\| n!` / `π e % x⁻¹ ×10ⁿ` |
| 微积分 | `∫ₐᵇ ∫ Σ d/dx ∞ dx` / `x y z t θ 方程＝` |
| 变量 | `A B C D E F` / `x y z STO→ RCL Clr` |

| 输入 | 期望 |
|---|---|
| 任一页的任一键 | 标签不为空 |
| 任一页的 `allRows` | 功能行之后依次是 `( ) + − × ÷` 和 `← → ANS ⌫ AC =` |
| 从基础页连续左滑 4 次 | 依次是函数、微积分、变量、变量 |
| 从变量页连续右滑 4 次 | 依次是微积分、函数、基础、基础 |
| 在微积分页按 `方程＝` | 发出 `方程＝` |
| `sin` 和 `log` 的长按变体 | `sin⁻¹ sinh sinh⁻¹` 和 `ln logₐ log₂` |
