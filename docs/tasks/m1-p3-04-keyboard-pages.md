# M1 P3-04：五分页键盘与长按变体

## 1. 任务位置

- Phase 3 编辑器全部输入规则：PRD §5.1 每条输入都能在 App 演示，模型单测覆盖率 ≥90%。
- 本任务实现分页、长按变体、常驻行和 DEG/RAD 状态展示。
- 开始前：结构键标识由 P3-01 确定；后续演示依赖 App 入口确认。

## 2. 开发者须知

**先读**
- `design/keyboard-v1/layout.md` — 当前键盘视觉与排布方案。
- `design/keyboard-v1/index.html` — 页面布局参考。
- `Tests/PaperCalcUITests/KeyboardTests.swift` — 当前 UI 测试 seam。
- `Package.swift` — UI library 与测试 target 配置。

**已定**
- PRD §5.2 页面为基础、函数、微积分、矩阵·统计、变量。
- PRD §5.2：常驻行 `← → 删除 AC =` 和 `ANS` 在所有页面同一位置。
- PRD §5.2：sin 长按显示 `sin⁻¹ / sinh / sinh⁻¹`；log 长按显示 `ln / logₐ / log₂`；DEG/RAD 状态可点切换。

**边界与接口**
- 使用现有 `PaperCalcUI` 键盘视图与 `KeyboardTests` seam；不改核心数学行为。
- 当前 `Package.swift` 没有 App target，只有 UI library 和 UI 测试 target；可以验证控件行为，但不能证明计划要求的 App 演示。

**运行**
- `swift test --filter PaperCalcUITests`
- `swift build`

**未知**
- 设计稿与 §5.2 若在页面滑动、长按时长或无障碍标签上不一致，停止并请设计/PM 定案。
- 若 UI tests 受当前宿主平台限制不能启动，报告具体命令和错误，不声称验收通过。

## 3. 工作步骤

1. 阅读本节并用一句话复述范围。
2. 核对现有键盘视图、测试查询标识与平台可运行性。
3. 为五个页面、常驻行、键变体和模式切换添加失败 UI 用例。
4. 实现页面切换、长按变体和共享常驻行。
5. 运行指定 UI 测试及构建。
6. 汇报无 App 演示入口的限制；完成可验证目标后提交。

## 4. 验收用例

| 用例 | 输入 | 预期 | seam |
|---|---|---|---|
| 1 | 切换页面标签 | 页面依次为五个 PRD 名称 | `KeyboardTests` |
| 2 | 在任一页查看常驻行 | `← → ANS ⌫ AC =` 均存在 | `KeyboardTests` |
| 3 | 查看 sin 键变体 | 暴露 `sin⁻¹`、`sinh`、`sinh⁻¹` | `KeyboardTests` |
| 4 | 查看 log 键变体 | 暴露 `ln`、`logₐ`、`log₂` | `KeyboardTests` |
| 5 | 点击 DEG/RAD | 可见状态在两值间切换 | `KeyboardTests` |
