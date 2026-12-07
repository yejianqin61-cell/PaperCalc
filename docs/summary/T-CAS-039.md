# T-CAS-039：有理式加减题库对照

日期：2026-12-07。

从原始题库筛选两个一次分母的分式加减，以 SymPy 核对模型结果、参考答案及原分母乘积。3 题通过、0 失败、77 跳过；逐题见[报告](../../tests-spec/cas/rational-sum-bank-report.json)。将三题的定义域条件伪造成恒真后，核验器全部拒绝。

Linux Swift 6.0.3 静态编译运行通过，CI 配置已更新但 GitHub Actions 尚未运行。题库答案和核对均使用 SymPy；本次并非统一 80 题运行，也未验证 Apple 设备。
