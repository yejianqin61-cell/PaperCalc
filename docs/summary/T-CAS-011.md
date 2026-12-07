# T-CAS-011：300 题已有证据盘点

日期：2026-12-07；本次为既有报告的静态核对，没有重新运行计算。

已核对下列五份报告中的 `cases_sha256` 与当前 `cas_cases.json` 文件 SHA-256 相同，结果记录数与各题类总数一致。

| 题类 | 已有记录 | 缺口 |
|---|---|---|
| 化简，80 题 | [有界多项式展开](../../tests-spec/cas/symengine-polynomial-expansion-bank-report.json) 11 题通过；[有理式约分](../../tests-spec/cas/rational-cancellation-bank-report.json) 19 题通过；[高次分母约分](T-CAS-027.md)另 3 题通过，[三角恒等式](T-CAS-030.md)另 10 题、[指数对数恒等式](T-CAS-033.md)另 8 题、[根式恒等式](T-CAS-035.md)另 7 题、[常数根式](T-CAS-037.md)另 4 题通过。七个报告按题目 ID 去重后共 62 题 | 其余 18 题没有上述七个入口的通过记录；报告来自不同批次 |
| 求导，60 题 | [SymEngine 桥接](../../tests-spec/cas/symengine-derivative-report-current.json) 60 题通过 | 需验证当前候选版本和 App 入口 |
| 积分，100 题 | [积分模型](../../tests-spec/cas/quadratic-root-antiderivative-bank-report.json) 100 题通过 | 模型结果不等于 SymEngine 积分能力，仍需设备和 App 入口验收 |
| 方程，60 题 | [SymEngine 桥接](../../tests-spec/cas/symengine-solve-report.json) 46 题通过、14 题跳过 | 其中两道对数题已有[指定区间数值验证](T-CAS-012.md)，三道有理方程示例已有[受限模型验证](T-CAS-013.md)，四道平方根方程示例已有[受限模型验证](T-CAS-017.md)，两道绝对值方程示例已有[受限模型验证](T-CAS-018.md)，两道整数指数方程示例已有[受限模型验证](T-CAS-019.md)，自然指数示例已有[受限模型验证](T-CAS-020.md)；[14 道跳过题模型联测](T-CAS-021.md)已按题库逐题核对，其中两道为区间数值近似；[12 道精确题](T-CAS-022.md)经过计算器模型提交，仍需统一候选版本和设备验收 |

这些报告来自不同入口与不同运行批次，不能合称一次 300 题实测、统一正确率或统一 p95。SymPy 同时参与题库参考和部分等价检查；既有报告的内核修订号由运行者提供，不能由此独立验证二进制来源。下一步需固定候选版本与入口，逐题记录成功、失败、跳过及耗时，再按计划完成选型评审。
