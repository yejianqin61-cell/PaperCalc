# Task F2 — MathEditorView 渲染：公式树 → 排版 + 虚线格 + 光标

## 1. 所在阶段

- **Phase 1 编辑器原型**，目标：看到 3/(x+1) 正确排版，光标在虚线格子里移动。
- **本任务推进 R-1 结构化编辑器（界面侧）**：把 `EditorSnapshot` 画出来。
- **前置**：F3 的 fork 几何 API。**后续等它**：F4 串联。

## 2. 开发者须知

**先读**
- `design/editor-visual-spec.md` — 五种格子状态、光标、颜色表、150ms 动画。
- `docs/swiftmath-feasibility.md` — 为什么要 fork、`rect(in:)` 给什么。
- `Sources/MathEditorCore/MathEditor.swift` — `EditorSnapshot`、`FormulaNode`、`Cursor` 的真实定义。
- `docs/ir-draft.md` — 光标 = 路径 + 位置。

**已定**
- 界面只读 `EditorSnapshot`，**不判断**吸谁、跳不跳出（团队分工）。
- 用 SwiftMath（fork）绘制；虚线框和光标用 SwiftUI `Canvas` 叠在上面（`editor-visual-spec.md` §2）。
- 颜色只用命名色，不写 `#RRGGBB`（`editor-visual-spec.md` §5）。
- 空格子占位字形透明，虚线框自己画。

**边界**
- 只动 `Sources/PaperCalcUI/Editor/`。动画放 F4，这里先做静态画面。
- 不做点选定位（Phase 3）。

**运行**（macOS / CI）
- `swift build --target PaperCalcUI`
- `xcodebuild test -scheme PaperCalcUI -destination 'platform=iOS Simulator,name=iPhone 16'`

**未知**
- `Cursor.path` 只有 `[Cell]`，同层多个分数分不清。**停下并升级**给 Backend，不要自己约定下标。
- 显示块与格子的映射靠 `range` 不通。**停下并升级**，不要改用屏幕截图猜位置。

## 3. 工作步骤

1. 读第 2 部分，用一句话复述任务。→ 一行复述。
2. 写红灯测试 1–3。→ 测试失败。
3. 写 `SnapshotToMathList`：`FormulaNode` → `MTMathList`；`.empty` → 透明占位原子。→ 测试 1 绿。
4. 写 `MathEditorView`（`UIViewRepresentable` 包 `MTMathUILabel`）。→ 能画出 `3/(x+1)`。
5. 写 `CellOverlay`：按 `rect(in:)` 给每个空格画虚线框，给光标格画高亮。→ 测试 2、3 绿。
6. 光标竖线画在光标格内、闪烁周期 1s。→ 预览截图 3 张：空、`3▏`、`3/▢` 光标在分母。
7. 跑第 2 部分命令，提交。→ 一个 commit。

## 4. 测试用例

| 用例 | 输入 | 期望 | 接缝 |
|---|---|---|---|
| 1 | `fraction([3],[x,+,1])` | 转出的 LaTeX 等价于 `\frac{3}{x+1}` | `SnapshotToMathList` |
| 2 | 空分母，光标在分母 | 分母矩形在分子矩形正下方，且被标为"空格子 + 光标格" | `CellOverlay.cells` |
| 3 | 同上 | 分子无虚线框（非空格子无框，spec §2） | `CellOverlay.cells` |
