# Task F5 — 前端兼容括号节点与左右光标键

## 1. 所在阶段

- **Phase 1 编辑器原型**，目标：合入后端括号与光标分支后，前后端在同一棵公式树上全绿编译并保持界面语义一致。
- **本任务推进 R-1 结构化编辑器与 R-3 分页键盘**：补齐 `FormulaNode.paren`、`Cell.content` 渲染/吸入处理及 `(`、`←`、`→` 键映射。
- **前置**：后端 T-BE-01 至 T-BE-04 合入本分支。**后续等它**：PR #3 复核与主分支集成。

## 2. 开发者须知

**先读**
- `Sources/MathEditorCore/MathEditor.swift` — `FormulaNode.paren`、`Cell.content` 及 `left`/`right`/`(` 输入入口。
- `Sources/PaperCalcUI/App/AbsorbAnimator.swift` — 吸入检测路径遍历与飞入文本提取。
- `Sources/PaperCalcUI/Editor/SnapshotToMathList.swift` — 公式树转 `MTMathList` 与幽灵右括号记录。
- `Sources/PaperCalcUI/Editor/CellOverlay.swift` — `Cell` 槽位到 `MTMathListDisplay` 的几何解析。
- `Sources/PaperCalcUI/Keyboard/KeyMap.swift` — 界面按键到核心已支持键的白名单。

**已定**
- 界面层不重写括号匹配或光标跳转规则，全部交由 `MathEditorCore`（PRD §5.1、团队分工）。
- `close: .ghost` 的右括号使用语义色 `ghost` 置灰，`close: .real` 使用 `ink`（`editor-visual-spec.md` §3）。
- 测试用例期望不可修改；不触发额外云端 macOS 构建。

**边界**
- 只修改 `Sources/PaperCalcUI/` 下的 `AbsorbAnimator.swift`、`SnapshotToMathList.swift`、`CellOverlay.swift`、`KeyMap.swift` 及对应 `PaperCalcUITests`。
- 不改动 `MathEditorCore` 或 `tests-spec/` 固定用例。

**运行**
- `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/test-linux.ps1`
- `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/report-input-order-cases.ps1`

**未知**
- 若合并后 27 条可执行用例出现任何回放不一致，立即停止并原样报告，不改期望值。

## 3. 工作步骤

1. 读第 2 部分，用一句话复述任务。
2. 在 `PrototypeWiringTests` 与 `MathEditorViewTests` 增加括号输入、括号整体/内部吸入、左右光标键红灯测试并提交。
3. 在 `AbsorbAnimator`、`SnapshotToMathList`、`CellOverlay`、`KeyMap` 补齐 `.paren`、`.content` 与按键放行。
4. 在 Docker 中跑通全量单测与 `report-input-order-cases.ps1`（核实 27/27 通过）并提交。
5. 更新 `docs/summary/2026-11-30-frontend-ios-prototype.md`，推送分支并核实 PR #3 Linux CI 全绿。

## 4. 测试用例

| 用例 | 输入 | 期望 | 接缝 |
|---|---|---|---|
| 1 | 依次按 `(`、`2`、`+`、`3`、`)` | 表达式为 `paren([2, +, 3], close: .real)`，光标在根格位置 1 | `CalculatorScreenModel` |
| 2 | 在用例 1 后按 `▭/▭` | 整组括号被吸进分子，飞入文本为 `"(2+3)"`，光标进分母 | `AbsorbTransition.detect` |
| 3 | 依次按 `(`、`2`、`+`、`3`、`▭/▭` | 括号内部识别出 `3` 被吸入分子，父路径为 `[0:.content]` | `AbsorbTransition.detect` |
| 4 | 依次按 `3`、`▭/▭`、`x`、`→` | 光标从分母跳回根格位置 1 | `CalculatorScreenModel` |
| 5 | 渲染空幽灵括号 `paren([], close: .ghost)` | 内容格标记为 `isEmpty && isActive`，幽灵括号记录数为 1 | `SnapshotToMathList` / `CellOverlayModel` |
