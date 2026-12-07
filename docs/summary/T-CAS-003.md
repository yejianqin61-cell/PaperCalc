# T-CAS-003：不定积分题库的单项式子集实测

新增 Swift 运行器，通过结构化公式直接调用项目 `PolynomialAntiderivative`；验证脚本从 100 道积分题中选择 x⁰ 至 x¹⁰，使用 SymPy 对返回原函数求导，核对被积式及与参考答案的差为常数。

Linux x86_64、Swift 6.0.3、SymPy 1.14.0 实测 11 条通过、0 条失败、89 条跳过；11 次单轮接口调用的 p95 约 1.32 ms。故意返回 `0 + C` 的错误运行器使 11 条全部失败。逐题结果见 [报告](../../tests-spec/cas/polynomial-antiderivative-bank-report.json)，复现命令见 [CAS 题库说明](../../tests-spec/cas/README.md)。

本次只验证选中的单项式模型接口，不证明其他积分题或界面输入通过；参考答案和符号比较均使用 SymPy，非独立双来源。单轮小样本耗时不代表设备性能或发布验收。
