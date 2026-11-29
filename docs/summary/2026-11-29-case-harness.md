# 2026-11-29 输入顺序用例执行与覆盖（phase1-case-harness）

窗口：2026-11-29 本轮，基线 `4da554e`（`355db20` 嵌套编辑修复之后）。

## 1. Headline

**本轮：4 项变更，4 项完成。81 条输入用例中 16 条实际回放并全部通过，65 条明确标为未执行；PRD §5.1 的 19 项规则里 1 项已通过、5 项部分验证、13 项未执行。**

| # | 变更 | 位置 | 类型 | 状态 | 对读者的意义 |
|---|---|---|---|---|---|
| C-1 | 可执行清单由 15 条校正为 16 条 | `tests-spec/input-order/executable-subset.json` | Fixed | Done | `IO-006` 在嵌套编辑修复后已能通过，不再被少报 |
| C-2 | 每条用例独立的回放 manifest | `Tests/MathEditorCoreTests/InputOrderReplayManifestTests.swift` | New | Done | 16/16 是逐条证据，不再只靠一个 XCTest 方法通过 |
| C-3 | PRD §5.1 逐规则覆盖报告 | `tests-spec/input-order/rule-coverage.md` | New | Done | 能直接看到 81 条与 19 项规则各自到什么程度 |
| C-4 | 一键重跑脚本与 3 份任务简报 | `scripts/report-input-order-cases.ps1`、`docs/tasks/T-C1~C3-*.md` | New | Done | 核心每加一个键，重跑同一条命令即可更新数字 |

Routine：`SPEC.md` §8–§9 同步、示例计数 79→81、`report_executable_subset.py` 增加逐条阻塞原因。

## 2. What it means

这轮把"15 条通过"从一个测试方法的结果，变成了 16 条逐条可核对的 manifest，并顺手发现清单本身少报了一条：`IO-006` 的按键全部受支持，只是旧的 `nested` 开关没跟着嵌套编辑修复一起放开。更正后，Docker 里 8 个 Swift 测试全绿，16 条用例 16/16 通过，0 失败。

覆盖报告第一次把"未执行"和"通过"分开算：65 条未执行全部有原因，其中 63 条卡在未实现按键、5 条卡在选区、2 条卡在 `settings`（可重叠）。这意味着后续补按键的收益可以直接按规则表衡量，而不是凭感觉排优先级。

## 3. Still open

- 65 条未执行用例，主要卡在 `right`、`pow`、`backspace`、`(`、`sqrt` 等按键；要等 Backend 的 `phase1-editor-keys` 分支合并后重跑本报告。
- 6 条 `derived` 用例中只有 `IO-046` 本轮执行；其余 5 条的前提规则仍按 `SPEC.md` 的推导，尚未经 PM 逐条确认。
- 这个 PR 只触发 Linux CI；按现有工作流，macOS 编译只在 main 推送或手动触发时跑，本轮没有新的模拟器证据。
- PR 尚未合并；合并顺序需要避开 Backend 对同一份 `report_executable_subset.py` 的按键扩展改动。
