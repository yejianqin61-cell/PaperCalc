# CAS 题库 300 题 + M2 方程/图像参考用例 9 条

> 需求：PRD R-13 / 技术选型 §5；开发计划 Phase 2；M2 计划 R-1 / R-2。
> 构成：化简 80、求导 60、积分 100、解方程 60；M2 方程 4、图像 5。
> 每道答案由 sympy 求出并二次校验；M2 精确值由因式分解、代入、导数与极限推导，数值根由 sympy 高精度求根，全部再由 sympy 独立复核。

## 文件

| 文件 | 用途 |
|---|---|
| `gen_cas_bank.py` | 生成 300 题，断言分类配额，写 `cas_cases.json` / `meta.json` |
| `cas_cases.json` | 题库（Backend 用它跑 SymEngine + Eigenmath） |
| `meta.json` | 分类计数、判题规则、用例 SHA256 |
| `m2_cases.json` | M2 方程与函数图像参考用例（9 条），字段沿用 CAS 题库约定 |
| `verify_cas.py` | 独立重算 300 题与 9 条 M2 用例，写两份校验报告 |
| `verify_symengine_polynomial_expansion_bank.py` | 在化简题中筛选有理系数多项式展开子集并实测桥接库；范围外跳过 |
| `symengine-polynomial-expansion-bank-report.json` | 上述展开子集的一次实测结果；不是 80 题通用化简报告 |
| `RationalCancellationBankRunner.swift`、`verify_rational_cancellation_bank.py` | 核对一次分母精确约分及原分母零点；不适用题目跳过 |
| `verify_rational_cancellation_samples.py` | 用标准库精确分数检查生成的约分结果、排除点和不可约输入 |
| `rational-cancellation-bank-report.json` | 80 道化简题中 19 道适用子集的一次模型实测结果 |
| `PolynomialAntiderivativeBankRunner.swift`、`verify_polynomial_antiderivative_bank.py` | 通过项目不定积分接口核对现有 100 道积分题 |
| `verify_antiderivative_quadrature.py` | 用 mpmath 数值积分核对模型报告中的原函数增量 |
| `verify_quadrature_mutations.py` | 确认数值核对拒绝两种非实结果与过期报告 |
| `quadratic-root-antiderivative-bank-report.json` | 现有 100 道积分题的一次模型实测结果 |
| `polynomial-antiderivative-bank-report.json` | 先前 11 条单项式子集的一次实测结果 |
| `function-antiderivative-bank-report.json` | 单项式和线性函数共 32 条的一次实测结果，其余题目跳过 |
| `reciprocal-antiderivative-bank-report.json` | 加入单独的 1/x 后 33 条的一次实测结果，其余题目跳过 |
| `reciprocal-power-antiderivative-bank-report.json` | 加入 1/x²、1/x³ 后 35 条的一次实测结果，其余题目跳过 |
| `square-root-antiderivative-bank-report.json` | 加入 √x 和 1/√x 后 37 条的一次实测结果，其余题目跳过 |
| `half-power-antiderivative-bank-report.json` | 加入 x^(3/2) 后 38 条的一次实测结果，其余题目跳过 |
| `quadratic-reciprocal-antiderivative-bank-report.json` | 加入三个正二次分母倒数后 41 条的一次实测结果，其余题目跳过 |
| `quadratic-log-antiderivative-bank-report.json` | 加入两个正二次分母对数原函数后 43 条的一次实测结果，其余题目跳过 |
| `quadratic-ratio-antiderivative-bank-report.json` | 加入正二次分母平方分子后 44 条的一次实测结果，其余题目跳过 |
| `quadratic-cubic-antiderivative-bank-report.json` | 加入正二次分母三次分子后 45 条的一次实测结果，其余题目跳过 |
| `linear-log-antiderivative-bank-report.json` | 加入两个自然对数题后 47 条的一次实测结果，其余题目跳过 |
| `power-log-antiderivative-bank-report.json` | 加入两个幂乘自然对数题后 49 条的一次实测结果，其余题目跳过 |
| `power-exp-antiderivative-bank-report.json` | 加入七个幂乘指数函数题后 56 条的一次实测结果，其余题目跳过 |
| `verify_reciprocal_antiderivatives.py` | 独立核对 1/xⁿ（n 为 1 至 16）的原函数及正负采样点 |
| `verify_half_power_antiderivatives.py` | 核对受支持的正半整数幂原函数、零点及正数采样点 |
| `verify_quadratic_reciprocal_antiderivatives.py` | 核对 1/(x²+a²)、x²/(x²+a²)（a 为 1 至 9）原函数及实数采样点 |
| `verify_quadratic_log_antiderivatives.py` | 核对 x/(x²+c)、x³/(x²+c)（c 为 1 至 81）原函数及实数采样点 |
| `verify_linear_log_antiderivatives.py` | 核对 ln(ax)、xⁿln(ax)（a、n 为 1 至 9）原函数及正实数采样点 |
| `verify_power_exp_antiderivatives.py` | 核对 xⁿe^(ax)（n 为 1 至 3、a 为非零整数且绝对值不超过 5）原函数及实数采样点 |
| `verification_report.json` | CAS 题库最近一次校验结果 |
| `m2_verification_report.json` | M2 用例最近一次校验结果，含 9 条错误 mutation 的拒绝记录 |

