# M1 P3-02：结构删除、选区包裹与格子跳转

## 1. 任务位置

- Phase 3 编辑器全部输入规则：PRD §5.1 每条输入都能在 App 演示，模型单测覆盖率 ≥90%。
- 本任务实现删除、结构键包裹选区及格子内移动/退出。
- 开始前：P3-01 的结构和光标模型已提交；后续 P3-03、P3-06 等待此任务。

## 2. 开发者须知

**先读**
- `tests-spec/input-order/SPEC.md` — 选区、结构删除与左右移动契约。
- `Sources/MathEditorCore/MathEditor.swift` — 当前输入、左右移动及 cell 替换。
- `Tests/MathEditorCoreTests/MathEditorCoreTests.swift` — 核心测试 seam。
- `C:\Users\USER\Desktop\科学计算器项目\01-PRD-产品需求.md` — §5.1 的删除、选区包裹规则。

**已定**
- SPEC §4.5：空分母拆分数还原分子；空函数、幂、根号、括号、绝对值的空格删除规则。
- SPEC §4.1：selection 为 `[start,end)` 原子范围；包裹规则仅用于 fraction、pow、sqrt、括号。
- SPEC §4.4：`operatorAutoExit` 默认 false；方向键按书写顺序跨格移动。

**边界与接口**
- 当前 main 的 `MathEditor.input(_:)` 尚不支持 backspace、selection 或设置字段；实现按 SPEC §3–4 的 fixture 注入 selection/settings。触控点击留给 P3-05。
- 不实现撤销历史或键盘 UI；需 P3-01 结构模型。

**运行**
- `swift test --filter MathEditorCoreTests`
- `swift build`

**未知**
- SPEC §5.4 标记的 derived 删除规则须按其 stop/escalate 要求处理；不得自行改变 expected。
- 若 scope 超出 SPEC §4.5/§4.6，停止并反馈，不自行发明规则。

## 3. 工作步骤

1. 阅读本节并用一句话复述范围。
2. 对照 P3-01 核实可用节点和光标 seam。
3. 分别添加空分母拆分、空函数删除、选区包裹和格子跳转失败用例。
4. 按 SPEC 行为逐例实现。
5. 运行指定测试和构建。
6. 记录未定义边界；触发停止条件则先汇报，否则提交。

## 4. 验收用例

| 用例 | 输入 | 预期 | seam |
|---|---|---|---|
| 1 | 空分母按删除 | 分数拆除，分子回原位置 | `input(_:)` |
| 2 | 空函数参数按删除 | 整个函数被删除 | `input(_:)` |
| 3 | 选中 root 中 `[x, +, 3]` 的 `[2,3)` 后按 `fraction` | `3` 成为分子，父格余 `[x,+]` | SPEC selection replay |
| 4 | 指数格输入 `2+1` | 光标留在指数格内 | `input(_:)` |
| 5 | 指数格按 → | 光标移到结构右侧 | `input(_:)` |
