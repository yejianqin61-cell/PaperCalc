# T-S0-02 数值对照用例 500 条

## 1. Where this task sits

- **Phase 2 计算内核在 iOS 上跑通**，目标是给 `CalcEngine` 一批可批量回归的高精度对照值。
- **本任务移动 R-11 数值精度（第一批 500 条）与 R-4 基础运算的验收底稿**：每条给表达式、50 位参考值、比较方式。
- **前置**：无。**后续**：Phase 4 扩到 2,000 条；后端把 `CalcEngine` 结果接进同一比较器。

## 2. What the developer needs to know

**Read first**

- `01-PRD-产品需求.md` §7 M1 运算清单、§8 数值精度 — 要覆盖的运算与"内部 ≥34 位、显示 10–30 位"。
- `04-开发计划.md` Phase 2 — 第一批 500 条，mpmath 50 位参考值。
- `tests-spec/numeric/README.md`（本任务产出）— 字段与比较语义。

**Settled**

- 参考值由 `mpmath` 在 `dps=80` 计算，输出 **50 位有效数字**；另用 `sympy` 在 60 位独立复算，偏差超过 `1e-45` 视为生成失败。
- 能精确判定的值（0、整数、有限小数）输出精确串并标 `exact`；`sin(pi)=0` 这类整数点必须精确为 `0`，不允许 `1e-61`。
- 角度一律弧度；数值用例不测 DEG/RAD 换算，换算属 `PreflightCheck` / UI。
- 生成脚本确定性：无随机、无时间戳，重复运行字节一致；总数与分类数由脚本断言。
- 比较：引擎 40 位内部值与参考值相对误差 ≤ `1e-38`；同时给 `expected_display_30` 供显示层四舍五入断言。

**Edges and seam**

- 只写 `tests-spec/numeric/`，不碰 `CalcEngine` 源码。
- 测试缝：表达式经 IR 输入 `CalcEngine`；不经过编辑器、不经过 UI。

**Run**

- `python -I tests-spec/numeric/gen_numeric_cases.py`
- `python -I tests-spec/numeric/verify_numeric_cases.py`

**Unknowns**

- 极大地/极小值的显示规则 PRD 未定（`1e-300` 显示为 `0` 还是科学记数法）。生成时保留原值并标 `boundary`，比较只看数值，**不要**替 PM 定显示规则。

## 3. The workflow

1. 读两份文档，复述：500 条、50 位、覆盖 M1 全部运算与边界、可重跑。
2. 写 `gen_numeric_cases.py`：按分类配额生成，逐条算 mpmath 与 sympy 两份值。
3. 写 `numeric_cases.json` 与 `meta.json`（分类计数、总数字、SHA256）。
4. 写 `verify_numeric_cases.py`：重算全部条目、核对计数与摘要，输出 `verification_report.json`。
5. 跑两条命令，确认 500/500 通过、分类数符合。
6. 把结果写进本轮总结。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | `2^0.5` | 50 位 `1.41421…` | 幂 |
| 2 | `sin(pi)` | 精确 `0` | 三角整数点 |
| 3 | `100!` | 精确整数 158 位 | 阶乘 |
| 4 | `nCr(100,50)` | 精确整数 | 排列组合 |
| 5 | `1.23e5` | 精确 `123000` | 科学记数法 |
| 6 | `log(1000,10)` | 精确 `3` | 对数 |