## 分类与覆盖

运行多项式展开子集时，可在桥接库构建后执行：

```sh
python3 tests-spec/cas/verify_symengine_polynomial_expansion_bank.py \
  --bridge "$PAPERCALC_CAS_DIR/bridge/libPaperCalcSymEngine.so" \
  --symengine-revision 2f6f98537d0575b08f46a40b8065d145a23bc890 \
  --output "$PAPERCALC_CAS_DIR/polynomial-expansion-report.json"
```

脚本检查原始表达式是次数不超过 16 的有理系数多项式，并排除请求因式分解的参考形式；不覆盖约分、根式、三角恒等式、通用化简或 App 输入。传入的修订号仅为调用方声明，不从二进制验证。

运行一次分母约分题库对照（需 Swift、Python 和 SymPy）：

```sh
swiftc -parse-as-library Sources/MathEditorCore/*.swift \
  tests-spec/cas/RationalCancellationBankRunner.swift -o /tmp/papercalc-rational-bank
python3 tests-spec/cas/verify_rational_cancellation_bank.py \
  --runner /tmp/papercalc-rational-bank --output /tmp/papercalc-rational-bank-report.json
python3 tests-spec/cas/verify_rational_cancellation_samples.py --runner /tmp/papercalc-rational-bank
```

该脚本从原始分子和分母筛选一次分母可整除的多项式，以 SymPy 检查结果与原分母零点；其他题目跳过，不能作为通用化简或界面验收。

运行高次分母约分题库对照（需 Swift、Python 和 SymPy）：

```sh
swiftc -parse-as-library Sources/MathEditorCore/*.swift \
  tests-spec/cas/RationalReductionBankRunner.swift -o /tmp/papercalc-rational-reduction-bank
python3 tests-spec/cas/verify_rational_reduction_bank.py \
  --runner /tmp/papercalc-rational-reduction-bank --output /tmp/papercalc-rational-reduction-report.json
python3 tests-spec/cas/verify_rational_reduction_samples.py --runner /tmp/papercalc-rational-reduction-bank
```

从 80 道化简题中筛选高次分母且存在非恒定公因式的三题，检查结果与原式、参考答案和原分母条件；其余题目标为跳过。另用 Python 标准库 Fraction 生成可约和互素样例，检查多个有理点及原分母，并测试错误输出会被拒绝。题库参考答案和核对均使用 SymPy，本报告不代表通用化简或设备验收。

运行三角恒等式题库对照（需 Swift、Python 和 SymPy）：

```sh
swiftc -parse-as-library Sources/MathEditorCore/*.swift \
  tests-spec/cas/TrigonometricIdentityBankRunner.swift -o /tmp/papercalc-trig-identity-bank
python3 tests-spec/cas/verify_trigonometric_identity_bank.py \
  --runner /tmp/papercalc-trig-identity-bank --output /tmp/papercalc-trig-identity-report.json
python3 tests-spec/cas/verify_trigonometric_identity_samples.py --runner /tmp/papercalc-trig-identity-bank
```

