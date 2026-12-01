# T-P305-01：打通核心光标直达入口与覆盖层二维坐标命中映射

## 1. 任务位置

- **Phase 1 点选公式定位与键盘触控板拖动闭环**，目标是点击公式任意位置或长按键盘拖动即可定位光标且不污染其他状态。
- **本任务推进 R-1 点击公式任意位置定位光标、R-2 分数等结构边界左右键按书写顺序跨格移动**，并提供 R-4 结束拖动退出触控板模式且不污染按键分页与撤销栈所需的不入栈光标更新入口。
- **开始前**：无前置子任务。**等待本任务**：`T-P305-02` 触控板拖动映射与 `T-P305-03` 界面手势接线。

## 2. 开发者须知

**先读**

- `Sources/MathEditorCore/MathEditor.swift` — 光标路径校验、选区清理、左右跨格移动与撤销栈边界在哪。
- `Sources/PaperCalcUI/Editor/CellOverlay.swift` — 现有子格矩形解析与光标横坐标计算如何对齐排版树。
- `Sources/PaperCalcUI/Editor/SnapshotToMathList.swift` — 公式树节点下标与排版原子区间如何一一对应。
- `Tests/PaperCalcUITests/MathEditorViewTests.swift` — 现有编辑框排版与覆盖层断言如何构造测试标签。

**已定**

- 光标插入位仅取目标格内原子边界 `0...items.count`，幽灵右括号不占独立光标位（`SPEC.md` §2、`design/editor-visual-spec.md` §3）。
- 嵌套结构命中时取最内层子格，空格子最小热区不少于 24×24pt（`design/editor-visual-spec.md` §2、§6）。
- 光标移动与点选不写入 `undoHistory` 或清空 `redoHistory`（`docs/tasks/m1-p3-05-cursor-interaction.md` §2）。
- 分数与各结构格的左右跨格移动直接复用核心编辑器既有规则，不修改既有根格方向键语义（`PrototypeWiringTests.swift:142`）。

**边界与接缝**

- 涉及 `Sources/MathEditorCore/MathEditor.swift`、`Sources/PaperCalcUI/Editor/CellOverlay.swift`、`Sources/PaperCalcUI/App/AbsorbAnimator.swift`。
- 测试接缝：复用既有 `MathEditorCoreTests` 与 `MathEditorViewTests`，不新增测试 target。

**运行**

- `./scripts/test-linux.ps1`
- `swift build`

**未知**

- 相邻变量（如 `xy`）在排版层合并为单行且数学斜体占双 UTF-16 单元；若字符偏移无法映射到非递减横坐标，停止并上报。

## 3. 工作步骤

1. 阅读第 2 部分并用一句话复述本任务范围。
2. 在 `MathEditorCoreTests` 先写失败测试：校验路径与越界拦截的 `moveCursor(to:)`、点选定位不改动 undo/redo 栈、定位至分子后按左右键跨分数边界移动。
3. 在 `MathEditor` 实现 `moveCursor(to:)` 与无历史副作用的 `cursorByStepping(from:delta:)`，跑通核心测试。
4. 在 `MathEditorViewTests` 写失败测试：点击线性式中间位置、点击分数分子与分母内部、点击空根次格。
5. 在 `CellOverlayModel` 实现 `hitTestCursor(at:converted:snapshot:in:)` 并在 `CalculatorScreenModel` 暴露 `moveCursor(to:)` 与 `tapFormula(at:in:)`。
6. 运行 `./scripts/test-linux.ps1` 与 `swift build`，确认编译与核心单测全绿后提交。

## 4. 测试用例

| 用例 | 输入 | 预期 | 接缝 |
|---|---|---|---|
| 1 | 表达式 `1+2+3`（初始光标在末尾 5），点击第 1 个 `+` 与 `2` 之间中点 | 返回 `Cursor(path: [], position: 2)` | `MathEditorViewTests` |
| 2 | 表达式 `3/(x+1)`（初始光标在根末尾 1），分别点击分子中心与分母 `x`、`+` 之间 | 分别落在 `[0:numerator]` 与 `[0:denominator]@1` | `MathEditorViewTests` |
| 3 | 表达式 `ⁿ√8`（次数格为空），点击空次数格中心 | 返回 `Cursor(path: [0:index], position: 0)` | `MathEditorViewTests` |
| 4 | 光标直达 `3/(x+1)` 的 `[0:numerator]@1`，依次输入 `right`、`left`、`right` | 依次变为 `[0:denominator]@0`、`[0:numerator]@1`、`[0:denominator]@0` | `MathEditorCoreTests` |
| 5 | 输入 `3` 后调用 `moveCursor(to: []@0)`，再执行 `undo` | `moveCursor` 成功且一次 `undo` 直接回到空表达式（未新增撤销步），越界光标返回 `false` | `MathEditorCoreTests` |
