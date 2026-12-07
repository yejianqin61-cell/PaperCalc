# libbf 平方根入口

2026-12-06 · 基线 `65e3147`

## 1. 本轮结果

**真实 libbf 平方根入口可计算 40 位结果，参考题回归 28/28 通过。**

| 变更 | 位置 | 状态 | 意义 |
|---|---|---|---|
| 原生平方根桥接和 Swift API | `d51e0e4` | 完成 | 可直接计算 √2 等非有理平方根 |
| 真实内核参考题 | `tests-spec/numeric/verify_libbf_power.py` | 完成 | 幂与平方根共 89/89 通过 |
| Apple 平台测试 | `Tests/MathSolverCoreTests/CalcEngineTests.swift` | 进行中 | 已添加用例，等待 Xcode 执行 |

## 2. 验证口径

Linux 编译现有 C 桥接和固定版本 libbf。平方根覆盖正常值、负数和非法输入。
Swift 包全量测试 72/72 通过。Linux 包配置不包含 MathSolverCore。

## 3. 待完成

- 平方根入口尚未连接编辑器的预览与结果显示。
- 需要在 Apple 平台执行新增 Swift 测试，确认模拟器与真机构建。
