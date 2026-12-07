# T-CAS-051：同一基线多入口化简回归

日期：2026-12-07；本次运行的源码基线为本地 `d6dd1901a0586fc1e6d989251c14022982b0584e`。执行前后已确认 `Sources` 与题库文件相对该提交没有已跟踪改动；修订号由运行者提供，不从二进制反推。

重新构建真实 SymEngine 展开桥接及八个 Swift 模型运行器，连续运行十项化简题核验。汇总 80 题通过、0 部分、0 失败、0 跳过；任何一个参与核验失败或部分通过都不会被另一入口的通过掩盖。逐题和来源见[汇总报告](../../tests-spec/cas/simplification-multi-entry-batch-report.json)，十份原始报告见[归档](../../tests-spec/cas/simplification-multi-entry-input-reports.tar.gz)。归档已解压重算，输出与汇总报告逐字节一致；伪造失败后汇总器能识别失败。

环境为 Linux x86_64、Swift 6.0.3、SymPy 1.14.0、mpmath 1.3.0。SymEngine 使用本地构建目录，来源压缩包 SHA-256 为 `4c6142d5bee7069b8d96c15c524e71857cd26d1e3639c1c71e8d1c612455cc4d`；该哈希与项目记录的源码包一致，但未独立证明现有构建目录的来源或构建参数。部分题库参考及核验共用 SymPy。

这是同一源码基线下的多入口模型/桥接批次，不是单一 App 入口实测；没有统一逐题耗时、设备 p95、Apple SDK 或真机结果，不能视为交付验收。GitHub Actions 尚未验证本次批次。
