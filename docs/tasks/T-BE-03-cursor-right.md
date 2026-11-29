# T-BE-03 右光标移动

## 1. 所在阶段

- Phase 1 编辑器原型：光标按书写顺序遍历格子。
- 本任务实现根格右边界夹紧及分数格向外移动。
- 前置：MathEditorCore 树操作；后续：Phase 1 前端光标呈现。

## 2. 开发者须知

**先读**
- `Sources/MathEditorCore/MathEditor.swift` — 光标路径与格子访问。
- `Tests/MathEditorCoreTests/MathEditorCoreTests.swift` — fixture 重放方式。
- `tests-spec/input-order/cases.json` — IO-007 与 IO-076 独立期望。
- `tests-spec/input-order/SPEC.md` — 2 和 4.6 定义 cursor 与书写顺序。

**已定**
- 根格末尾继续右移时光标停在 len，依据 SPEC §4.6。
- 分母末尾向右回到父格分数原子之后，依据 IO-007 和 IO-076。
- 不做删除、选区、嵌套多层路径或撤销。

**边界**
- 接缝是 `MathEditor.input(_:)` 的 `right` 操作。
- 只处理单层分数和根格，保留公式节点与 fixture 不变。

**运行**
- `./scripts/test-linux.ps1`
- `python -I tests-spec/input-order/report_executable_subset.py`

**未知**
- 若分数边界规则与 IO-076 冲突，请报告具体 fixture 并停止该行为。

## 3. 工作步骤

1. 阅读本节，并用一句话复述任务范围。
2. 为 IO-076 写失败测试，验证分母末尾向右退出。
3. 实现右移跨出分数格，并运行 IO-076。
4. 加入根格末尾夹紧用例，验证光标不越界。
5. 运行 Docker 全量构建、测试和可执行用例报告。
6. 提交 `feat(core): move cursor right across cells`。

## 4. 验收用例

| 用例 | 输入 | 预期 | 接缝 |
|---|---|---|---|
| IO-007 | `3 fraction x right` | 根格光标在分数之后 | `input(_:)` |
| IO-076 | `3 fraction 2 right right` | 根格光标在分数之后并夹紧 | `input(_:)` |
