# Linux 真实内核 Swift 测试

2026-12-06 · 基线 `410e952`

## 1. 本轮结果

**Linux 可运行真实 libbf 桥接上的五项 Swift 计算测试。**

| 变更 | 位置 | 状态 | 意义 |
|---|---|---|---|
| Swift 内核测试脚本 | `scripts/test-libbf-linux.sh` | 完成 | 复用现有 XCTest，5/5 通过 |
| Linux 持续集成 | `.github/workflows/ci.yml` | 进行中 | 已接入，等待远端运行 |

## 2. 验证结果

脚本校验固定版本 libbf 的源码摘要，编译真实桥接和 Swift 模块，运行现有五项测试。
Linux 本地 Swift 包测试 75/75 通过。脚本中的 XCTest 列表需要随测试方法增删同步维护。

## 3. 待完成

- 远端 CI 尚未运行。Apple 平台构建、模拟器和真机验证仍待执行。
- 根式复合表达式及其他科学运算仍待接入。
