# T-C1 可执行用例清单校正（81 → 实际可重放）

## 1. Where this task sits

- **Phase 1 编辑器原型**，目标是让 PRD §5.1 的每条输入规则都能被 `MathEditorCore` 重放验收。
- **本任务移动 R-1 结构化编辑器**：把 `report_executable_subset.py` 的阻塞判定从"核心只能编辑根格子"更新为"嵌套格子已可编辑"，并给出逐条阻塞原因。
- **前置**：`355db20` 已修复嵌套格子编辑；`4da554e` 为基线。**后续**：T-C2 按新清单生成逐条回放证据；T-C3 汇总规则覆盖。

## 2. What the developer needs to know

**Read first**

- `tests-spec/input-order/report_executable_subset.py` — 现有按键词表与阻塞判定，是唯一可执行清单来源。
- `Sources/MathEditorCore/MathEditor.swift` — `input(_:)` 实际支持的按键，以及 `cell(at:)` / `replaceCell` 的嵌套路径能力。
- `tests-spec/input-order/cases.json` 的 `IO-006` — 唯一一条"按键全部支持、光标在二级格子"的用例。
- `tests-spec/input-order/SPEC.md` §8–§9 — 记录当前差距与执行现状，需要同步更新。

**Settled**

- 不新增、不删除、不修改任何用例。`cases.json` 是独立期望来源。
- 不重写 `report_executable_subset.py`；只做最小扩展：能力开关、逐条 `blocked` 映射、`schema` 字段。
- `nested` 不再是阻塞原因：`355db20` 后 `cell(at:)` 与 `replaceCell` 已能逐级编辑；IO-006 必须进入可执行清单并以实际测试为准。
- 按键词表仍以脚本里的 `SUPPORTED_KEYS` 为声明；任何多字符结构键必须在 `MathEditor.swift` 的 `input(_:)` 中出现，否则是漂移。

**Edges and seam**

- 只改 `tests-spec/input-order/report_executable_subset.py` 和 `SPEC.md` §8–§9，不碰 `MathEditorCore` 源码和已有测试。
- 缝：`executable-subset.json` 的 `runnable` / `blocked` 字段，供 T-C2 的 Swift 测试与 T-C3 的报告消费。

**Run**

- `python -I tests-spec/input-order/report_executable_subset.py`
- `python -I tests-spec/input-order/validate_input_order_cases.py`

**Unknowns**

- 若 IO-006 在 Docker 里失败，**不要**把它留在 `runnable`，也不要改用例；把失败详情写入 T-C2 的 manifest 并上报。
- 若发现其他 `nested` 用例的按键也都支持，先核对期望树再决定是否放开；不要凭感觉扩大清单。

## 3. The workflow

1. 读上述文件，用一句话复述：校正可执行清单，让每条可重放用例都有真实依据。
2. 在脚本里增加 `NESTED_EDITING = True` 能力开关；`len(path) > 1` 只在开关为假时记为 `nested`。
3. 在输出 JSON 增加 `schema`、`blocked`（用例 → 原因列表）、`blocked_reason_cases`（原因 → 用例），保留现有字段与计数。
4. 重新生成 `executable-subset.json`，确认 `runnable` 为 16 条且包含 IO-006，`blocked` 覆盖其余 65 条。
5. 更新 `SPEC.md` §8 差距 2 和 §9 执行现状：基线提交、16 条、嵌套已支持、剩余 65 条原因。
6. 跑两条 Run 命令，确认 0 失败；提交。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | `python -I report_executable_subset.py` | `runnable 16/81`，含 IO-006 | `executable-subset.json` |
| 2 | 检查 `blocked` 键集合 | 等于 81 条减去 16 条，共 65 条 | 同上 |
| 3 | IO-006 的按键与光标 | 按键全在 `supported_keys`，光标 path 长度为 2 | `cases.json` |
| 4 | 任一未实现键（如 `sqrt`） | 仍被 `keys` 阻塞，不得进入 `runnable` | 同上 |
| 5 | `validate_input_order_cases.py` | 输出全绿，81 条、19 个 PRD 条目 | 用例库 |
