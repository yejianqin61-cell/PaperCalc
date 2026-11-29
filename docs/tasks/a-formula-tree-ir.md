# Task A — 公式树与 IR 草案

## 1. 所在阶段

- Phase 1 编辑器原型：让公式树、光标与 IR 有可评审的边界。
- 本任务产出 `docs/ir-draft.md` 与最小 Swift 数据模型。
- 前置：无。后续：MathEditorCore 的编辑操作。

## 2. 开发者须知

**先读**
- `../01-PRD-产品需求.md` — §5.1 输入规则。
- `../04-开发计划.md` — Phase 1 范围。
- `Package.swift` — 包的构建入口。

**已定**
- 公式是树，光标由格子路径和位置组成。
- 本轮仅数字、变量、分数、函数与括号。
- IR 只定义草案，不连接计算内核。

**边界**
- 修改纯 Swift `MathEditorCore` 与 `docs/ir-draft.md`。
- 不做 UI、删除、撤销或计算。

**运行**
- `swift test`
- `swift build`

**未知**
- Swift for Windows 若安装或构建失败，保留原始错误并停止依赖它的验证。

## 3. 工作步骤

1. 阅读本节并复述任务：定义核心树和可审阅 IR。
2. 为树节点、光标路径与 IR 写独立草案。
3. 实现最小公共类型，确保可序列化数据边界清楚。
4. 执行 `swift build`。
5. 提交 `feat(core): define formula tree and ir draft`。

## 4. 验收用例

| 用例 | 输入 | 预期 | 边界 |
|---|---|---|---|
| 1 | 路径 `[fraction, denominator]`，位置 2 | 光标可表示分母末尾 | Cursor |
| 2 | 分数节点与 IR 转换 | 保留 numerator、denominator 两格 | IR 草案 |
