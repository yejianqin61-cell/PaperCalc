# Phase 2 libbf 首批进展

窗口：2026-11-30　基线：M1 开发计划 v0.1 Phase 2

## 1. 概览

**本批 3 项代码已落地，验收待 CI。** 首条高精度计算路径已进入 App；macOS CI 需要验证 XCFramework、Swift 调用和模拟器 UI 测试。

| # | 变化 | 位置 | 类型 | 状态 | 对读者的意义 |
|---|---|---|---|---|---|
| C-1 | 固定 libbf 官方源码包及哈希 | `scripts/build-libbf-xcframework.sh` | 新增 | 进行中 | CI 需要验证三平台库构建 |
| C-2 | 增加 libbf 幂运算门面 | `Sources/MathSolverCore/` | 新增 | 进行中 | C 冒烟通过，Swift 集成待 CI |
| C-3 | App 启动时显示 libbf 结果 | `ios/PaperCalcApp/` | 新增 | 进行中 | 等待 iOS Simulator UI 测试确认 |

常规：增加 libbf MIT 许可证文本和独立的精度/UI 测试。

## 2. 变化的意义

本批把 libbf 引入到 Swift 调用路径，并让 App 展示 `2^0.5` 的 40 位结果。Windows 本机的 C 冒烟程序已与独立十进制参考值完全一致，但 iOS framework 和 App 测试仍需 macOS CI 证明。

## 3. 仍未完成

- iOS Simulator 的 XCFramework 构建与 UI 测试未运行，因此 App 端链路尚未验收。
- 300 题 CAS 引擎报告、500 条数值回归、任务取消和全量许可证清单未纳入首批；它们仍是 Phase 2 后续工作。

变更记录：2026-11-30 首批实现与本机 C 验证。
