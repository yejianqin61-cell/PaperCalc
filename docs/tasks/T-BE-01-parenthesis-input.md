# T-BE-01 圆括号结构输入

## 1. 所在阶段

- Phase 1 编辑器原型：输入后得到可检查的公式树。
- 本任务实现 `(` 的幽灵括号结构及 `)` 覆盖。
- 前置：MathEditorCore 和 IO-041 至 IO-045；后续：左右光标键。

## 2. 开发者须知

**先读**
- `Sources/MathEditorCore/MathEditor.swift` — 节点与插入路径。
- `Tests/MathEditorCoreTests/MathEditorCoreTests.swift` — fixture 重放及节点解析。
- `tests-spec/input-order/cases.json` — IO-041 至 IO-045 的独立期望。
- `tests-spec/input-order/SPEC.md` — 4.3 定义幽灵括号行为。

**已定**
- `(` 建立空内容与 ghost 关闭态，`)` 匹配最近祖先；依据 PRD §5.1。
- 用例文件不可改；SPEC §9 将圆括号列为尚未实现按键。
- 不加选区包裹、结构化删除、undo/redo 或计算。

**边界**
- 接缝是 `MathEditor.input(_:)` 与公式树序列化。
- 只扩展圆括号节点和所需 Cell 槽位，不做 abs 或其他结构键。

**运行**
- `./scripts/test-linux.ps1`
- `python -I tests-spec/input-order/report_executable_subset.py`

**未知**
- 若现有 IR 无法表达括号，请停止并汇报，不更改用例期望。

## 3. 工作步骤

1. 阅读本节，并用一句话复述任务范围。
2. 为 IO-042 写失败测试，验证空括号和内容光标。
3. 实现括号节点及 `content` 子格，再运行该测试。
4. 重放 IO-043、IO-044、IO-045，逐条修复输入行为。
5. 运行 Docker 全量构建、测试和可执行用例报告。
6. 提交 `feat(core): support parenthesis input`。

## 4. 验收用例

| 用例 | 输入 | 预期 | 接缝 |
|---|---|---|---|
| IO-042 | `(` | 空内容，ghost 右括号，光标在内容 0 | `input(_:)` |
| IO-043 | `( 2 + 3` | 内容含 2、+、3；关闭态仍为 ghost | `input(_:)` |
| IO-044 | `( 2 + 3 )` | 同一括号变 real，光标回括号之后 | `input(_:)` |
| IO-045 | `( )` | 空括号变 real，光标回根格 | `input(_:)` |
