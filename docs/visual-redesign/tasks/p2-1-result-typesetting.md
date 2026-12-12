# P2-1 结果字符串排版成公式

## 1. 这个任务在哪

- **阶段 2 新主屏**，目标是主屏上半部分装满内容、结果按公式排版。
- **本任务落地 R-3 结果区像成品** 的转换层：结果字符串转排版格式，公式转可读文字。
- **前置**：阶段 0 门禁。**等它的**：P2-2 结果卡片、P2-4 最近历史。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/App/AbsorbAnimator.swift` 的 `plainText(for:)` — 现有文字版为什么不能用（分母丢括号）。
- `Tests/PaperCalcUITests/CubicEquationWiringTests.swift` — 方程根的真实字符串长什么样。
- `Tests/PaperCalcUITests/SymbolicDerivativeWiringTests.swift` — 引擎输出的 `**`、`pi` 写法。
- `Sources/MathEditorCore` 里的 `FormulaNode` — 13 种节点。

**已定**

- 转不了就返回 `nil`，界面按普通文字显示；任何情况都不把排版源码给用户看。
- 两个类型都是纯 Swift，不引 SwiftUI；放 `Sources/PaperCalcUI/Display/`。
- 超过 200 个字符直接返回 `nil`。不改 `MathEditorCore`。

**边界与接缝**

- 接缝：`ResultTypesetter.latex(for: String) -> String?`
- 接缝：`FormulaReadableText.text(for: [FormulaNode]) -> String`

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.ResultTypesetterTests`

**会卡的地方**

- 期望值与实现对不上时，改实现，不改下表。下表本身自相矛盾时停下来报告。

## 3. 步骤

1. 读上面四处，用一句话复述任务。
2. 让门禁支持 `--filter`，单独提交。
3. 按下表写失败的测试。
4. 写转换器直到全绿。
5. 写可读文字的测试和实现。
6. 跑完整门禁，提交。

## 4. 测试用例

排版规则：乘号能省则省，右边是数字时写 `\times `；分数线两侧的外层括号去掉；只包着一个分数的括号去掉。

| 输入 | 期望 |
|---|---|
| `579` / `-9` | 原样 |
| `5/6` | `\frac{5}{6}` |
| `-3/4` | `-\frac{3}{4}` |
| `√2` | `\sqrt{2}` |
| `√(2/3)` | `\sqrt{\frac{2}{3}}` |
| `3√(-2)` | `\sqrt[3]{-2}` |
| `2π` / `π/2` | `2\pi` / `\frac{\pi}{2}` |
| `-3π/4` | `-\frac{3\pi}{4}` |
| `2×3` | `2\times 3` |
| `≈0.881373587` | `\approx 0.881373587` |
| `≈1.5e+30` | `\approx 1.5\times 10^{30}` |
| `≈-2e-7` | `\approx -2\times 10^{-7}` |
| `x = -3, 7` | `x=-3,\;7` |
| `x ≈ -1.5, 1.5` | `x\approx -1.5,\;1.5` |
| `x = -1/2*sqrt(2), 1/2*sqrt(2)` | `x=-\frac{1}{2}\sqrt{2},\;\frac{1}{2}\sqrt{2}` |
| `2**x*log(2)` | `2^{x}\ln\left(2\right)` |
| `x/sqrt(1 + x**2)` | `\frac{x}{\sqrt{1+x^{2}}}` |
| `180/(pi*(1 + x**2))` | `\frac{180}{\pi\left(1+x^{2}\right)}` |
| `1 - tanh(x)**2` | `1-\tanh\left(x\right)^{2}` |
| `(1/90)*x*pi*cos((1/180)*x**2*pi)` | `\frac{1}{90}x\pi\cos\left(\frac{1}{180}x^{2}\pi\right)` |
| 空串、`无实数解`、`计算超时`、`1+`、`(2`、201 个 `7` | `nil` |

可读文字：空槽写 `□`；单个数、单个字母、括号、绝对值、函数不加括号，其余作为分子、分母、底、指数时加括号。

| 公式 | 期望 |
|---|---|
| 123+456 | `123+456` |
| 分数 3 over x+1 | `3/(x+1)` |
| 分数 1/3 + 分数 1/6 | `1/3+1/6` |
| 分数 3 over 空 | `3/□` |
| 根号 2 / 根号 x+1 | `√2` / `√(x+1)` |
| 3 次根号 8 | `3√(8)` |
| x 的 2 次 / x 的 n+1 次 | `x^2` / `x^(n+1)` |
| sin 30、绝对值 x、log 底 2 的 8 | `sin(30)`、`\|x\|`、`log_2(8)` |
