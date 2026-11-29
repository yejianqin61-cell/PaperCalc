# CAS 题库 300 题

> 需求：PRD R-13 / 技术选型 §5；开发计划 Phase 2。
> 构成：化简 80、求导 60、积分 100、解方程 60。
> 每道答案由 sympy 求出并二次校验；校验失败的候选题被丢弃，不手写补答案。

## 文件

| 文件 | 用途 |
|---|---|
| `gen_cas_bank.py` | 生成 300 题，断言分类配额，写 `cas_cases.json` / `meta.json` |
| `cas_cases.json` | 题库（Backend 用它跑 SymEngine + Eigenmath） |
| `meta.json` | 分类计数、判题规则、用例 SHA256 |
| `verify_cas.py` | 独立重算 300 题，写 `verification_report.json` |
| `verification_report.json` | 最近一次校验结果 |

## 分类与覆盖

| 分类 | 条数 | 覆盖 |
|---|---:|---|
| simplify | 80 | 多项式展开/因式分解、有理式约分、三角恒等式、对数/指数、根式、绝对值；30 条参数化 + 50 条独立形式 |
| derivative | 60 | 多项式、乘积、商、链式、三角、反三角、双曲、二阶到四阶 |
| integral | 100 | 多项式、指数、三角、反三角型、对数、有理分式、根式、双曲、分部积分 |
| solve | 60 | 一元一次、二次（有理/无理根）、三次、四次、分式、根式、指数、对数、绝对值 |
| **合计** | **300** | 单变量 `x`，实数解 |

## 字段

```json
{
  "id": "CAS-SIM-001",
  "category": "simplify",
  "input": "(x^2-4)/(x-2)",
  "sympy_input": "(x**2-4)/(x-2)",
  "expected": "x + 2",
  "expected_display": "x + 2",
  "variable": "x",
  "check": "equivalent",
  "domain": "real",
  "domain_exclusions": [2],
  "verification": {"method": "symbolic", "numeric_points": 5}
}
```

- `input`：题面，`^` 表示幂，乘法显式写 `*`。
- `sympy_input`：同式的 sympy 语法，用于复现答案。
- `expected`：标准答案（sympy 字符串）。积分不含积分常数。
- `expected_display`：把 `**` 换回 `^` 的展示形式。
- `check`：判题方式，见下。
- `domain_exclusions`：原式无定义的点（约分/分式题），判题时避开。
- 解方程题另有 `equation`（`lhs-rhs` 字符串）和 `expected`（根列表）。

## 判题规则

| 分类 | 判定 |
|---|---|
| simplify | `simplify(engine - expected) == 0`，或 5 个采样点数值等价（相对 `1e-25`） |
| derivative | `simplify(engine - expected) == 0`，或 5 点数值微分比对 |
| integral | `simplify(diff(engine) - input) == 0`；积分常数忽略 |
| solve | 根集合与 `expected` 相等（数值容差 `1e-30`），且每根代入原方程为 0 |

引擎输出格式不统一时，先转成 sympy 可解析文本，再按上表判。不要按字符串比对。

## 答案怎么校验的

1. **化简**：`simplify(input - expected) == 0`；不成立时用 5 个采样点比较原式与答案（避开 `domain_exclusions`）。
2. **求导**：与 `diff(input)` 符号比较，并用 mpmath 数值微分在 5 个点复核。
3. **积分**：对答案求导应回到被积式；另用 mpmath 数值积分在区间上比对 `F(b)-F(a)`。
4. **解方程**：每个根代入原式为 0；再与一次新的 `sympy.solve` 根集合比对数量和值。

`verify_cas.py` 从 `cas_cases.json` 重新做一遍上述检查，不读取生成时的内存状态。

## 已知边界

- 只覆盖单变量、实数解；复数根、参数方程、方程组不在本批（M2/M3）。
- 三角方程不进来：通解形式不唯一，判题会变成约定问题。
- 积分答案允许等价形式（如 `atan(x/2)/2` 与 `atan(x/2)/2 + C`），不允许只给数值近似。
- 部分积分 sympy 会给出复数对数形式；本批已筛掉，保留的答案都在实数域可验证。
- 题库不含题意文字，只有表达式；Backend 报告按 `id` 对应。

## 运行

```bash
python -I gen_cas_bank.py
python -I verify_cas.py
```

需要 Python 3.11、sympy 1.14.0、mpmath 1.3.0。生成结果确定性：同一版本下 `cases_sha256` 不变。
