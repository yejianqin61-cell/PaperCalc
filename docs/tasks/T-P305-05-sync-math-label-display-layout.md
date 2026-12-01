# T-P305-05：同步数学排版视图陈旧显示树缓存并守卫结构空槽点选

## 1. 任务位置

- **Phase 3 同步排版视图缓存并打通结构空槽命中回归**，目标是让复用或实时编辑的数学视图始终按当前公式解析子格并稳定命中空槽。
- **本任务推进 R-6 同步排版视图缓存以解析结构空槽**，同时加固 R-1 点击公式任意位置定位光标 与 R-2 分数等结构边界左右键按书写顺序跨格移动。
- **开始前**：Phase 2 已提交（`9101f8e`），CI Run `#46628959817` 在 `MathEditorViewTests.swift:329` 因复用 `MTMathUILabel` 后 `rootOverlay.cell(at: idxPath)` 为 `nil` 失败。**等待本任务**：`easy-summary` 更新与 PR #14 云端复核。

## 2. 开发者须知

**先读**

- `.build/checkouts/SwiftMath/Sources/SwiftMath/MathRender/MTMathUILabel.swift` — `mathList` setter 仅置 `setNeedsLayout()` 而不清空 `_displayList`，仅 `preferredMaxLayoutWidth` setter 会置 `_displayList = nil`。
- `.build/checkouts/SwiftMath/Sources/SwiftMath/MathRender/MTDisplay+Geometry.swift` — `ensureDisplayLayout()` 仅在 `displayList == nil` 时才调用 `_layoutSubviews()`。
- `Sources/PaperCalcUI/Editor/CellOverlay.swift` — `resolve`、`atomSliceRect`、`hitTestCursor`、`tapFormula` 与 `handleTrackpad` 共享 `label.displayList` 的所有入口。
- `Sources/PaperCalcUI/Editor/MathEditorView.swift` — `MathUILabelRepresentable` 在 UIKit 与 AppKit 更新 `label.mathList` 时的排版同步路径。
- `Tests/PaperCalcUITests/MathEditorViewTests.swift` — `:326` 与 `:436` 复用同一 `MTMathUILabel` 切换公式及结构空槽命中用例。

**已定**

- 核心输入路由与转换无误：`["ⁿ√", "8"]` 生成 `.radical(index: [], radicand: [.number("8")])`（`MathEditor.swift:295`），`SnapshotToMathList.swift:176-179` 为空 `index` 生成占位符 `degree` 并注册 `[0:index]`。
- 根因在共享排版同步层：更新 `MTMathUILabel.mathList` 后旧 `_displayList` 未失效，导致 `ensureDisplayLayout()` 跳过重排并继续读取上一公式的 `MTFractionDisplay`。
- 必须在 `CellOverlayModel` 单一共享入口按 `(mathList, displayList, bounds.size, fontSize, contentInsets, preferredMaxLayoutWidth, labelMode, textAlignment)` 与 AppKit `needsLayout` 同步排版；已同步时走快速路径，避免 `atomSliceRect` 冲掉 `applyDisplayColors` 的占位符透明色。
- 严禁用可选解包静默兜底或削弱断言；测试中使用 `try XCTUnwrap` 保持严格非空断言并输出清晰诊断。

**边界与接缝**

- 仅修改 `Sources/PaperCalcUI/Editor/{CellOverlay,MathEditorView}.swift` 与 `Tests/PaperCalcUITests/{PrototypeWiringTests,MathEditorViewTests}.swift`，不改动 `SwiftMath` 外部包、`MathEditorCore` 或主工作树。
- 测试接缝：复用既有 `PrototypeWiringTests` 与 `MathEditorViewTests`，不新增公开 API 接缝。

**运行**

- `swift test --scratch-path C:\Temp\papercalc-p305-build`
- `powershell -ExecutionPolicy Bypass -File scripts/test-linux.ps1`
- `python -I tests-spec/input-order/validate_input_order_cases.py`

**未知**

- Windows 与 Linux 不编译 `#if canImport(UIKit) || canImport(AppKit)` 分支；双平台 `UIKit`/`AppKit` 符号与 Swift 6 `@MainActor` 隔离须逐行核对，并由远端 macOS 步骤 6 与模拟器步骤 8/10–12 实跑确认。

## 3. 工作步骤

1. 阅读第 2 部分并用一句话复述本任务：在 `CellOverlayModel` 共享入口同步 `MTMathUILabel` 陈旧 `_displayList` 缓存，修复复用视图与实时更新时根号空索引格等结构子格解析为空的问题，并用回归测试守卫。
2. 在 `PrototypeWiringTests` 新增 `ⁿ√` 空索引格路由、点选光标直达与撤销栈不污染测试；在 `MathEditorViewTests` 新增复用同一 `MTMathUILabel` 连续切换分数/空根号/对数底/空乘方及未手动刷 `mathList` 直接 `tapFormula` 的回归测试，提交测试。
3. 在 `CellOverlay.swift` 新增 `@MainActor internal static func synchronizeDisplayLayout(in:for:)`（使用 `@MainActor` 弱键 `NSMapTable` 记录同步签名，失配时重赋 `preferredMaxLayoutWidth` 触发 `_displayList = nil` 后执行平台布局与 `ensureDisplayLayout()`），并在 `resolve` 与 `atomSliceRect` 入口调用。
4. 在 `MathEditorView.swift` 的 `updateUIView` 与 `updateNSView` 统一调用 `CellOverlayModel.synchronizeDisplayLayout(in: label, for: converted.mathList)`，消除 AppKit 二次编辑陈旧显示树隐患。
5. 运行 Windows `swift test`、Linux 容器测试、Python 参考用例校验与 `git diff --check`，通过后独立提交修复并转入 `easy-summary`。

## 4. 测试用例

| 用例 | 输入 | 预期 | 接缝 |
|---|---|---|---|
| 1 | `CalculatorScreenModel` 依次输入 `ⁿ√`、`8`，再 `moveCursor(to: [0:index]@0)` 输入 `3` 后 `undo()` | 初态为 `.radical(index: [], radicand: [8])` 且光标在 `[0:radicand]@1`；移入空根次格不占撤销栈，输 `3` 后 `undo` 恢复空根次格 | `PrototypeWiringTests` |
| 2 | 同一 `MTMathUILabel` 先排 `3/(x+1)`，再切 `ⁿ√8`（`testP305Case1And2` 原崩溃路径） | `rootOverlay.cell(at: [0:index])` 非空（`isEmpty == true`、`rect.width >= 24`），点击中心落位 `[0:index]@0` | `MathEditorViewTests` |
| 3 | 同一 `MTMathUILabel` 连续切换 `3/(x+1)` → `ⁿ√`（双空槽）→ `logₐ(_,8)` → `xⁿ`（双空槽） | 每次切换 `displayList` 实例均更新，所有空槽（`index`/`radicand`/`base`/`exponent`）非空且点击落入各自槽位 `@0` | `MathEditorViewTests` |
| 4 | `label` 仍停留在 `3/(x+1)` 时，模型执行 `AC`、`ⁿ√`、`8` 后未手写赋 `label.mathList` 直接调用 `tapFormula` | `tapFormula` 自动同步 `label` 显示树并准确命中 `[0:index]@0` | `MathEditorViewTests` |
| 5 | 同一 `ConvertedFormula` 完成 `resolve` 后继续调用 `atomSliceRect` | 命中同步快速路径，`displayList` 对象标识不变，`degree` 空槽占位符 `localTextColor` 保持透明不被重置 | `MathEditorViewTests` |