脚本从化简题中筛选受限恒等式（含二倍角乘积及平方差），核对模型输出、原题和参考答案；题库参考答案也由 SymPy 生成，不构成独立双来源验证。其他题目跳过。另用 mpmath 高精度按弧度和角度计算有限采样值，并检查错误系数被模型拒绝；这不是设备角度模式验收。Apple 设备尚未验收。

运行指数与对数恒等式题库对照（需 Swift、Python 和 mpmath）：

```sh
swiftc -parse-as-library Sources/MathEditorCore/*.swift \
  tests-spec/cas/ExponentialLogIdentityBankRunner.swift -o /tmp/papercalc-exp-log-bank
python3 tests-spec/cas/verify_exponential_log_identity_bank.py \
  --runner /tmp/papercalc-exp-log-bank --output /tmp/papercalc-exp-log-report.json
```

脚本固定映射十二道题的公式结构，核对模型输出、原对数定义域和有限高精度采样；其他题目跳过。这不验证通用公式解析或 Apple 设备。

运行根式和绝对值恒等式题库对照（需 Swift、Python 和 mpmath）：

```sh
swiftc -parse-as-library Sources/MathEditorCore/*.swift \
  tests-spec/cas/RadicalIdentityBankRunner.swift -o /tmp/papercalc-radical-identity-bank
python3 tests-spec/cas/verify_radical_identity_bank.py \
  --runner /tmp/papercalc-radical-identity-bank --output /tmp/papercalc-radical-identity-report.json
python3 tests-spec/cas/verify_constant_radical_bank.py \
  --runner /tmp/papercalc-radical-identity-bank --output /tmp/papercalc-constant-radical-report.json
```

变量根式脚本固定映射七道题，检查模型结果、平方根定义域及有限采样；常数根式脚本固定映射四道题，独立高精度检查结果。其他题目跳过，不验证通用公式解析或 Apple 设备。

运行不定积分题库模型对照（需 Swift、Python 和 SymPy）：

```sh
swiftc -parse-as-library Sources/MathEditorCore/*.swift \
  tests-spec/cas/PolynomialAntiderivativeBankRunner.swift -o /tmp/papercalc-antiderivative-bank
python3 tests-spec/cas/verify_polynomial_antiderivative_bank.py \
  --runner /tmp/papercalc-antiderivative-bank \
  --output /tmp/papercalc-antiderivative-report.json
python3 tests-spec/cas/verify_antiderivative_quadrature.py \
  --report /tmp/papercalc-antiderivative-report.json \
  --output /tmp/papercalc-quadrature-report.json
python3 tests-spec/cas/verify_quadrature_mutations.py --report /tmp/papercalc-antiderivative-report.json
python3 tests-spec/cas/verify_reciprocal_antiderivatives.py --runner /tmp/papercalc-antiderivative-bank
python3 tests-spec/cas/verify_half_power_antiderivatives.py --runner /tmp/papercalc-antiderivative-bank
python3 tests-spec/cas/verify_quadratic_reciprocal_antiderivatives.py --runner /tmp/papercalc-antiderivative-bank
python3 tests-spec/cas/verify_quadratic_log_antiderivatives.py --runner /tmp/papercalc-antiderivative-bank
python3 tests-spec/cas/verify_linear_log_antiderivatives.py --runner /tmp/papercalc-antiderivative-bank
python3 tests-spec/cas/verify_power_exp_antiderivatives.py --runner /tmp/papercalc-antiderivative-bank
```

题库脚本以弧度制通过结构化公式调用项目接口，用 SymPy 对返回的原函数求导并与现有 100 道积分题比较；有不连续点的部分形式按连续区间分别核对。数值脚本另以 mpmath 在 `[0.2, 0.3]` 及部分题目的其他连续区间上积分，检查原函数端点为实数并比较增量；输入和输出表达式仍由 SymPy 解析。Linux CI 工作流已配置这些检查并保存报告；实际执行结果以工作流运行记录为准。这些有限区间检查不验证通用积分、Apple 平台或界面输入。

