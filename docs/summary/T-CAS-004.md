# T-CAS-004：线性函数不定积分题库实测

扩展结构化公式运行器和验证脚本，除 x⁰ 至 x¹⁰ 外，选择线性参数的 exp、sin、cos、sinh、cosh 题目；使用弧度制调用项目不定积分接口，并用 SymPy 求导核对被积式及参考原函数。

Linux x86_64、Swift 6.0.3、SymPy 1.14.0 实测 32 条通过、0 条失败、68 条跳过；单轮调用 p95 约 1.04 ms。故意返回 `0 + C` 的运行器使 32 条全部失败。逐题报告见 [实测结果](../../tests-spec/cas/function-antiderivative-bank-report.json)，复现命令见 [CAS 题库说明](../../tests-spec/cas/README.md)。

只覆盖所选单项式及线性函数模型，不代表其他积分题、角度制或界面输入通过。参考答案与比较均使用 SymPy；单轮小样本耗时不代表设备性能或发布验收。
