# T-P3INT-05：消除 UI 测试长按变体选择器歧义并补充对数插入断言

## 1. 任务位置

- **Phase 2 消除长按变体选择器歧义并跑通 Phase 3 录屏**，目标是让模拟器界面测试精确点击弹出菜单中的带底对数变体并跑通全部键盘与结构化格子录屏断言。
- **本任务推进 R-5 消除长按变体菜单与函数页同标签按键的界面测试选择器碰撞、R-3 为 Phase 3 拉取请求启用 macOS 构建与 iOS 模拟器交互测试并保留既有检查、R-4 维持隔离工作树与本机提交身份，完成本机与远端校验且保持 PR 未合并**。
- **前置任务**：Phase 1 已合入 `main` 与 PR #10（`b60465e`），Linux 与 macOS 前 11 步全部通过。**等待本任务**：测试复核新 CI 全绿后交 PM 决策合并。

## 2. 开发者须知

**先读**

- `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` — `variantButton(_:)` 当前谓词写法及 `logₐ` 长按选择后的断言序列。
- `Sources/PaperCalcUI/Keyboard/KeyboardView.swift` — 键盘键 `key-<label>` 与上下文菜单项 `variant-<variant>` 的无障碍标识定义。
- `Sources/PaperCalcUI/Keyboard/KeyboardModel.swift` — `函数` 页同时存在独立 `logₐ` 键与 `log` 长按变体 `logₐ` 的布局事实。
- `docs/tasks/m1-p3-main-integration-plan.md` — Phase 2 证明目标与不改产品行为的边界。

**已定**

- CI Run `46562811199`（macOS job `142354299108`）已证实上下文菜单按钮暴露 `variant-sin⁻¹` 等 `variant-*` 标识，而 `label == title OR identifier == variant-<title>` 的 `.firstMatch` 在 `logₐ` 上命中底层 `key-logₐ` 键导致仅关闭菜单未插入节点。
- 只修改测试选择器与断言，不改动 `Sources/` 任何产品代码，也不削弱五页签、锁定页禁用与左右滑跳过、常驻行、`sin`/`log` 长按菜单、`xⁿ`/`x²`/`√`/`ⁿ√`、`|x|` 幽灵闭合及 `∫`/`Σ`/`d/dx` 既有覆盖。
- 沿用隔离工作树 `PaperCalc-m1-p3-integration` 与本机 `Ye Jianqin` Git 身份推送 PR #11，绝不触碰主工作树 `PaperCalc` 未提交改动，保持 PR #11 开放不合并。

**边界与接口**

- 仅修改 `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` 及对应计划、任务书与阶段总结文档。
- 测试入口：`PaperCalcAppUITests/testPhase3KeyboardAndStructuredCells`（macOS CI 第 12 步）与本机 Swift 包测试套件。

**运行**

- `swift test --scratch-path C:\Temp\papercalc-p3-int-build`
- `powershell -ExecutionPolicy Bypass -File scripts/test-linux.ps1`
- `python -I tests-spec/input-order/validate_input_order_cases.py`

**未知**

- 若收窄为 `variant-*` 标识后远端模拟器点选 `variant-logₐ` 仍出现空公式诊断，则停止猜测并核查 `activateVariant` 到 `KeyMap.editorKey(for: "logₐ")` 的调用链上报。

## 3. 工作步骤

1. 阅读第 2 节并用一句话复述本任务：将 `PaperCalcAppUITests` 的变体查询改为仅按 `variant-<title>` 标识定位菜单项，补充 `logₐ` 非空插入断言且不改产品代码。
2. 在 `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` 将 `variantButton(_:)` 改为按 `variant-\(title)` 按钮标识查询，消除与 `函数` 页 `key-logₐ` 的同名碰撞。
3. 在点选 `variantButton("logₐ")` 并等待自动返回 `基础` 页后，先断言 `formula-diagnostic` 包含 `log`（非空 LaTeX 插入成功），再执行 `0:base@0`、`0:argument@0`、`0:argument@1` 及后续全部结构格断言。
4. 运行本机 Windows `swift test`、Linux `swift:6.0` 容器测试与 Python 参考题校验，确认 42 项单测与 81 条输入顺序用例零回归。
5. 以本机 `Ye Jianqin` 身份独立提交测试修复，随后更新 `docs/summary/2026-12-01-m1-phase3-main-integration.md` 为 `v0.2` 并提交。
6. 推送 `HEAD:feat/m1-p3-01-structured-cells` 更新 PR #11（保持 `OPEN` 不合并），核查主工作树未变动并检查新触发的 CI Run 链接与状态。

## 4. 验收用例

| 用例 | 输入 | 预期 | seam |
|---|---|---|---|
| 1 | `函数` 页长按 `key-sin` 与 `key-log` | `variant-sin⁻¹`、`variant-sinh`、`variant-sinh⁻¹` 与 `variant-ln`、`variant-logₐ`、`variant-log₂` 均按菜单标识命中 | `PaperCalcAppUITests` |
| 2 | 在 `log` 长按菜单点选 `variant-logₐ` 后依次按 `2`、`→`、`8` | 自动返回 `基础` 页（`key-2` 可见），诊断文本含 `log`，光标依次为 `0:base@0`、`0:argument@0`、`0:argument@1` | `PaperCalcAppUITests` |
| 3 | 继续执行 `xⁿ`、`x²`、`√`、`ⁿ√`、`|x|`+`)`、`∫`、`Σ`、`d/dx` 场景 | 全部既有页签、滑动、常驻行与结构格断言原样保留并通过，产出 `p3-01` 至 `p3-06` 截图与 `m1-p3-editor-demo.mp4` | `PaperCalcAppUITests` |
| 4 | 本机双环境执行 `swift test` 与参考题校验 | Windows 与 Linux 各 42 项包测试及 Python 校验全部通过，产品源码零改动 | SwiftPM / XCTest |