| 分类 | 条数 | 覆盖 |
|---|---:|---|
| simplify | 80 | 多项式展开/因式分解、有理式约分、三角恒等式、对数/指数、根式、绝对值；30 条参数化 + 50 条独立形式 |
| derivative | 60 | 多项式、乘积、商、链式、三角、反三角、双曲、二阶到四阶 |
| integral | 100 | 多项式、指数、三角、反三角型、对数、有理分式、根式、双曲、分部积分 |
| solve | 60 | 一元一次、二次（有理/无理根）、三次、四次、分式、根式、指数、对数、绝对值 |
| **合计** | **300** | 单变量 `x`，实数解 |

## M2 参考用例

| 分类 | 条数 | 覆盖 |
|---|---:|---|
| equation | 4 | 两个精确实根、重根（二重）、无实根（复数 ±i）、仅数值解的三次方程 |
| graph | 5 | 抛物线根/极小值、`1/x` 的极点断线、三次曲线的三个根与极大/极小、两曲线交点、可去间断点 |
| **合计** | **9** | 直角坐标、实数域、每个图像带固定 `view` |

### 方程字段

```json
{
  "id": "M2-EQ-002",
  "category": "equation",
  "input": "x^2-2*x+1=0",
  "sympy_input": "x**2 - 2*x + 1",
  "equation": "x**2 - 2*x + 1",
  "solution_kind": "exact",
  "expected": ["1"],
  "root_multiplicity": [2],
  "expected_display": "{1} (double root)",
  "verification": {"method": "perfect-square+substitution", "discriminant": "0"}
}
```

- `solution_kind`：`exact`（精确实根）、`numeric`（仅数值解）、`no-real-root`（实数域无解）。
- `expected`：根列表，`sympy` 可解析字符串；`root_multiplicity` 与之一一对应。
- `no-real-root` 用 `complex_roots` 存复数根，`expected` 必须为空。
- 数值解只允许一个根，且 `verification.tolerance` 给出代入残差上限。

### 图像字段

```json
{
  "id": "M2-GR-002",
  "category": "graph",
  "input": "y=1/x",
  "sympy_input": "1/x",
  "view": {"xmin": "-2", "xmax": "2", "ymin": "-4", "ymax": "4"},
  "roots": [],
  "extrema": [],
  "discontinuities": [
    {"x": "0", "kind": "pole", "left_limit": "-infinity", "right_limit": "+infinity", "defined": false}
  ],
  "intersections": []
}
```

- 坐标均为 `sympy` 可解析字符串；`roots` / `extrema` / `intersections` 必须落在 `view` 内。
- `extrema.kind` 只允许 `minimum` / `maximum`。
- `discontinuities.kind`：`pole`（单侧或双侧极限发散）或 `removable`（两侧有限且相等，但该点无定义）。
- 两曲线交点用 `second_sympy_input` 给出第二条曲线。

## 判题规则

| 分类 | 判定 |
|---|---|
| simplify | `simplify(engine - expected) == 0`，或 5 个采样点数值等价（相对 `1e-25`） |
| derivative | `simplify(engine - expected) == 0`，或 5 点数值微分比对 |
| integral | `simplify(diff(engine) - input) == 0`；积分常数忽略 |
| solve | 根集合与 `expected` 相等（数值容差 `1e-30`），且每根代入原方程为 0 |
| M2 equation / exact | 每根代入为 0；`root_multiplicity` 用各阶导数验证；与新鲜 `solveset(..., Reals)` 根集一致；多项式重数之和等于次数 |
| M2 equation / numeric | 50 位精度代入残差不超过 `tolerance`；新鲜 `nroots` 的实根数与值一致；不得标成 `exact` |
| M2 equation / no-real-root | 实数根集为空；二次式判别式为负；存储的复数根代入为 0 |
| M2 graph | 根、极值、断点、交点分别用 `f=0`、`f'=0` 与 `f''` 符号、`singularities` 与单侧极限、`f=g` 复核；数量与 `view` 内的新鲜结果一致 |

引擎输出格式不统一时，先转成 sympy 可解析文本，再按上表判。不要按字符串比对。

## 答案怎么校验的

