# M1 P3-06：补充输入顺序用例与回归

## 1. 任务位置

- Phase 3 编辑器全部输入规则：PRD §5.1 每条输入都能在 App 演示，模型单测覆盖率 ≥90%。
- 本任务维护独立 fixtures，覆盖 P3-01/02 已实现的输入树与光标。
- 开始前：P3-01、P3-02 接口和行为已提交；最终批次验收依赖本任务。

## 2. 开发者须知

**先读**
- `tests-spec/input-order/SPEC.md` — fixture schema、所有输入规则和已知差距。
- `tests-spec/input-order/cases.json` — 当前全量案例。
- `tests-spec/input-order/executable-subset.json` — 当前可执行子集。
- `tests-spec/input-order/validate_input_order_cases.py` — fixture 校验命令入口。
- `Tests/MathEditorCoreTests/MathEditorCoreTests.swift` — fixtures 的 Swift 重放入口。

**已定**
- PRD §5.1 是期望顺序的独立来源；expected tree/cursor 必须手写为规格值，不能读取实现生成。
- 每个可执行 case 都须通过 `MathEditor.input(_:)` 重放，并比较完整树和光标。
- `coverage.md` 记录 81 个规则案例覆盖 PRD，`executable-subset.json` 当前 27 可回放、54 被能力缺口阻塞；fixture schema 已支持新增节点，但 Swift 模型尚未支持。仓库无覆盖率收集命令，90% 指标当前不可验。

**边界与接口**
- 仅扩展输入顺序 fixtures、校验和回归测试；不实现新编辑行为。
- 验收入口为 `MathEditorCoreTests` 和现有 Python validator。

**运行**
- `python tests-spec/input-order/validate_input_order_cases.py`
- `swift test --filter MathEditorCoreTests`

**未知**
- 若 validator 与 SPEC 的冻结字段不兼容，停止并反馈，不绕过校验器。
- 现有生成器若改写人工期望值，停止并报告；不得用实现输出生成 golden expected。

## 3. 工作步骤

1. 阅读本节并用一句话复述范围。
2. 检查 SPEC、validator 和当前可执行子集支持哪些结构。
3. 为 P3-01/02 的补充规则新增独立输入序列与字面期望树/光标。
4. 将有明确期望的 case 加入 executable subset。
5. 运行 Python 校验和 Swift 核心测试。
6. 汇总未支持规则与覆盖率限制后提交。

## 4. 验收用例

| 用例 | 输入 | 预期 | seam |
|---|---|---|---|
| 1 | 分数键前输入 `3` | `3` 在分子，光标进分母 | fixture replay |
| 2 | 空编辑器按分数键 | 分子空，光标在分子 | fixture replay |
| 3 | 函数键后输入参数并按 `)` | 函数关闭状态为 real | fixture replay |
| 4 | 指数格输入 `2+1` | 运算符和数字留在指数格 | fixture replay |
| 5 | 空分母删除 | 分数拆除且分子回到原位 | fixture replay |
