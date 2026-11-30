# T-A2-02 · 解决 PR #8 与 main 的合并冲突

## 1. 位置

- **Phase 1 合入主干并打通双链路验证**，目标是让 PR #8 消除冲突并同轮跑通 libbf 计算与 A2 图像两组检查。
- **本任务推进 R-1 消除 PR #8 与 main 的合并冲突、R-2 保留 libbf 计算链与 A2 图像演示两组检查和 UI 用例、R-3 维持隔离工作树与本机提交身份并推送 PR #8**。
- **前置**：`main` 已合入 PR #7（`b78f186`）。**后续**：PM 复核远端检查后决定合并 PR #8。

## 2. 开发者须知

**先读**

- `docs/m2-equations-graphs-plan.md` — Phase A 先证实所选技术能在 iPhone 上工作的目标与边界。
- `docs/tasks/m2-a2-chart-feasibility.md` — A2 固定函数图像验证的既有范围与四条用例。
- `.github/workflows/ci.yml` — 主干与本分支各自的 Linux 校验、XCFramework 构建和模拟器录屏步骤。
- `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` — 主干新增的 libbf 界面测试与本分支新增的图像手势测试。

**已定**

- 必须同时保留 Linux Python 参考题校验、libbf 与 SymEngine XCFramework 构建，以及 iOS 18 模拟器选择与两组 UI 录屏步骤（`docs/tasks/m2-a2-main-merge-plan.md`）。
- 必须同时保留 `testAppDisplaysLibBFPowerResult`、Phase 1 编辑器切片测试与 `testM2A2ChartFeasibilityCases`（`docs/tasks/m2-a2-main-merge-plan.md`）。
- 使用隔离工作树 `PaperCalc-m2-a2` 与本机已配置 `Ye Jianqin` 身份提交，不动主工作树，不合并 PR #8（PM 指派）。

**边界与测试入口**

- 只做 `origin/main` 合入与重叠配置整合，不改动计算内核、编辑器逻辑或固定函数绘图模型。
- 测试入口：本机输入用例脚本、Linux Swift 6 容器测试与 GitHub Actions 双平台流水线。

**运行**

- `python -I tests-spec/input-order/validate_input_order_cases.py`
- `docker run --rm -v "${PWD}:/workspace" -w /workspace swift:6.0 bash -lc "swift build && swift test"`
- `gh pr view 8 -R yejianqin61-cell/PaperCalc --json mergeable,mergeStateStatus`

**未知与停点**

- 若主屏顶部 `LibBFCalculationDemoView` 影响工具栏 `open-graph-demo-button` 点击导致模拟器 UI 测试失败，先定位失败日志再做最小修正；若涉及功能设计变更则停止并上报 PM。

## 3. 执行

1. 阅读第 2 节，一句话复述任务：在隔离工作树把 `origin/main` 合入 `feat/a2-chart-feasibility`，完整保留计算与图像两组 CI 步骤和 UI 用例。
2. 记录合并前冲突基线：PR #8 当前 `mergeable=CONFLICTING`，`.github/workflows/ci.yml` 存在内容冲突。
3. 执行 `git merge origin/main --no-commit`，整合 `.github/workflows/ci.yml` 并核对 `PaperCalcAppUITests.swift` 与应用入口文件。
4. 在本机执行输入顺序用例校验和 Linux Swift 6 容器构建与单测，确认通过。
5. 使用本机默认 Git 身份提交合并节点，再按 `easy-summary` 补齐合并总结并提交。
6. 推送分支更新 PR #8，核验 GitHub 可合并状态及 Linux、macOS 全部检查步骤。

## 4. 测试用例

| 用例 | 输入 | 期望 | 入口 |
|---|---|---|---|
| 1 | `git merge-tree` 与 PR #8 合并状态 | 无未解冲突，`mergeable` 变为 `MERGEABLE` | Git / GitHub PR |
| 2 | Linux 参考题校验与 Swift 6 包测试 | `verify_cas.py`、`validate_input_order_cases.py` 与 `swift test` 全过 | Linux CI / 本机容器 |
| 3 | macOS 包测试与模拟器框架测试 | `swift test`、`PaperCalcUI` 与 `MathSolverCoreTests` 全过 | macOS CI |
| 4 | 模拟器 libbf 与原型切片 UI 测试 | `2^0.5` 显示 `1.414213562373095048801688724209698078570`，`3/(x+1)` 明暗模式通过 | `PaperCalcAppUITests` |
| 5 | 模拟器 A2 函数图像 UI 测试 | `y=x²−1` 过 `(-1,0)`、`(0,-1)`、`(1,0)`，拖动缩放同步，`y=1/x` 在 `x=0` 断线 | `PaperCalcAppUITests` |