1. **化简**：`simplify(input - expected) == 0`；不成立时用 5 个采样点比较原式与答案（避开 `domain_exclusions`）。
2. **求导**：与 `diff(input)` 符号比较，并用 mpmath 数值微分在 5 个点复核。
3. **积分**：对答案求导应回到被积式；另用 mpmath 数值积分在区间上比对 `F(b)-F(a)`。
4. **解方程**：每个根代入原式为 0；再与一次新的 `sympy.solve` 根集合比对数量和值。
5. **M2 参考用例**：见上表；另外 `verify_cas.py` 会生成 9 个故意写错的副本（错根、丢重数、把数值解标成精确解、错极值、漏断点、错交点、把极点当可去间断点等），每个都必须被拒绝。任何一个没有被拒绝，脚本就失败。
6. `verify_cas.py` 从 JSON 重新做一遍上述检查，不读取生成时的内存状态。

## 已知边界

- CAS 只覆盖单变量、实数解；复数根、参数方程、方程组不在本批（M2/M3）。
- M2 只放 4 + 5 条代表用例，不是完整函数题库；极坐标、参数图、三维图不在本批。
- 图像用例只检查存储的 `view` 内；视口外不标注是产品行为，不是参考值缺失。
- 数值方程只覆盖一个实根的三次方程；多实根数值解、重根数值稳定性留给后续批次。
- 三角方程不进来：通解形式不唯一，判题会变成约定问题。
- 积分答案允许等价形式（如 `atan(x/2)/2` 与 `atan(x/2)/2 + C`），不允许只给数值近似。
- 部分积分 sympy 会给出复数对数形式；本批已筛掉，保留的答案都在实数域可验证。
- 题库不含题意文字，只有表达式；Backend 报告按 `id` 对应。

## 运行

```bash
python -I gen_cas_bank.py
python -I verify_cas.py
```

需要 Python 3.11、sympy 1.14.0、mpmath 1.3.0。生成结果确定性：同一版本下 `cases_sha256` 不变。CI 的 Linux job 固定同一组版本，并在 Swift 构建前运行 `verify_cas.py` 与输入顺序校验，所以这两组用例不再只靠本地手动跑。`verify_cas.py` 期望输出：

```text
OK: 300/300 verified; {"derivative": 60, "integral": 100, "simplify": 80, "solve": 60}
OK: 9/9 M2 reference cases verified; {"equation": 4, "graph": 5}; mutations 9/9 rejected
```

## SymEngine 求导桥接验证（Linux）

`verify_symengine_derivatives.py` 将真实桥接输出与本题库 60 道求导参考逐条用 SymPy 做符号等价检查，并单独记录桥接耗时。参考答案本身由 SymPy 生成；此报告不代表 300 题全部通过，也不证明 App 集成或 Apple 平台行为。报告里的内核修订号由构建者提供，脚本不能从二进制验证它。

以下命令需要 Linux、C++17 编译器、CMake、GMP、Swift、Python 及 SymPy，使用新的临时目录：

```bash
export PAPERCALC_CAS_DIR=/tmp/papercalc-symengine-repro
mkdir -p "$PAPERCALC_CAS_DIR/source" "$PAPERCALC_CAS_DIR/bridge"
curl -fsSL https://codeload.github.com/symengine/symengine/tar.gz/2f6f98537d0575b08f46a40b8065d145a23bc890 -o "$PAPERCALC_CAS_DIR/source.tar.gz"
printf '%s  %s\n' 4c6142d5bee7069b8d96c15c524e71857cd26d1e3639c1c71e8d1c612455cc4d "$PAPERCALC_CAS_DIR/source.tar.gz" | sha256sum -c -
tar -xzf "$PAPERCALC_CAS_DIR/source.tar.gz" -C "$PAPERCALC_CAS_DIR/source" --strip-components=1
cmake -S "$PAPERCALC_CAS_DIR/source" -B "$PAPERCALC_CAS_DIR/build" -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTS=OFF -DBUILD_BENCHMARKS=OFF -DBUILD_SHARED_LIBS=ON
cmake --build "$PAPERCALC_CAS_DIR/build" --parallel 3
export SYMENGINE_SOURCE_DIR="$PAPERCALC_CAS_DIR/source" SYMENGINE_BUILD_DIR="$PAPERCALC_CAS_DIR/build"
scripts/test-symengine-linux.sh
g++ -std=c++17 -Wall -Wextra -Werror -fPIC -shared -I Sources/SymEngineBridge/include -I "$SYMENGINE_SOURCE_DIR" -I "$SYMENGINE_BUILD_DIR" Sources/SymEngineBridge/SymEngineBridge.cpp -L "$SYMENGINE_BUILD_DIR/symengine" -Wl,-rpath,"$SYMENGINE_BUILD_DIR/symengine" -lsymengine -o "$PAPERCALC_CAS_DIR/bridge/libPaperCalcSymEngine.so"
python3 -I tests-spec/cas/verify_symengine_derivatives.py --bridge "$PAPERCALC_CAS_DIR/bridge/libPaperCalcSymEngine.so" --symengine-revision 2f6f98537d0575b08f46a40b8065d145a23bc890 --output "$PAPERCALC_CAS_DIR/derivative-report.json"
```

