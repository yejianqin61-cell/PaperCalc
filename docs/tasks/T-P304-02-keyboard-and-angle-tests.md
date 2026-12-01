# T-P304-02 · 对齐键盘模型测试与屏幕接线角度单位测试

## 1. 任务位置

- **Phase 1 锁定矩阵页不可进入且测试分层准确**，目标是让模型层测试准确反映 M1 页面可达性与控件归属边界。
- **本任务推进 R-2 对齐键盘模型测试与编辑框上方角度单位测试边界**，修正 `KeyboardTests` 并将 DEG/RAD 测试归入 `PrototypeWiringTests`。
- **前置**：`恢复键盘状态与页签视图对 M1 锁定页的点击拦截和双向滑动越过`。**后续**：`执行本机编译与测试校验、编写阶段总结并更新 PR #10`。

## 2. 开发者须知

**先读**

- `docs/tasks/m1-p3-04-keyboard-pages.md` — 第 4 节验收用例表中用例 1–5 各自的预期与测试 seam 定义。
- `design/keyboard-v1/layout.md` — 第 15 行说明 DEG/RAD 固定在编辑框左上角而非键盘内部。
- `Tests/PaperCalcUITests/KeyboardTests.swift` — 现有 P3-04 用例 1–5 实现。
- `Tests/PaperCalcUITests/PrototypeWiringTests.swift` — `CalculatorScreenModel` 屏幕接线测试入口。

**已定**

- 用例 1–4 归属 `KeyboardTests` 模型层，用例 5（编辑框上方 DEG/RAD 切换）归属 `PrototypeWiringTests` 模型层（`docs/tasks/m1-p3-04-keyboard-pages.md:47-51`）。
- Windows 环境下的 XCTest 仅验证模型状态，严禁在测试命名、注释或说明中声称运行了真实 SwiftUI 手势或长按菜单（PM 指派）。

**边界与测试入口**

- 仅修改 `Tests/PaperCalcUITests/KeyboardTests.swift` 与 `Tests/PaperCalcUITests/PrototypeWiringTests.swift`。
- 测试入口：`KeyboardTests`（`KeyboardPage` / `KeyboardInteractionState`）与 `PrototypeWiringTests`（`CalculatorScreenModel`）。

**运行**

- `swift test --scratch-path C:\Temp\papercalc-p304-build --filter PaperCalcUITests`
- `swift test --scratch-path C:\Temp\papercalc-p304-build`

**未知与停点**

- 若迁移用例后任一现有测试套件出现回归失败，立即停止并核查失败断言后再提交。

## 3. 工作步骤

1. 阅读第 2 节并用一句话复述任务：修正 `KeyboardTests` 用例 1/2 对锁定矩阵页不可进入的断言，修正模型层注释表述，并将 DEG/RAD 模型测试移入 `PrototypeWiringTests`。
2. 更新 `KeyboardTests.testP304Case1` 与 `testP304Case2`：验证全部五页静态常驻行一致、四个可用页交互切换及常驻行可触发、点击矩阵·统计仍停留在原可用页。
3. 核查 `KeyboardTests` 中 `sin` 与 `log` 变体用例命名和注释，明确标注为 `KeyboardInteractionState` 模型层状态测试。
4. 将 `DEG/RAD` 模型切换与非键盘键位断言从 `KeyboardTests` 移至 `PrototypeWiringTests`。
5. 运行 `PaperCalcUITests` 及全量可运行包测试确认全绿。
6. 按约定身份提交测试修订。

## 4. 测试用例

| 用例 | 输入 | 预期 | 入口 |
|---|---|---|---|
| 1 | 检查 `KeyboardPage.allCases` 的 `allRows[5]` 与四个可用页 `visibleRows[5]` | 第 6 行均为 `["←", "→", "ANS", "⌫", "AC", "="]` 且槽位为 `row 5, col 0..5` | `KeyboardTests` |
| 2 | 在微积分页点击 `矩阵·统计` 页签 | `selectedPage` 保持 `.calculus`，未进入 `.matrixStats` | `KeyboardTests` |
| 3 | 模型层触发 `sin` 与 `log` 变体状态 | 分别暴露 `["sin⁻¹", "sinh", "sinh⁻¹"]` 与 `["ln", "logₐ", "log₂"]`，选择后发出对应标识 | `KeyboardTests` |
| 4 | 调用 `CalculatorScreenModel.toggleAngleUnit()` 两次并扫描键盘五页键面 | `visibleAngleUnitText` 依次为 `DEG → RAD → DEG`，且键盘五页均不含 `DEG`/`RAD` 键 | `PrototypeWiringTests` |
