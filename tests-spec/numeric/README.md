# 数值对照用例（第一批 500 条）

> 需求：PRD R-11 / §8 数值精度；开发计划 Phase 2。
> 参考值：mpmath 80 dps 计算，取 50 位有效数字；sympy 60 dps 独立复核。
> 生成器可重复运行，无随机、无时间戳。

## 文件

| 文件 | 用途 |
|---|---|
| `gen_numeric_cases.py` | 生成 500 条，断言分类配额，写 `numeric_cases.json` / `meta.json` |
| `numeric_ref.py` | 表达式解析、mpmath/sympy 双算、精确值判定、比较规则 |
| `numeric_cases.json` | 用例库（Backend 直接消费） |
| `meta.json` | 分类计数、精度参数、用例 SHA256 |
| `verify_numeric_cases.py` | 重算 500 条并核对摘要，写 `verification_report.json` |
| `verification_report.json` | 最近一次校验结果 |
| `generate_fractional_trig_integral_cases.py` | 生成并核对 80 道分数倍参数三角定积分参考题 |
| `generate_exponential_integral_cases.py`、`exponential-integral-reference.json` | 使用 mpmath 原函数和数值积分生成 72 道指数定积分参考题 |
| `fractional-trig-integral-reference.json` | 上述参考值；Swift 测试逐题调用积分核心 |
| `generate_paired_statistics_cases.py`、`paired-statistics-reference.json` | 用标准库精确分数生成 48 组配对统计参考题 |
| `generate_geometric_cases.py`、`geometric-reference.json` | 用标准库精确分数和逐项求和生成 36 组几何分布参考题 |
| `generate_unit_vector_cases.py`、`unit-vector-reference.json` | 对 128 组已有模长参考校验平方和，并用精确分数生成单位分量 |
| `generate_radical_unit_vector_cases.py`、`radical-unit-vector-reference.json` | 用 SymPy 校验长度和方向，生成 144 组单位向量分量 |

分数倍三角积分参考题单独使用 mpmath 70 位精度，以原函数与数值积分两种方法互相核对（均使用 mpmath，并非两个独立库）。可执行：

```sh
python3 -I tests-spec/numeric/generate_fractional_trig_integral_cases.py --check tests-spec/numeric/fractional-trig-integral-reference.json
python3 -I tests-spec/numeric/generate_exponential_integral_cases.py --check tests-spec/numeric/exponential-integral-reference.json
python3 -I tests-spec/numeric/generate_paired_statistics_cases.py --check tests-spec/numeric/paired-statistics-reference.json
python3 -I tests-spec/numeric/generate_geometric_cases.py --check tests-spec/numeric/geometric-reference.json
python3 -I tests-spec/numeric/generate_unit_vector_cases.py --check tests-spec/numeric/unit-vector-reference.json
python3 -I tests-spec/numeric/generate_radical_unit_vector_cases.py --check tests-spec/numeric/radical-unit-vector-reference.json
```

## 分类与条数

| 分类 | 条数 | 覆盖 |
|---|---:|---|
| arithmetic | 70 | 四则、混合优先级、小数、负数 |
| power | 55 | 平方/立方/四次/五次、负指数、分数指数、负底数 |
| root | 45 | 平方根、立方根、n 次根、完全平方/立方、小数与分数被开方数 |
| log | 45 | log10、ln、任意底、整数幂、真数 ≤1 |
| trig | 55 | 特殊角、弧度值、整数点、接近 0、大参数 |
| inverse_trig | 35 | asin/acos/atan、边界 ±1、特殊值 |
| hyperbolic | 30 | sinh/cosh/tanh、反双曲 |
| factorial | 20 | 0! 到 170!，含 100!、170! |
| combinatorics | 25 | nCr、nPr、混合表达式 |
| percent | 20 | 百分号与四则混合 |
| constants | 40 | π、e、幂、倒数、组合 |
| scientific_notation | 30 | 科学记数法、极大/极小、混合运算 |
| boundary | 30 | 0、负数、10^±300、2^±1000、1000!、接近 0 |
| **合计** | **500** | |

## 参考值怎么来的

