# T-S0-01 输入顺序用例（PRD §5.1）

## 1. Where this task sits

- **Phase 1 编辑器原型**，目标是把 PRD §5.1 的每条输入规则变成可执行用例，让 `MathEditorCore` 能在没有界面的情况下验收。
- **本任务移动 R-1 结构化编辑器：按书写顺序输入**：产出机器可读的"按键序列 → 期望公式树 → 期望光标"用例库，后端单测直接消费。
- **前置**：无。**后续**：`MathEditorCore` 单测接入；IR 草案冻结后对齐字段名（语义不改）。

## 2. What the developer needs to know

**Read first**

- `01-PRD-产品需求.md` §5.1 — 13 行结构表与 6 条补充规则，是本任务的唯一需求来源。
- `02-技术选型调研.md` §3 — 为什么编辑模型是"格子列表 + 光标 (格子路径, 位置)"。
- `04-开发计划.md` Phase 1 — 本任务属于测试交付，不含任何 Swift 代码。

**Settled**

- 公式树是**格子（cell）的树**：每个格子是原子有序列表；结构的每个槽位也是格子。不引入隐式乘法节点。
- 光标 = `(path, index)`；`path` 每级是 `{atom, slot}`，`index` 是格子内 0..len 的插入位。
- PRD §5.1 表"幂"一行与补充规则"跳出格子"冲突时，**以补充规则为准**：默认运算符留在指数格内，`→` 跳出，设置 `operatorAutoExit` 可改为自动跳出。
- 按键词表、空格子、幽灵括号、选区范围全部写进 `SPEC.md`，用例只引用，不另造。
- JSON 的 `schema_version` 为 `0`，是给后端 IR 草案对齐用的**临时**约定；字段名可改，语义不可改。

**Edges and seam**

- 只写 `tests-spec/input-order/`，不碰 `MathEditorCore` 源码，不写 Swift 测试。
- 测试缝：后端把 `MathEditorCore` 的树序列化成同一 JSON 后深比较；不在界面层断言。

**Run**

- `python -I tests-spec/input-order/gen_input_order_cases.py`
- `python -I tests-spec/input-order/validate_input_order_cases.py`

**Unknowns**

- IR 草案未出，槽位名（`numerator` / `denominator` 等）可能与后端不同。发现不一致时**停下来上报字段差异**，不要私自改语义或删用例。

## 3. The workflow

1. 读 `01-PRD` §5.1 与 `02` §3，用一句话复述：把每条输入规则写成可重放的按键序列和期望树。
2. 写 `SPEC.md`：树/光标表示、按键词表、空格子与幽灵括号、选区、归一化、PRD 冲突取舍。
3. 写 `gen_input_order_cases.py`，按 13 行表 + 6 条补充规则逐条生成用例，编号 `IO-001` 起。
4. 写 `coverage.md`，逐行/逐条列出覆盖的用例编号，确保无遗漏。
5. 写 `validate_input_order_cases.py`：校验编号唯一、字段齐全、光标路径存在、期望树合法、覆盖矩阵完整。
6. 跑两条命令，确认 0 失败；把用例数与覆盖结论写进本轮总结。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | `3` → `frac` | `fraction(num=[3], den=[])`，光标在分母 0 | 树 + 光标 |
| 2 | `3` → `frac` → `x` → `+` → `1` | 分母为 `[x,+,1]`，光标仍在分母末 | 树 + 光标 |
| 3 | `x` → `pow` → `2` → `+` → `1` | 指数为 `[2,+,1]`（默认不跳出） | 树 + 光标 |
| 4 | `2+3` 选中全部 → `frac` | 分子为 `[2,+,3]`，分母空 | 选区包裹 |
| 5 | `3` → `frac` → `backspace`（分母空） | 树退回 `[3]`，光标在 3 后 | 结构化删除 |
| 6 | `sin` → `3` → `0` → `)` | 函数右括号为实括号，光标在函数后 | 幽灵括号 |
