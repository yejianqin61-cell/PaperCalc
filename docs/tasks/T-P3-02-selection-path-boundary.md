# T-P3-02：修正显式选区路径与失效状态

## 1. 任务位置

- Phase 1「删除、包裹和导航在核心模型中可重放」；目标是核心编辑器按 SPEC 执行选区结构化。
- 本任务完成 R-5「指定格子选区按其路径消费且无效选区不残留」。
- 开始前 P3-02 核心已提交；P3-03 仍等待本任务和 PR #12 合并。

## 2. 开发者须知

**先读**
- `tests-spec/input-order/SPEC.md` — selection.path 与半开范围语义。
- `docs/tasks/m1-p3-02-delete-wrap-exit.md` — 原任务的包裹契约及停止条件。
- `Sources/MathEditorCore/MathEditor.swift` — select、selectedNodes 和结构输入的共享路径。
- `Tests/MathEditorCoreTests/MathEditorCoreTests.swift` — 行为测试入口。

**已定**
- 选区范围为 `[start,end)` 原子下标，路径可指向任意有效嵌套格子（SPEC §5）。
- 结构键包裹选区规则仅适用于 fraction、pow、sqrt、括号（原任务书 SPEC §5）。
- 不修改 SPEC fixture 的 expected。

**边界与 seam**
- 从 `select(range:in:)` 设置选择，再通过 `input(_:)` 验证用户可见树结果；修复共用选区入口。
- 不改 UI、fixture 或其它编辑行为。

**运行**
- `swift test --filter MathEditorCoreTests`
- `swift build`

**未知**
- 如果 SPEC 对成功 select 后光标位置另有冲突，停止并报告；无效 path/range 必须返回 false 且不能保留旧选择。

## 3. 工作流

1. 阅读本任务并复述为：选择指定嵌套格子后结构键包裹该格选区，失败选择清空旧状态。
2. 添加红测：从非当前光标嵌套格子选择范围，输入 fraction 并断言目标格树及光标。
3. 添加红测：成功选择后提交无效范围，再输入 fraction，断言旧选区未被消费且树仍符合字面预期。
4. 运行 `swift test --filter MathEditorCoreTests`，保存两例失败证据。
5. 修复最小共享状态根因，逐例运行至通过。
6. 运行 `swift test --filter MathEditorCoreTests` 和 `swift build`，提交实现。

## 4. 测试用例

| 用例 | 输入 | 预期 | seam |
|---|---|---|---|
| 1 | 根含 fraction 分子 `[x, y]`；光标位于分母；对分子 `[0,1)` select 后输入 fraction | 分子格变为 fraction(`x`, 空)，原 `y` 保留在分子格同级；新光标位于新分数分母 | `select(range:in:)` + `input(_:)` |
| 2 | 对同一嵌套分子成功选择 `[0,1)`，再选择越界 `[0,3)`，输入 fraction | 无效选择返回 false；原嵌套分子保持 `[x,y]`，新 fraction 插入当前光标所在分母格，不包裹旧选区 | `select(range:in:)` + `input(_:)` |