1. 表达式使用 ASCII 记号：`+ - * / ^`、`sqrt()`、`cbrt()`、`nthroot(n,x)`、`log10()`、`ln()`、`log(x,b)`、`sin()` 等、`n!`、`nPr(n,r)`、`nCr(n,r)`、`%`（后缀百分号）、`pi`、`e`。
2. 小数和科学记数法按**精确有理数**解析，不按二进制浮点。所以 `1-cos(1e-10)` 保留 `5e-21` 量级，不会消成 0。
3. mpmath 在 80 dps 求值，输出 50 位有效数字。
4. sympy 在 60 dps 独立求值，两者相对误差超过 `1e-45` 即生成失败。
5. 能证明为精确值的，存精确串并标 `expected_kind`：
   - `exact_zero`：`0`（如 `sin(pi)`、`cos(pi/2)`、`0^5`、`pi-pi`）
   - `exact_integer`：完整整数（如 `2^1000`、`1000!`、`nCr(100,50)`）
   - `exact_decimal`：有限小数（如 `3/4`、`1e-3`、`2^-1000`）
   - `approx`：50 位近似

## 用例字段

```json
{
  "id": "NC-0001",
  "category": "arithmetic",
  "expression": "(12.5+7.25)*3-4/8",
  "mpmath_expression": "(mpf(125)/mpf(10)+...)*...",
  "sympy_expression": "239/4",
  "expected": "59.75",
  "expected_kind": "exact_decimal",
  "expected_sig_digits": 50,
  "expected_display_30": "59.75",
  "expected_exact_form": null,
  "compare": {"mode": "relative", "tolerance": "1e-38"},
  "tags": ["four-operations", "exact"],
  "notes": ""
}
```

- `expected`：精确串（前三种）或 50 位有效数字（`approx`）。
- `expected_display_30`：显示层按 30 位有效数字四舍五入后的期望串；`exact_zero` 恒为 `"0"`。
- `expected_exact_form`：可选的精确形式（如 `sqrt(2)/2`、`pi/6`），供 R-5 精确结果参考。
- `compare`：`relative` 用于非零值；`exact_zero` 用 `absolute`。容差 `1e-38` 对应引擎内部 40 位精度。
- `tags`：`boundary`、`integer-point`、`negative-exponent` 等，可按标签筛子集。

## 比较规则

1. 引擎内部结果（40 位）与 `expected` 比较：
   - `relative`：`|got-expected| / max(|got|,|expected|,1) <= 1e-38`
   - `absolute`：`|got| <= 1e-38`（用于精确 0）
2. 显示层：把引擎结果按 30 位有效数字格式化，与 `expected_display_30` 比字符串。
3. `exact_integer` 不要求引擎返回全部数字；40 位引擎的结果按相对误差比较即可。显示大整数时允许科学记数法。
4. 角度一律弧度。DEG/RAD 换算属于 `PreflightCheck`，不在本批数值用例里测。

## 与 `docs/ir-draft.md` 的关系

数值用例只依赖 `CalcEngine` 的 IR 输入接口，不依赖编辑器。第一批 500 条的表达式已经是后端可以直接转 IR 的文本；等 `MathIR` 扩展出幂、根、函数、阶乘、排列组合后接入。

## 已知边界

- 极大地/极小值的显示格式 PRD 未定（`1e-300` 显示 `0` 还是科学记数法）。本批只按数值比较，不替 PM 定显示规则。
- `0.1+0.2-0.3` 在十进制语义下精确为 0；40 位二进制引擎会得到约 `1e-41`，落在 `1e-38` 绝对容差内，显示 30 位时为 `0`。这条用例刻意保留，用来锁住十进制输入语义。
- 非实数结果（负数开偶次方、`log(0)` 等）不在本批，属于 L2 算前检验用例。
- 本批 500 条是 Phase 2 的第一批；Phase 4 扩到 2,000 条时沿用同一生成器和分类配额。

## 运行

```bash
python -I gen_numeric_cases.py
python -I verify_numeric_cases.py
```

需要 Python 3.11、mpmath 1.3.0、sympy 1.14.0。生成结果确定性：同一版本下 `cases_sha256` 不变。
