# T-BE-02 左光标移动

## 1. 所在阶段

- Phase 1 编辑器原型：光标按书写顺序遍历格子。
- 本任务实现根格与分数格边界的向左移动。
- 前置：MathEditorCore 树操作；后续：向右移动。

## 2. 开发者须知

**先读**
- `Sources/MathEditorCore/MathEditor.swift` — 光标路径与格子访问。
- `Tests/MathEditorCoreTests/MathEditorCoreTests.swift` — fixture 重放方式。
- `tests-spec/input-order/cases.json` — IO-072、IO-073、IO-074、IO-075 期望。
- `tests-spec/input-order/SPEC.md` — 2 和 4.6 定义 cursor 与书写顺序。

**已定**
- 根格开头继续左移时光标停在位置 0，依据 SPEC §4.6。
- 左移跨越分数边界按 IO-072、IO-073 fixture 的期望执行。
- 不做删除、选区、嵌套多层路径或撤销。

**边界**
- 接缝是 `MathEditor.input(_:)` 的 `left` 操作。
- 只处理单层分数和根格，保留公式节点与 fixture 不变。

**运行**
- `./scripts/test-linux.ps1`
- `python -I tests-spec/input-order/report_executable_subset.py`

**未知**
- 若分数边界规则与 IO-072/073 冲突，请报告具体 fixture 并停止该行为。

## 3. 工作步骤

1. 阅读本节，并用一句话复述任务范围。
2. 为 IO-074 写失败测试，验证根格左边界夹紧。
3. 实现根格内向左移动并运行 IO-074。
4. 加入 IO-072、IO-073，按 fixture 通过分数边界移动。
5. 运行 Docker 全量构建、测试和可执行用例报告。
6. 提交 `feat(core): move cursor left across cells`。

## 4. 验收用例

| 用例 | 输入 | 预期 | 接缝 |
|---|---|---|---|
| IO-074 | `1 left` | 根格 cursor position 为 0 | `input(_:)` |
| IO-072 | `3 fraction x left left` | 光标到分子末尾 | `input(_:)` |
| IO-073 | `3 fraction left left` | 光标回到根格分数之前 | `input(_:)` |
| IO-075 | `1 + 2 left left` | 光标从末尾左移两位 | `input(_:)` |
