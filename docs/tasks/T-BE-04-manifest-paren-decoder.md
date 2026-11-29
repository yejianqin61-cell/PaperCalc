# T-BE-04 修正逐条回放的括号解码

## 1. 所在阶段

- Phase 1 编辑器原型：可执行清单中的每条输入都得到真实回放结果。
- 本任务让回放测试解码已支持的圆括号节点，并核对最新清单。
- 前置：T-BE-01 至 T-BE-03 和 T-C2 已合入分支。后续：T-C3 覆盖报告。

## 2. 开发者须知

**先读**
- `Tests/MathEditorCoreTests/InputOrderReplayManifestTests.swift` — 每条用例的树与光标如何判定。
- `tests-spec/input-order/cases.json` — IO-042 至 IO-045 的括号期望。
- `tests-spec/input-order/report_executable_subset.py` — 当前支持键和清单字段来源。
- `tests-spec/input-order/SPEC.md` — 清单语义与 IO-006 的嵌套边界。

**已定**
- 用例期望不改；`cases.json` 是独立来源，依据 T-C1。
- `executable-subset.json` 由 reporter 生成；不可手工补写 runnable 或 blocked。
- 回放测试需为可执行清单内每个 id 写 pass/fail，依据 T-C2。

**边界**
- 只修改回放测试中的节点解码与生成报告；不改编辑器逻辑。
- 接缝是 `executable-subset.json` 到逐条 replay manifest。

**运行**
- `python -I tests-spec/input-order/validate_input_order_cases.py`
- `./scripts/report-input-order-cases.ps1`

**未知**
- 若 IO-006 失败，停止并报告树和光标差异；不可改 fixture。
- 若 manifest 与 runnable 的 id 集合不等，停止并报告缺少或重复 id。

## 3. 工作步骤

1. 阅读本节，并用一句话复述修正范围。
2. 重生成清单，确认 IO-006、IO-042 至 IO-045 在 runnable 中。
3. 在回放解码器中加入括号节点，保留 ghost/real 状态。
4. 运行逐条回放，确认每个 runnable id 均有结果。
5. 生成规则覆盖报告，记录通过数和未执行数。
6. 提交 `fix(test): replay parenthesis cases in manifest`。

## 4. 验收用例

| 用例 | 输入 | 预期 | 接缝 |
|---|---|---|---|
| IO-042 | `(` | 空内容括号，ghost，光标在内容格 | replay manifest |
| IO-043 | `( 2 + 3` | 内容正确且保持 ghost | replay manifest |
| IO-044 | `( 2 + 3 )` | 内容正确且关闭状态为 real | replay manifest |
| IO-045 | `( )` | 空括号关闭为 real | replay manifest |
| IO-006 | 嵌套分数输入 | 树与二级光标等于固定 fixture | replay manifest |
