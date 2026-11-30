# Phase 2 首批任务书

日期：2026-11-30　基线：M1 开发计划 v0.1 Phase 2

目标：在 iOS 模拟器运行 App，通过 libbf 算出 `2^0.5` 的 40 位结果。

本批交付三项：固定并打包 libbf；增加数值计算门面和独立精度测试；在 App 展示实际计算结果并用 UI 测试验证。许可证清单、500 条数值回归和 300 题 CAS 报告留在后续批次，避免把框架接入与完整 CAS 适配混在同一 PR。

## 需求与验收

- R-4 基础运算打底：App 通过 libbf 完成 `2^0.5`。
- R-11 数值精度打底：40 位结果与独立十进制参考值相符。
- R-12 许可证合规：libbf 来源、版本、SHA-256、MIT 许可证已记录；完整依赖清单留后续批次。

## 任务

1. [T-P2-01](T-P2-01-libbf-xcframework.md)：固定官方源码包并生成 iOS Simulator 与 arm64 XCFramework。
2. [T-P2-02](T-P2-02-libbf-calc-engine.md)：封装 libbf 的幂运算入口，并先写红测再实现。
3. [T-P2-03](T-P2-03-ios-calculation-smoke.md)：在 iOS App 调用门面并验证可见的 40 位结果。

## 证明与边界

证明：macOS CI 构建 macOS、iOS Simulator 与 iOS arm64 XCFramework；MathSolverCore 测试核对独立参考值；iOS Simulator UI 测试确认 App 展示该值。

不在本批：完整算符表达式解析、M1 全运算、任务取消、500 条数值回归、300 题 CAS 引擎报告、完整第三方许可证清单。

来源：PaperCalc M1 开发计划 v0.1 Phase 2；libbf 官方页面 https://bellard.org/libbf/。固定包为 `libbf-2025-06-03.tar.gz`，gzip 原文件 SHA-256 为 `4B23394D67A4A3C3266A38B66831094523FFFB5D01974A5C05A0327B36B0A340`，许可证 MIT。

变更记录：2026-11-30 首批任务拆分。

CI 补充任务：本批 CI 发现的 Simulator `module.modulemap` 冲突由 [T-P2-04](T-P2-04-modulemap-conflict.md) 跟进。
