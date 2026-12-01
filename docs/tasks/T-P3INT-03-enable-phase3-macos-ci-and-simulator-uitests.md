# T-P3INT-03：启用 Phase 3 分支 macOS 流水线并新增键盘与结构化格子模拟器 UI 测试

## 1. 任务位置

- **Phase 1 面向 main 跑通 Phase 3 键盘与结构化格子双端集成**，目标是 PR #11 面向 `main` 无冲突地同时承载五分页键盘与结构化格子并通过双端检查。
- **本任务推进 R-3 为 Phase 3 拉取请求启用 macOS 构建与 iOS 模拟器交互测试并保留既有检查**：让 CI 在 Phase 3 PR 上实际执行 macOS 包测试、iOS 模拟器测试及新增的 P3-04 + P3-01 端到端录屏用例。
- **前置任务**：`接通应用层 Phase 3 结构键转发并补齐 SwiftMath 新格子渲染与覆盖层几何解析`。**等待本任务**：`完成本机双环境与参考题校验、产出阶段总结并将 PR #11 基线切至 main 推送复核`。

## 2. 开发者须知

**先读**
- `.github/workflows/ci.yml` — 当前 `linux` 与 `macos` 作业触发条件、模拟器启动与录屏上传配置。
- `Sources/PaperCalcUI/Keyboard/KeyboardView.swift` — 五分页页签栏、拖拽手势、长按上下文菜单与角度按钮。
- `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` — 现有 Phase 1/2 竖切、libbf 与 M2 A2 图像模拟器 UI 测试。

**已定**
- PRD §5.1 与 §5.2：五页签顺序为 `基础 / 函数 / 微积分 / 矩阵·统计 / 变量`，M1 下 `矩阵·统计` 禁用且左右滑自动越过；常驻行 `← → ANS ⌫ AC =` 位置不变；`sin` 与 `log` 提供长按变体菜单；编辑框上方 `DEG / RAD` 点击切换。
- 必须完整保留现有 Linux 参考题校验、Swift 6 容器测试、`libbf` 与 `SymEngine` 构建、`PaperCalcUI`、`MathSolverCoreTests`、原型竖切与 M2 A2 图像录屏步骤。

**边界与接口**
- 修改 `KeyboardView.swift`、`PaperCalcAppUITests.swift` 与 `.github/workflows/ci.yml`；不修改 `ios/project.yml` 已对齐的 `arm64` 模拟器架构配置。
- 测试入口：`PaperCalcAppUITests`（Xcode iOS Simulator UI 测试套件）与 GitHub Actions `macos` 作业。

**运行**
- `swift test --scratch-path C:\Temp\papercalc-p3-int-build`
- `python -c "import yaml, pathlib; yaml.safe_load(pathlib.Path('.github/workflows/ci.yml').read_text(encoding='utf-8'))"`

**未知**
- iOS `UIContextMenu` 菜单项在不同系统小版本可能以标题或 `accessibilityIdentifier` 暴露；UI 测试查询须同时匹配 `label` 与 `variant-<label>`，若菜单未弹出则停止并依据模拟器截图排查。

## 3. 工作步骤

1. 阅读第 2 节并用一句话复述本任务目标。
2. 在 `KeyboardView.swift` 为键盘主容器补充 `.contentShape(Rectangle())` 与 `keyboard-view` 无障碍标识，使微积分页与变量页空白键槽区域也能稳定响应水平滑动手势。
3. 在 `PaperCalcAppUITests.swift` 新增 `testPhase3KeyboardAndStructuredCells`，实测并截图：编辑框上方 `DEG/RAD` 切换、五页签存在与 `矩阵·统计` 禁用、从 `微积分` 左滑越过锁定页到 `变量` 再右滑返回、常驻行存在性、`sin` 与 `log` 长按菜单及点选 `logₐ` 输入 `log₂ 8`、以及 `xⁿ`、`x²`、`ⁿ√` 次数格移动、`|x|` 幽灵闭合、`∫`、`Σ`、`d/dx` 格子顺序。
4. 在 `.github/workflows/ci.yml` 扩展 `macos.if` 覆盖 `feat/m1-p3` 与 `fix/m1-p3` 前缀分支，在原型竖切步骤跳过新增用例，并新增独立的 Phase 3 模拟器 UI 录屏步骤（产出 `m1-p3-editor-demo.mp4` 并纳入制品上传）。
5. 校验 YAML 语法与本机 Swift 编译测试。
6. 使用本机 Git 身份提交改动。

## 4. 验收用例

| 用例 | 输入 | 预期 | seam |
|---|---|---|---|
| 1 | Phase 3 分支触发 `pull_request` 事件 | GitHub Actions 同时启动 `linux` 与 `macos` 作业，不再跳过 `macos` | `.github/workflows/ci.yml` |
| 2 | 模拟器点击 `angle-unit-button`、点按页签并在 `keyboard-view` 左右滑 | `DEG ↔ RAD` 切换；`tab-矩阵·统计` 禁用；`微积分 ↔ 变量` 双向滑动越过锁定页 | `PaperCalcAppUITests` |
| 3 | 模拟器长按 `key-sin` 与 `key-log` 并选择 `logₐ` 后输入 `2, →, 8` | 弹出对应变体项；选择 `logₐ` 后 `formula-diagnostic` 依次经 `0:base@0` 到 `0:argument@1` | `PaperCalcAppUITests` |
| 4 | 模拟器依次输入 `xⁿ`、`x²`、`ⁿ√`（含 `←` 进次数格）、`|x|`+`)`、`∫`、`Σ`、`d/dx` | `formula-diagnostic` 光标路径与槽位位置同 SPEC §4.2 一致且全程无崩溃 | `PaperCalcAppUITests` |
