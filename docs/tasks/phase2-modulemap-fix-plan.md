# Phase 2 CI 修复计划：XCFramework 模块映射冲突

2026-11-30 · v0.1 · 基线：`docs/tasks/phase2-batch1.md` 的 Phase 2 首批任务

结论：仅调整 libbf XCFramework 的模块映射输出。`LibBFBridge` 通过 C 头文件调用 libbf；Swift 代码只导入桥接模块。验收依赖 macOS CI。

## 1. Requirements

- R-1 避免 iOS Simulator 构建中两个 XCFramework 写入同一路径 — 来源：CI run 46343829370，macOS job 141601403490。
- R-2 保持 libbf C 桥接、macOS 测试和 iOS App 调用可用 — 来源：`docs/tasks/phase2-batch1.md`。
- R-3 按现有 Ye Jianqin 身份提交并推送 PR #7，不合并 — 来源：PM 指派。

## 2. Approach

### R-1 避免 iOS Simulator 构建中两个 XCFramework 写入同一路径

- Approach：让 LibBF XCFramework 不包含模块映射，避免与 SymEngine 模块映射争用 Xcode 的共享输出路径。
- Touches：原生依赖打包脚本。
- Test seam：现有 macOS CI 中的 SwiftPM iOS Simulator 测试构建。
- Acceptance： [ ] CI 不再报告重复 `include/module.modulemap`。
- Hard part：确认桥接仍能通过公开头文件编译并链接。

### R-2 保持 libbf C 桥接、macOS 测试和 iOS App 调用可用

- Approach：保留 libbf 头文件和静态库；继续从 `LibBFBridge` 的 C 源码直接包含头文件。
- Touches：libbf XCFramework 输出与现有桥接。
- Test seam：现有 macOS Swift package tests、iOS `MathSolverCoreTests`、App 演示步骤。
- Acceptance： [ ] macOS 测试通过 [ ] iOS solver tests 通过 [ ] App 演示步骤通过。
- Hard part：Windows 环境无法运行 Apple 构建工具，必须由 macOS CI 证明。

### R-3 按现有 Ye Jianqin 身份提交并推送 PR #7，不合并

- Approach：在隔离 worktree 提交修复和总结，再推送 PR 分支。
- Touches：PR #7 源分支。
- Test seam：Git 提交身份和 PR CI 状态。
- Acceptance： [ ] 提交作者使用现有配置身份 [ ] PR #7 更新且保持 Open。
- Hard part：CI 运行结果可能要求继续修复。

## 3. Phases

### Phase 1 — 移除重复模块映射输出

**Covers**: R-1 避免 iOS Simulator 构建中两个 XCFramework 写入同一路径，R-2 保持 libbf C 桥接、macOS 测试和 iOS App 调用可用，R-3 按现有 Ye Jianqin 身份提交并推送 PR #7，不合并。

**Goal**: PR #7 的 iOS Simulator 构建和完整计算链路 CI 通过。

**Tasks**

- 建立已失败 CI 日志作为红色基线
- 删除 LibBF XCFramework 中不需要的模块映射生成
- 提交、推送并核对所有指定 CI 步骤

**Proof**: 最新 CI 的 macOS Swift package tests、PaperCalcUI tests、MathSolverCoreTests 和 App 演示均通过，且无重复模块映射错误。

**Not here**: 合并 PR、改造 SymEngine 模块或增加 Swift 直接导入 libbf。
