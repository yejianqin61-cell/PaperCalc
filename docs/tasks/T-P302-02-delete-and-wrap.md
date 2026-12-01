# T-P302-02：实现结构删除与选区包裹

## 1. 位置
- **Phase 1 删除、包裹和导航在核心模型中可重放**：核心编辑器遵守 SPEC。
- 本任务实现 backspace 结构规则和四种选区包裹。
- 开始前：T-P302-01 fixture 用例能失败；后续 UI 交互可使用模型行为。

## 2. 开发者需要知道

**先读**
- `tests-spec/input-order/SPEC.md` — §4.5 与 §5 selection。
- `docs/tasks/m1-p3-02-delete-wrap-exit.md` — 原始验收范围。
- `Sources/MathEditorCore/MathEditor.swift` — 当前节点编辑与替换。

**已定**：空分母还原分子；空 function、power、radical、paren、abs 按 SPEC 删除；结构包裹仅 fraction、pow、sqrt、括号。
**边界与 seam**：仅核心模型与 fixture replay；不实现 undo、点击或 UI。
**运行**：`swift test --filter MathEditorCoreTests`；`swift build`。
**未知**：derived 行为若与独立 fixture 冲突，停止并升级，不改 expected。

## 3. 工作步骤

1. 重述范围并对照 SPEC，产出确认。
2. 按用例加入失败测试，产出删除与包裹红测。
3. 实现 backspace 与选区包裹，产出通过测试的核心行为。

## 4. 用例

| 用例 | 输入 | 预期 | Seam |
|---|---|---|---|
| 空结构删除 | IO-064–069 | 指定结构拆除，树和光标匹配 fixture | `input(_:)` replay |
| 普通删除 | IO-066、070–071 | 只删前原子，非空结构保留 | `input(_:)` replay |
| 选区包裹 | IO-050–054 | fraction/pow/sqrt/paren 包住 `[start,end)` | `input(_:)` replay |
