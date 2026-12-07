# T-CAS-030：三角恒等式题库对照

日期：2026-12-07。

从 80 道化简题中筛选两类受限三角恒等式，以模型运行器输出及 SymPy 化简核对；10 题通过、0 失败、70 跳过。此为当时记录；[当前报告](../../tests-spec/cas/trigonometric-identity-bank-report.json)已按 [T-CAS-041](T-CAS-041.md) 扩展并重新运行。

Linux Swift 6.0.3 静态编译并运行通过；伪造结果后 10 题均被拒绝。Linux CI 已配置，YAML 和步骤顺序静态检查通过，GitHub Actions 尚未运行。题库参考和核对均使用 SymPy，不构成独立双来源；本次未验证 Apple 设备。
