# Task C — 编辑器顺序单测

## 1. 所在阶段

- Phase 1 编辑器原型：锁定指定输入序列的可观察结果。
- 本任务覆盖分数、函数括号和空格状态。
- 前置：Task B。后续：前端集成和 Test bot 用例对照。

## 2. 开发者须知

**先读**
- `../01-PRD-产品需求.md` — §5.1 基本规则。
- `docs/tasks/b-editor-input.md` — 行为边界。
- `Sources/MathEditorCore/` — 对外输入接口。

**已定**
- 通过公开按键输入 API 验证树与光标。
- 已知期望来自 PRD §5.1 和 Phase 1 计划。
- 测试不能引入测试专用生产接口。

**边界**
- 修改 `Tests/MathEditorCoreTests/`。
- 不增加 PRD 未要求的行为。

**运行**
- `swift test`
- `swift build`

**未知**
- 若 Test bot 目录尚未出现，按 PRD 独立断言并记录对照缺口。

## 3. 工作步骤

1. 阅读本节并复述测试范围。
2. 用公开 API 编写 `3 → fraction → x+1` 用例。
3. 覆盖分数空格、sin 幽灵括号及 `)` 覆盖。
4. 执行 `swift test`。
5. 提交 `test(core): cover structured editor input`。

## 4. 验收用例

| 用例 | 输入 | 预期 | 边界 |
|---|---|---|---|
| 1 | `3`, fraction, `x+1` | `frac(3, x+1)`，光标在分母末尾 | Editor |
| 2 | fraction | 空分数，光标在分子 | Editor |
| 3 | sin, `x`, `)` | 一对已配对括号 | Editor |
| 4 | sin | 空参数标为缺内容，右括号幽灵 | Editor |