## 有界多项式展开参考检查

将当前 `SymEngineBridge.cpp` 编译为共享库后，运行：

```sh
python3 tests-spec/cas/verify_symengine_expansion.py --bridge /path/to/libPaperCalcSymEngine.so
```

脚本对 144 个有理系数单变量多项式调用真实展开桥接，并在 18 个不同有理点用 Python `Fraction` 根据输入构造公式计算参考值；SymPy 仅用于解析输出多项式和精确代入。输入和输出均为最多 16 次多项式，因此对每个受检题，17 个不同点一致即可确定多项式恒等；额外的分数点用于覆盖有理代入。该检查不覆盖所有多项式，也不证明非多项式或真实设备上的行为。

运行受限有理式加减题库对照（需 Swift、Python 和 SymPy）：

```sh
swiftc -parse-as-library Sources/MathEditorCore/*.swift \
  tests-spec/cas/RationalSumBankRunner.swift -o /tmp/papercalc-rational-sum-bank
python3 tests-spec/cas/verify_rational_sum_bank.py \
  --runner /tmp/papercalc-rational-sum-bank --output /tmp/papercalc-rational-sum-report.json
```

从原始题面筛选两个一次分母的分式加减，检查通分结果、参考答案和原分母乘积；其余题目标为跳过。题库参考和核对均使用 SymPy，不代表通用化简或设备验收。

运行周期性定义域三角题库对照（需 Swift、Python 和 SymPy）：

```sh
swiftc -parse-as-library Sources/MathEditorCore/*.swift \
  tests-spec/cas/TrigonometricDomainBankRunner.swift -o /tmp/papercalc-trig-domain-bank
python3 tests-spec/cas/verify_trigonometric_domain_bank.py \
  --runner /tmp/papercalc-trig-domain-bank --output /tmp/papercalc-trig-domain-report.json
```

固定映射四道原始题目，核对结果和原表达式的定义域条件，其余题目跳过。题库排除点元数据没有完整列出相关表达式的周期性禁区，验证以原表达式为准；参考答案和符号核对都使用 SymPy。

运行多项式因式分解题库对照（需 Swift、Python 和 SymPy）：

```sh
swiftc -parse-as-library Sources/MathEditorCore/*.swift \
  tests-spec/cas/PolynomialFactorBankRunner.swift -o /tmp/papercalc-polynomial-factor-bank
python3 tests-spec/cas/verify_polynomial_factor_bank.py \
  --runner /tmp/papercalc-polynomial-factor-bank --output /tmp/papercalc-polynomial-factor-report.json
```

固定选择五道题，验证结果等价和有理数范围内的因式是否可继续分解。部分分解单独标记；五道题退化为部分分解时检查失败。其他题跳过；题库和核对均使用 SymPy，不等于独立双来源或设备验收。

验证已归档的同一基线多入口汇总：

```sh
mkdir -p /tmp/papercalc-simplification-reports
tar -xzf tests-spec/cas/simplification-multi-entry-input-reports.tar.gz -C /tmp/papercalc-simplification-reports
python3 tests-spec/cas/merge_simplification_reports.py \
  --report-dir /tmp/papercalc-simplification-reports --revision d6dd190 \
  --output /tmp/papercalc-simplification-merged.json
cmp tests-spec/cas/simplification-multi-entry-batch-report.json /tmp/papercalc-simplification-merged.json
```

汇总严格核对题库哈希、完整题号和所有参与入口的状态；某入口失败或部分通过不会被其他通过覆盖。它合并分别运行的模型和桥接报告，不代表单一 App 入口、设备或性能验收。修订号由调用者提供。
