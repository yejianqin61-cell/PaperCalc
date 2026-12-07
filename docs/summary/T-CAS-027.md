# T-CAS-027：高次分母约分题库对照

日期：2026-12-07。

从 80 道化简题按原始分子、分母筛选二至十六次分母且有非恒定公因式的题目，通过模型运行并用 SymPy 核对结果、参考答案和原分母表达式。筛出 3 题，3 通过、0 失败、77 跳过；逐题见[报告](../../tests-spec/cas/rational-polynomial-reduction-bank-report.json)。

Linux Swift 6.0.3 动态和静态编译运行均通过；伪造原分母后 3 题均被核验器拒绝。已接入 Linux CI 配置并解析 YAML，GitHub Actions 尚未运行。题库答案和核对均使用 SymPy，不是独立双来源；结果不代表通用化简或 Apple 设备验收。
