# PaperCalc 输入顺序用例执行与 PRD §5.1 覆盖报告

基线：可执行清单生成于 `5fb0eca`；用例总数 **81**。

## 1. 结论

**81 条用例中实际执行 81 条，通过 81 条，失败 0 条，未执行 0 条。**

PRD §5.1 共 19 项规则：**19 项已通过，0 项部分验证，0 项未执行，0 项有失败**。

未执行的 0 条按原因拆分（一条可多因）：按键未实现 0 条、选择区 0 条、settings 0 条、嵌套 0 条。

## 2. 执行证据

| 项 | 值 |
|---|---|
| 可执行清单 | `tests-spec/input-order/executable-subset.json`（81 条） |
| 逐条 manifest | `tests-spec/input-order/replay-results.json`（81 条，pass 81 / fail 0） |
| `swift test` 退出码 | `0` |
| `swift test` 摘要 | `Executed 1 tests, with 0 failures` |
| 测试日志 | `tests-spec/input-order/replay-test.txt` |

复现命令：

```powershell
python -I tests-spec/input-order/report_executable_subset.py
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/report-input-order-cases.ps1
```

等价的手工命令：

```bash
python3 -I tests-spec/input-order/report_executable_subset.py
PAPERCALC_REPLAY_MANIFEST=tests-spec/input-order/replay-results.json swift test --filter InputOrderReplayManifestTests > tests-spec/input-order/replay-test.txt 2>&1
test_status=$?
python3 -I tests-spec/input-order/report_rule_coverage.py --test-log tests-spec/input-order/replay-test.txt --test-exit-code "$test_status"
```

## 3. PRD §5.1 逐项状态

| PRD 条目 | 用例 | 通过 | 未执行 | 失败 | 状态 | 未执行原因 |
|---|---:|---:|---:|---:|---|---|
| §5.1 表-01 分数 a/b | 6 | 6 | 0 | 0 | **已通过** | — |
| §5.1 表-02 分数（无前项） | 1 | 1 | 0 | 0 | **已通过** | — |
| §5.1 表-03 幂 xⁿ | 7 | 7 | 0 | 0 | **已通过** | — |
| §5.1 表-04 平方 x² | 1 | 1 | 0 | 0 | **已通过** | — |
| §5.1 表-05 根号 √ | 3 | 3 | 0 | 0 | **已通过** | — |
| §5.1 表-06 n 次根 | 3 | 3 | 0 | 0 | **已通过** | — |
| §5.1 表-07 对数 logₐb | 4 | 4 | 0 | 0 | **已通过** | — |
| §5.1 表-08 定积分 | 3 | 3 | 0 | 0 | **已通过** | — |
| §5.1 表-09 不定积分 | 1 | 1 | 0 | 0 | **已通过** | — |
| §5.1 表-10 求和 Σ | 3 | 3 | 0 | 0 | **已通过** | — |
| §5.1 表-11 导数 d/dx | 3 | 3 | 0 | 0 | **已通过** | — |
| §5.1 表-12 函数 sin 等 | 7 | 7 | 0 | 0 | **已通过** | — |
| §5.1 表-13 绝对值、括号 | 7 | 7 | 0 | 0 | **已通过** | — |
| §5.1 补充-01 选区包裹 | 5 | 5 | 0 | 0 | **已通过** | — |
| §5.1 补充-02 前项判定 | 8 | 8 | 0 | 0 | **已通过** | — |
| §5.1 补充-03 跳出格子 | 6 | 6 | 0 | 0 | **已通过** | — |
| §5.1 补充-04 删除 | 8 | 8 | 0 | 0 | **已通过** | — |
| §5.1 补充-05 光标移动 | 5 | 5 | 0 | 0 | **已通过** | — |
| §5.1 补充-06 撤销/重做 | 5 | 5 | 0 | 0 | **已通过** | — |

状态口径：`已通过` = 该规则全部用例 pass；`部分验证` = 有 pass、无 fail、仍有未执行；`未执行` = 无 pass 无 fail；`有失败` = 至少一条 fail。

