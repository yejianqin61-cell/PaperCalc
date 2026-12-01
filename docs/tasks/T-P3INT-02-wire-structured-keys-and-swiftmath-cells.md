# T-P3INT-02：接通 Phase 3 结构键转发并补齐 SwiftMath 新格子渲染与覆盖层几何解析

## 1. 任务位置

- **Phase 1 面向 main 跑通 Phase 3 键盘与结构化格子双端集成**，目标是 PR #11 面向 `main` 无冲突地同时承载五分页键盘与结构化格子并通过双端检查。
- **本任务推进 R-2 打通应用层结构键输入与新结构格子在 SwiftMath 及覆盖层的显示定位**：让应用键盘能触发全部 P3-01 结构键，并让 macOS/iOS 下的 `SnapshotToMathList` 与 `CellOverlay` 完整渲染和定位全部 11 种 `Cell` 槽位。
- **前置任务**：`合入最新主干与 PR #10 分支并消解重叠`。**等待本任务**：`启用 Phase 3 分支 macOS 流水线并新增键盘与结构化格子模拟器录屏 UI 测试`。

## 2. 开发者须知

**先读**
- `Sources/PaperCalcUI/Keyboard/KeyMap.swift` — 键面标签到编辑键映射及应用层输入放行判定。
- `Sources/PaperCalcUI/App/AbsorbAnimator.swift` — `CalculatorScreenModel` 按键分发与嵌套格子分数吸入检测。
- `Sources/PaperCalcUI/Editor/SnapshotToMathList.swift` — 公式树节点到 `MTMathList` 的转换规则。
- `Sources/PaperCalcUI/Editor/CellOverlay.swift` — `Cell` 槽位到 `MTMathListDisplay` 几何矩形与光标框的解析。
- `Tests/PaperCalcUITests/MathEditorViewTests.swift` — SwiftMath 转换与 `CellOverlayModel.resolve` 测试入口。

**已定**
- `tests-spec/input-order/SPEC.md` §1.1 与 §3：P3-01 结构编辑键为 `pow`、`sq`、`sqrt`、`nthroot`、`log_a`、`ln`、`integral`、`sum`、`derivative`、`abs`（及关系符 `=`）；`log` 无底数时显示 `ln`，`integral` 的 `dx` 由渲染层补齐且不存节点。
- `design/editor-visual-spec.md` §2 与 §6：空格子虚线框最小尺寸 24×24pt，光标格高亮，绝对值与括号幽灵右界使用 `ghost` 语义色。
- 不得修改 `MathEditorCore` 已定的公式树结构与光标移动规则。

**边界与接口**
- 修改 `KeyMap.swift`、`AbsorbAnimator.swift`、`SnapshotToMathList.swift`、`CellOverlay.swift` 及对应单测 `PrototypeWiringTests.swift`、`MathEditorViewTests.swift`。
- 测试入口：`CalculatorScreenModel.sendKey(_:)` 与 `CellOverlayModel.resolve(converted:snapshot:in:)`，不新增测试入口。

**运行**
- `swift test --scratch-path C:\Temp\papercalc-p3-int-build --filter PaperCalcUITests`
- `powershell -ExecutionPolicy Bypass -File scripts/test-linux.ps1`

**未知**
- SwiftMath 的 `MTInner` 要求至少一侧边界非 `nil`；无可见括号的子格子必须使用 `MTMathAtomFactory.boundary(forDelimiter: ".")` 空定界符包装。若某种结构在 SwiftMath 中无法生成独立 `MTMathListDisplay`，立即停止并汇报。

## 3. 工作步骤

1. 阅读第 2 节并用一句话复述本任务目标。
2. 在 `PrototypeWiringTests.swift` 先写失败单测：通过 `CalculatorScreenModel.sendKey` 依次触发 `xⁿ`、`x²`、`√`、`ⁿ√`、`logₐ`、`∫`、`Σ`、`d/dx`、`|x|`，断言生成对应 `FormulaNode` 与 `Cursor`。
3. 在 `KeyMap.swift` 与 `AbsorbAnimator.swift` 放行上述 P3-01 结构键与 `=`，并补齐 `AbsorbTransition.nodes(in:at:)` 对新结构槽位的递归遍历，使单测转绿。
4. 在 `SnapshotToMathList.swift` 用空定界 `MTInner` 包装 `power.base`、`log.argument` 及 `integral/sum/derivative` 的 `body`；区分 `ln` 与 `log` 算子名，为 `integral` 补渲染层 `\,dx`，将 `derivative` 渲染为 `\frac{d}{dx}` 加表达式子列表。
5. 在 `CellOverlay.swift` 补齐 `findCellDisplay` 对 `.base`、`.exponent`、`.index`、`.radicand`、`.lower`、`.upper`、`.body` 的穷尽解析，并在父列表按原子下标查找时跳过 `type != .regular` 的上下标显示，避免多原子上标范围遮蔽后续兄弟原子；对上下限同时为空的算子做中线防重叠夹紧。
6. 在 `MathEditorViewTests.swift` 补充幂、带次数根式、带底对数与自然对数、定积分、求和、导数及绝对值幽灵竖线的覆盖层几何断言，运行本机与 Linux 容器测试并按意图分步提交。

## 4. 验收用例

| 用例 | 输入 | 预期 | seam |
|---|---|---|---|
| 1 | `CalculatorScreenModel` 输入 `x`、`xⁿ`、`2`、`→`、`+`、`x`、`x²` | 公式树含 `power([x],[2]) + power([x],[2])`，光标在根格末尾 `position == 3` | `CalculatorScreenModel.sendKey` |
| 2 | `CalculatorScreenModel` 输入 `ⁿ√`、`←`、`3`、`→`、`8` 及 `logₐ`、`2`、`→`、`8` | 分别生成 `radical(index:[3], radicand:[8])` 与 `log(base:[2], argument:[8])` | `CalculatorScreenModel.sendKey` |
| 3 | `CalculatorScreenModel` 输入 `∫`、`Σ`、`d/dx`、`|x|`、`x`、`)` | 分别进入 `lower`、`lower`、`body` 槽位，且 `|x|` 按 `)` 后 `close == .real` | `CalculatorScreenModel.sendKey` |
| 4 | `CellOverlayModel.resolve` 解析含空指数 `power`、空次数 `radical`、空底数 `log` | `.exponent`、`.index`、`.base` 均解析出非零矩形且 `isEmpty == true`、位置符合数学排版 | `CellOverlayModel.resolve` |
| 5 | `CellOverlayModel.resolve` 解析 `integral`、`sum`、`derivative` 与幽灵 `abs` | `.lower`、`.upper`、`.body` 均解析出非重叠矩形（上限高于下限），`abs` 记录 1 个幽灵右界 | `CellOverlayModel.resolve` |
