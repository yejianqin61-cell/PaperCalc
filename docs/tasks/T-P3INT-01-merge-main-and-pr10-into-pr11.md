# T-P3INT-01：合入最新主干与 PR #10 分支并消解重叠

## 1. 任务位置

- **Phase 1 面向 main 跑通 Phase 3 键盘与结构化格子双端集成**，目标是 PR #11 面向 `main` 无冲突地同时承载五分页键盘与结构化格子并通过双端检查。
- **本任务推进 R-1 整合 PR #10 与 PR #11 到面向 main 的单一可审查分支**：把 `origin/main`（`44f5b06`）和 `origin/docs/m1-phase3-input-rules`（`f00e6a7`）合入 PR #11 基线（`b4cff03`）。
- **前置任务**：无。**等待本任务**：`接通应用层 Phase 3 结构键转发并补齐 SwiftMath 新格子渲染与覆盖层几何解析`。

## 2. 开发者须知

**先读**
- `docs/tasks/m1-p3-main-integration-plan.md` — 集成范围与分支合并约束。
- `Sources/PaperCalcUI/App/CalculatorScreen.swift` — 主干图像验证入口与 PR #10 `AngleUnitButton` 重叠处。
- `Sources/PaperCalcUI/App/AbsorbAnimator.swift` — PR #11 结构节点文本序列化与 PR #10 角度状态属性重叠处。

**已定**
- PR #9 已通过 `44f5b06` 合入 `origin/main`，因此 `3f7cabb` 已是 `origin/main` 祖先；合入 `origin/main` 与 `origin/docs/m1-phase3-input-rules` 不会引入无关提交。
- 主工作树 `C:\Users\USER\Desktop\科学计算器项目\PaperCalc` 有未提交修改，禁止触碰；提交必须使用本机已配置的 `Ye Jianqin` 身份。

**边界与接口**
- 涉及 Git 分支合并及 `CalculatorScreen.swift`、`AbsorbAnimator.swift` 冲突消解；不改 `MathEditorCore` 输入语义。
- 测试入口：`git diff` 重叠核查与现有 `PaperCalcUITests`、`MathEditorCoreTests` 单测套件。

**运行**
- `swift test --scratch-path C:\Temp\papercalc-p3-int-build`
- `swift build --scratch-path C:\Temp\papercalc-p3-int-build`

**未知**
- 若合并后 `git log origin/main..HEAD` 出现非 PR #10、非 PR #11、非本轮计划的历史提交，立即停止并回报分支祖先异常。

## 3. 工作步骤

1. 阅读第 2 节并用一句话复述本任务目标。
2. 在隔离工作树执行 `git merge --no-commit origin/main`，核对并保留主干全部 CI、A2 图像与模拟器架构改动。
3. 继续整合 `origin/docs/m1-phase3-input-rules`（`f00e6a7`），在 `CalculatorScreen.swift` 同时保留 `AngleUnitButton` 与 `open-graph-demo-button`（含 `GraphDemoSheet`），在 `AbsorbAnimator.swift` 同时保留 `visibleAngleUnitText` 与新结构节点 `plainText`。
4. 运行 `swift build` 与 `swift test` 确认 Windows 可编译目标全部通过。
5. 核查 `git status` 与 `git log origin/main..HEAD` 确认无遗留冲突标记且无无关提交。
6. 使用本机 Git 身份提交合并结果。

## 4. 验收用例

| 用例 | 输入 | 预期 | seam |
|---|---|---|---|
| 1 | 检查合并后 `CalculatorScreen.topToolbar` | 同时包含 `AngleUnitButton`（`angle-unit-button`）与 `open-graph-demo-button` | `CalculatorScreen.swift` |
| 2 | 运行 `KeyboardTests` 与 `PrototypeWiringTests` | PR #10 新增五分页、锁定页越过、变体与角度切换用例全部通过 | `swift test` |
| 3 | 运行 `MathEditorCoreTests` | PR #11 结构化格子与前项吸收边界共 20 项单测及回放清单通过 | `swift test` |
