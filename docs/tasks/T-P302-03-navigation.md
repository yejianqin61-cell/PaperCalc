# T-P302-03：实现跨格导航并完成回归

## 1. 位置
- **Phase 1 删除、包裹和导航在核心模型中可重放**：按书写顺序移动光标。
- 本任务完成左右移动、能力清单及完整回归。
- 开始前：T-P302-01、T-P302-02 已提交；后续 P3-03 撤销重做依赖此模型。

## 2. 开发者需要知道

**先读**
- `tests-spec/input-order/SPEC.md` — §4.4、§4.6。
- `tests-spec/input-order/report_executable_subset.py` — runnable 能力报告。
- `.github/workflows/ci.yml` — Linux、macOS/iOS 检查矩阵。

**已定**：operatorAutoExit 默认 false；根格边界不越界；只按 fixture 更新能力支持。
**边界与 seam**：通过 `input(_:)` 和现有 CI；不改 CI 覆盖、键盘或 UI。
**运行**：`swift test --filter MathEditorCoreTests`；`swift build`。
**未知**：运行器若无法表达 fixture 的节点或设置，补齐解码，不删用例。

## 3. 工作步骤

1. 重述导航和验收范围，产出确认。
2. 逐例实现 IO-007、011、061、072–076 与 auto-exit，产出导航行为。
3. 更新能力报告并运行包、Python 和平台回归，产出验证记录。

## 4. 用例

| 用例 | 输入 | 预期 | Seam |
|---|---|---|---|
| 分数导航 | IO-007、061、072–073 | 光标按分子/分母书写顺序跨越 | `input(_:)` replay |
| 幂导航 | IO-011、076 | 指数末尾右移到结构之后 | `input(_:)` replay |
| 根格边界 | IO-074–075 | 光标不越界并可在根格内左右移动 | `input(_:)` replay |
