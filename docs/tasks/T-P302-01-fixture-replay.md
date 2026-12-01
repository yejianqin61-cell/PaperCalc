# T-P302-01：接入删除与选区 fixture 行为测试

## 1. 位置
- **Phase 1 删除、包裹和导航在核心模型中可重放**：核心输入行为对照 JSON fixture。
- 本任务扩展同一测试 seam，重放 selection 与 settings。
- 开始前：P3-01 节点模型和现有 fixture replay 已存在；后续编辑器修复依赖这些测试。

## 2. 开发者需要知道

**先读**
- `tests-spec/input-order/SPEC.md` — selection、删除与光标契约。
- `tests-spec/input-order/cases.json` — 独立 expected。
- `Tests/MathEditorCoreTests/MathEditorCoreTests.swift` — fixture replay seam。

**已定**：选择范围为 `[start,end)`；不得更改 fixture expected。
**边界与 seam**：使用现有 `MathEditor.input(_:)` fixture replay；触控 UI 不在范围内。
**运行**：`swift test --filter MathEditorCoreTests`；`swift build`。
**未知**：若 fixture 与 SPEC 冲突，停止并报告 case ID，不自行改值。

## 3. 工作步骤

1. 重述本任务并核对 seam，产出简短确认。
2. 增加 replay selection/settings 的行为测试，产出失败用例。
3. 扩充编辑器公开状态和最小选择操作，产出可驱动测试的模型。

## 4. 用例

| 用例 | 输入 | 预期 | Seam |
|---|---|---|---|
| selection replay | IO-050–054 | fixture 树和光标逐项一致 | `input(_:)` replay |
| settings replay | IO-062–063 | true 设置在运算符后退出当前格 | `input(_:)` replay |
