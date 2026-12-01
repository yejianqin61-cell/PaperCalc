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
- PRD §5.2：常驻行各键在所有页面同一位置；顺序以 `design/keyboard-v1/layout.md` 的 `← → ANS ⌫ AC =` 为准。
- PRD §5.2：sin 长按显示 `sin⁻¹ / sinh / sinh⁻¹`；log 长按显示 `ln / logₐ / log₂`；DEG/RAD 状态可点切换。

**边界与接口**
- 使用现有 `PaperCalcUI` 键盘视图与 `KeyboardTests` seam；不改核心数学行为。
- `Package.swift` 没有 App target；iOS App shell 在 `ios/project.yml`，由 macOS CI 构建。Windows 的 `KeyboardTests` 仅验证模型状态，长按菜单和滑动手势仍需 macOS 模拟器交互验收。

**运行**
- `swift test --filter PaperCalcUITests`
- `swift build`

**未知**
- 左右滑切换属于本任务；长按时长沿用平台默认值。若设计稿与 §5.2 的无障碍标签不一致，停止并请设计/PM 定案。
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
| 1 | 点击或左右滑切页面 | 五个页签名称依次为 PRD 名称；四个 M1 可用页可切换，矩阵·统计页签置灰且不可进入 | `KeyboardTests` 模型层；手势由模拟器 UI 验收 |
| 2 | 在任一页查看常驻行 | `← → ANS ⌫ AC =` 均存在 | `KeyboardTests` |
| 3 | 长按 sin | 模型暴露 `sin⁻¹`、`sinh`、`sinh⁻¹`；模拟器显示可选菜单 | `KeyboardTests` 模型层；菜单由模拟器 UI 验收 |
| 4 | 长按 log | 模型暴露 `ln`、`logₐ`、`log₂`；模拟器显示可选菜单 | `KeyboardTests` 模型层；菜单由模拟器 UI 验收 |
| 5 | 点击编辑框上方 DEG/RAD 控件 | 可见状态在两值间切换；该控件不属于键盘 | `PrototypeWiringTests` 模型层；控件由模拟器 UI 验收 |
