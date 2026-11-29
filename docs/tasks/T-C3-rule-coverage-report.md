# T-C3 PRD §5.1 规则覆盖报告

## 1. Where this task sits

- **Phase 1 编辑器原型**：需要一张能直接回答"81 条里通过多少、没跑多少、每条 PRD 规则到什么程度"的报告。
- **本任务移动 R-1 结构化编辑器**：把 `executable-subset.json`、`replay-results.json`、`coverage.json` 合成逐规则与逐用例状态。
- **前置**：T-C1 的 16 条清单、T-C2 的 manifest。**后续**：PM 按报告决定下一批要补的按键。

## 2. What the developer needs to know

**Read first**

- `tests-spec/input-order/coverage.json` — 13 行结构表 + 6 条补充规则的用例映射，是规则清单的唯一来源。
- `01-PRD-产品需求.md` §5.1 第 46–70 行 — 规则原文；报告引用时必须带条目名。
- `tests-spec/input-order/executable-subset.json` — `runnable` / `blocked`，不得自行重算阻塞原因。
- `tests-spec/input-order/replay-results.json` — 逐条 pass/fail，不得用"测试整体通过"代替。

**Settled**

- 状态词固定四种：`已通过`（该规则全部用例 pass）、`部分验证`（有 pass、无 fail、仍有未执行）、`未执行`（无 pass 无 fail）、`有失败`（至少一条 fail）。
- 未执行**不得**计入通过；`部分验证`不得写成"通过"。
- 规则清单用 `coverage.json`，不按 `prd_ref` 自行归类；一个用例可属于多条规则。
- 只读上述文件 + `MathEditor.swift` 的按键词表；不改任何用例或核心源码。

**Edges and seam**

- 新脚本 `tests-spec/input-order/report_rule_coverage.py`；输出 `rule-coverage.json` 与 `rule-coverage.md`。
- 缝：T-C2 的 manifest；报告不解析 Docker 日志来决定单条状态，只用日志核对总数。

**Run**

- `python -I tests-spec/input-order/report_rule_coverage.py`
- 带执行日志：`python -I tests-spec/input-order/report_rule_coverage.py --test-log .build/input-order-replay.log --test-exit-code 0`

**Unknowns**

- `coverage.json` 与 `cases.json` 对不上（缺用例、重复、未知 id）时，停下来报具体编号，不要自行补映射。
- `replay-results.json` 的 id 与 `runnable` 不完全相等时，报告标错并以非零退出，不静默取交集。

## 3. The workflow

1. 读四个输入，用一句话复述：把"可执行/未执行/失败"按 PRD §5.1 的 19 项规则汇总，且绝不把未执行算通过。
2. 写脚本：加载并校验 `coverage.json` 的 19 项规则与 81 条用例的一对多映射。
3. 加载 `executable-subset.json` 与 `replay-results.json`，校验 id 集合完全相等、无重复。
4. 逐条定状态；逐规则汇总；统计未执行原因与未实现按键频次。
5. 生成 `rule-coverage.json` 与 `rule-coverage.md`：结论、执行证据（命令/退出码/测试计数）、19 项规则表、81 条逐条表、规范说明。
6. 跑脚本，确认退出码 0；提交。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | 当前 16 条 manifest | 总 81、执行 16、通过 16、失败 0、未执行 65 | `rule-coverage.json` |
| 2 | 19 项 PRD 规则 | 1 项已通过、5 项部分验证、13 项未执行 | `rule-coverage.md` |
| 3 | IO-006 | 出现在"表-01 分数"的通过用例里 | 规则表 |
| 4 | `sqrt` 等未实现键 | 只出现在未执行原因，不出现在通过 | 逐条表 |
| 5 | manifest 少一条 | 脚本非零退出并指出缺失 id | 校验 |
| 6 | `coverage.json` 有未知 id | 脚本非零退出并指出 id | 校验 |
