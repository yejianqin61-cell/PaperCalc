# T-P2-02 增加 libbf 幂运算门面

## 1. Where this task sits

- Phase 2 计算内核在 iOS 上跑通：40 位 `2^0.5` 经真实 libbf 计算。
- 移动 R-4 基础运算打底与 R-11 数值精度打底中的幂运算路径。
- 开始前 T-P2-01 固定并打包 libbf 已完成；完成后供 T-P2-03 App 冒烟调用。

## 2. What the developer needs to know

**Read first**

- `docs/tasks/phase2-batch1.md` — 参考值和精度目标。
- `Sources/SymEngineBridge/include/SymEngineBridge.h` — C ABI 风格。
- `Tests/MathSolverCoreTests/SymEnginePolynomialSolverTests.swift` — 现有求解测试 seam。
- libbf `libbf.h` 与官方技术说明 — `bf_atof`、`bf_pow`、`bf_ftoa` API。

**Settled**

- 计算使用固定官方 libbf 包，来源与 hash 在批次任务书中记录。
- 本批 API 接收十进制底数、指数与有效数字位数；不做通用表达式解析。
- 精度按十进制有效位换算为至少 134 个二进制精度位，结果使用最近偶数舍入。

**Edges and seam**

- 增加 C 桥接及 `MathSolverCore` 公共门面，不改 UI 或 SymEngine 求根。
- Seam：`CalcEngine.power(base:exponent:precision:)` 单元测试，无新 seam。

**Run**

- `swift test --filter MathSolverCoreTests`（macOS framework 已生成）。
- `swift build`。

**Unknowns**

- libbf 的错误码或格式输出若与契约不符，保留最小输入和原始错误码后停止；不返回双精度近似值兜底。

## 3. The workflow

1. 阅读第二部分并用一句话复述任务。
2. 先为 `2` 的 `0.5` 次幂写失败测试，断言独立参考值 `1.41421356237309504880168872420969807857`。
3. 写 C 桥接，解析十进制输入并调用 libbf 幂运算。
4. 写 Swift 门面，将 libbf 错误映射为明确错误，不暴露 C 缓冲区。
5. 运行 MathSolverCore 测试和构建，确认至少 40 位有效数字与参考值一致。
6. 提交红测与实现为两个独立 commit。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | `2` 的 `0.5` 次幂，40 位 | `1.41421356237309504880168872420969807857` 前 40 位一致 | `CalcEngine.power` |
| 2 | `2` 的 `0.5` 次幂，低于最小精度 | 明确输入错误 | `CalcEngine.power` |
| 3 | 非法底数文本 | 明确解析错误，不崩溃 | `CalcEngine.power` |