## 4. 81 条逐条状态

| 用例 | PRD 条目 | 状态 | 置信度 | 阻塞原因 / 说明 |
|---|---|---|---|---|
| IO-001 | §5.1 表-01 分数 a/b | **通过** | PRD 原文 | manifest 回放通过 |
| IO-002 | §5.1 表-02 分数（无前项） | **通过** | PRD 原文 | manifest 回放通过 |
| IO-003 | §5.1 表-01 分数 a/b | **通过** | PRD 原文 | manifest 回放通过 |
| IO-004 | §5.1 表-01 分数 a/b | **通过** | PRD 原文 | manifest 回放通过 |
| IO-005 | §5.1 表-01 分数 a/b | **通过** | PRD 原文 | manifest 回放通过 |
| IO-006 | §5.1 表-01 分数 a/b | **通过** | PRD 原文 | manifest 回放通过 |
| IO-007 | §5.1 表-01 分数 a/b | **通过** | PRD 原文 | manifest 回放通过 |
| IO-008 | §5.1 表-03 幂 xⁿ | **通过** | PRD 原文 | manifest 回放通过 |
| IO-009 | §5.1 表-04 平方 x² | **通过** | PRD 原文 | manifest 回放通过 |
| IO-010 | §5.1 表-03 幂 xⁿ | **通过** | 冲突取舍 | manifest 回放通过 |
| IO-011 | §5.1 表-03 幂 xⁿ | **通过** | PRD 原文 | manifest 回放通过 |
| IO-012 | §5.1 表-03 幂 xⁿ | **通过** | PRD 原文 | manifest 回放通过 |
| IO-013 | §5.1 表-03 幂 xⁿ | **通过** | PRD 原文 | manifest 回放通过 |
| IO-014 | §5.1 表-03 幂 xⁿ | **通过** | PRD 原文 | manifest 回放通过 |
| IO-015 | §5.1 表-03 幂 xⁿ | **通过** | PRD 原文 | manifest 回放通过 |
| IO-016 | §5.1 表-05 根号 √ | **通过** | PRD 原文 | manifest 回放通过 |
| IO-017 | §5.1 表-05 根号 √ | **通过** | PRD 原文 | manifest 回放通过 |
| IO-018 | §5.1 表-06 n 次根 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-019 | §5.1 表-06 n 次根 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-020 | §5.1 表-06 n 次根 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-021 | §5.1 表-05 根号 √ | **通过** | PRD 原文 | manifest 回放通过 |
| IO-022 | §5.1 表-07 对数 logₐb | **通过** | PRD 原文 | manifest 回放通过 |
| IO-023 | §5.1 表-07 对数 logₐb | **通过** | PRD 原文 | manifest 回放通过 |
| IO-024 | §5.1 表-07 对数 logₐb | **通过** | PRD 原文 | manifest 回放通过 |
| IO-025 | §5.1 表-07 对数 logₐb | **通过** | PRD 原文 | manifest 回放通过 |
| IO-026 | §5.1 表-08 定积分 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-027 | §5.1 表-08 定积分 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-028 | §5.1 表-09 不定积分 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-029 | §5.1 表-08 定积分 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-030 | §5.1 表-10 求和 Σ | **通过** | PRD 原文 | manifest 回放通过 |
| IO-031 | §5.1 表-10 求和 Σ | **通过** | PRD 原文 | manifest 回放通过 |
| IO-032 | §5.1 表-10 求和 Σ | **通过** | PRD 原文 | manifest 回放通过 |
| IO-033 | §5.1 表-11 导数 d/dx | **通过** | PRD 原文 | manifest 回放通过 |
| IO-034 | §5.1 表-11 导数 d/dx | **通过** | PRD 原文 | manifest 回放通过 |
| IO-035 | §5.1 表-11 导数 d/dx | **通过** | PRD 原文 | manifest 回放通过 |
| IO-036 | §5.1 表-12 函数 sin 等 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-037 | §5.1 表-12 函数 sin 等 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-038 | §5.1 表-12 函数 sin 等 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-039 | §5.1 表-12 函数 sin 等 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-040 | §5.1 表-12 函数 sin 等 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-041 | §5.1 表-12 函数 sin 等 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-042 | §5.1 表-13 绝对值、括号 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-043 | §5.1 表-13 绝对值、括号 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-044 | §5.1 表-13 绝对值、括号 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-045 | §5.1 表-13 绝对值、括号 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-046 | §5.1 表-13 绝对值、括号 | **通过** | 推导 | manifest 回放通过 |
| IO-047 | §5.1 表-13 绝对值、括号 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-048 | §5.1 表-13 绝对值、括号 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-049 | §5.1 表-12 函数 sin 等 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-050 | §5.1 补充-01 选区包裹 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-051 | §5.1 补充-01 选区包裹 | **通过** | 推导 | manifest 回放通过 |
| IO-052 | §5.1 补充-01 选区包裹 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-053 | §5.1 补充-01 选区包裹 | **通过** | 推导 | manifest 回放通过 |
| IO-054 | §5.1 补充-01 选区包裹 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-055 | §5.1 补充-02 前项判定 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-056 | §5.1 补充-02 前项判定 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-057 | §5.1 补充-02 前项判定 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-058 | §5.1 补充-02 前项判定 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-059 | §5.1 补充-02 前项判定 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-060 | §5.1 补充-03 跳出格子 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-061 | §5.1 补充-03 跳出格子 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-062 | §5.1 补充-03 跳出格子 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-063 | §5.1 补充-03 跳出格子 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-064 | §5.1 补充-04 删除 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-065 | §5.1 补充-04 删除 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-066 | §5.1 补充-04 删除 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-067 | §5.1 补充-04 删除 | **通过** | 推导 | manifest 回放通过 |
| IO-068 | §5.1 补充-04 删除 | **通过** | 推导 | manifest 回放通过 |
| IO-069 | §5.1 补充-04 删除 | **通过** | 推导 | manifest 回放通过 |
| IO-070 | §5.1 补充-04 删除 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-071 | §5.1 补充-04 删除 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-072 | §5.1 补充-05 光标移动 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-073 | §5.1 补充-05 光标移动 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-074 | §5.1 补充-05 光标移动 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-075 | §5.1 补充-05 光标移动 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-076 | §5.1 补充-05 光标移动 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-077 | §5.1 补充-06 撤销/重做 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-078 | §5.1 补充-06 撤销/重做 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-079 | §5.1 补充-06 撤销/重做 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-080 | §5.1 补充-06 撤销/重做 | **通过** | PRD 原文 | manifest 回放通过 |
| IO-081 | §5.1 补充-06 撤销/重做 | **通过** | PRD 原文 | manifest 回放通过 |

## 5. 未执行用例卡在哪

| 未实现按键 | 涉及未执行用例 |
|---|---:|
| — | 0 |

## 6. 规范与证据说明

- `IO-006`：PRD §5.1 表-01 的分数规则；`cases.json` 期望二级分母，逐条执行状态见 `replay-results.json`。
- `derived` 用例共 6 条：IO-046、IO-051、IO-053、IO-067、IO-068、IO-069；其中本轮执行并通过的是 IO-046、IO-051、IO-053、IO-067、IO-068、IO-069。推导用例通过只证明 `SPEC.md` 的推导规则，不等同 PRD 原文。
- PRD §5.1 表-03“按 `→` 或继续输入运算符自动跳出”与补充规则“跳出格子”的冲突，仍按 `SPEC.md` §6 第 1 条取舍：默认留在格子内，`→` 跳出，`settings.operatorAutoExit` 改行为；本报告不重开该决定。
- 未执行不等于通过：未进入 manifest 的用例均标为“未执行”。本报告只覆盖编辑器模型回放，不能代替模拟器或真机交互验收。
