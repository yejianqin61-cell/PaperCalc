# T-S0-03 CAS 题库 300 题

## 1. Where this task sits

- **Phase 2 计算内核在 iOS 上跑通**，目标是给 SymEngine + Eigenmath 的 Sprint 0 验证报告提供题库。
- **本任务移动 R-13 CAS 内核验证报告（题库部分）**：化简 80、求导 60、积分 100、解方程 60，共 300。
- **前置**：无。**后续**：后端用 `verify_cas.py` 同款判题规则跑两个内核，出正确率与 95 分位耗时。

## 2. What the developer needs to know

**Read first**

- `02-技术选型调研.md` §5 — 为什么考这四类、验收线 90% / 500ms。
- `03-团队分工与里程碑.md` §2.3 — 300 题的构成。
- `tests-spec/cas/README.md`（本任务产出）— 判题等价规则与字段。

**Settled**

- 答案由 `sympy` 求出并复核：化简看等价（`simplify(input - expected) == 0`），求导/积分看求导回代，解方程看逐根代入。
- 每类数量硬性：80 / 60 / 100 / 60；脚本断言，少一题即失败。
- 题目与答案用纯文本 sympy 语法，变量只用 `x`；不引入参数方程、多变量或复数解。
- 判题容忍等价形式，不容忍数值近似：CAS 必须给符号等价答案。
- 生成确定性：无随机、无时间戳；重复运行字节一致。

**Edges and seam**

- 只写 `tests-spec/cas/`，不碰 SymEngine / Eigenmath 集成代码。
- 测试缝：题库 JSON + 判题脚本；后端把内核输出转成 sympy 可解析文本后调用同一等价检查。

**Run**

- `python -I tests-spec/cas/gen_cas_bank.py`
- `python -I tests-spec/cas/verify_cas.py`

**Unknowns**

- 部分积分 sympy 会返回未求值 `Integral` 或复数对数形式。遇到时**换题**，不要手写一个未经复核的答案；换题后总数必须仍是 100。

## 3. The workflow

1. 读三份材料，复述：300 题、四类固定数量、sympy 复核、可重跑。
2. 写 `gen_cas_bank.py`：模板 + 参数生成，逐题求答案并做等价/回代校验。
3. 写 `cas_cases.json` 与 `verification_report.json`（分类计数、逐题校验、数值抽查）。
4. 写 `verify_cas.py`：独立重算 300 题，核对答案与计数，输出通过率。
5. 跑两条命令，确认 300/300 通过。
6. 把各类条数与校验结论写进本轮总结。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | `(x^2-1)/(x-1)` 化简 | `x + 1`（等价即可） | simplify |
| 2 | `sin(x)*cos(x)` 求导 | `cos(2x)` 的等价式 | diff |
| 3 | `x*exp(x)` 积分 | `(x-1)*exp(x)` | integrate |
| 4 | `x^2-5x+6=0` 解方程 | `{2, 3}` | solve |
| 5 | `1/(x^2+1)` 积分 | `atan(x)` | integrate |
| 6 | `exp(2x)` 求导 | `2*exp(2x)` | diff |
