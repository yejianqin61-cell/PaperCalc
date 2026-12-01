# T-P304-03 · 验证构建与测试、编写阶段总结并更新 PR #10

## 1. 任务位置

- **Phase 1 锁定矩阵页不可进入且测试分层准确**，目标是以可复现构建与测试结果更新 PR #10 并如实披露未验证模拟器范围。
- **本任务推进 R-3 保留已实现变体及常驻行功能，验证构建测试并更新 PR #10**。
- **前置**：`恢复键盘状态与页签视图对 M1 锁定页的点击拦截和双向滑动越过` 与 `修正键盘分页与常驻行模型测试并将角度单位测试迁回屏幕接线测试` 已完成提交。**后续**：交由 PM 复核 PR #10。

## 2. 开发者须知

**先读**

- `docs/tasks/m1-p3-04-locked-page-fix-plan.md` — 本轮修复范围与验收证明要求。
- `docs/tasks/m1-p3-04-keyboard-pages.md` — Windows 模型层验证与 macOS 模拟器交互验收的边界说明。
- `.github/workflows/ci.yml` — 当前分支在远端 CI 自动覆盖范围与模拟器作业触发条件。

**已定**

- 所有 git 提交必须使用本机已配置的 `Ye Jianqin` 身份，禁止覆盖 `user.name` / `user.email` 或传入 `--author`（团队规范）。
- 保持 PR #8、PR #9、PR #10 全部处于 Open 状态，不执行合并（PM 指派）。
- 汇报与 PR 正文必须给出最新 SHA、原始验证命令及未验证的 iOS 模拟器范围（PM 指派）。

**边界与测试入口**

- 新增 `docs/summary/2026-12-01-m1-p3-04-locked-page-fix.md`，推送 `feat/m1-p3-04-keyboard-pages` 并更新 PR #10 描述，不改动其他分支或 PR。
- 测试入口：Windows 本机 `swift build` / `swift test`、Linux Swift 6 容器测试（若 Docker 可用）及 `gh pr view` 状态核验。

**运行**

- `swift build --scratch-path C:\Temp\papercalc-p304-build`
- `swift test --scratch-path C:\Temp\papercalc-p304-build --filter PaperCalcUITests`
- `powershell -ExecutionPolicy Bypass -File scripts/test-linux.ps1`

**未知与停点**

- 若本机或容器任一可运行测试失败，或 PR #8/#9/#10 状态异常，立即停止推送并如实上报错误详情。

## 3. 工作步骤

1. 阅读第 2 节并用一句话复述任务：完整运行构建与可运行测试，按 `easy-summary` 记录本轮变更与未验证范围，推送并更新 PR #10。
2. 运行 Windows 本机 `swift build` 与 `swift test`（含 `PaperCalcUITests` 与可运行目标），并在 Docker 可用时运行 `scripts/test-linux.ps1` 及输入顺序脚本校验。
3. 编写 `docs/summary/2026-12-01-m1-p3-04-locked-page-fix.md` 并以本机默认身份提交。
4. 推送 `feat/m1-p3-04-keyboard-pages` 到 `origin`，更新 PR #10 正文使其准确描述锁定页跳过规则、`PrototypeWiringTests` 分层与模拟器待验范围。
5. 核查 `gh pr list --state open` 确认 PR #8、#9、#10 均为 `OPEN`，记录最终 HEAD SHA 与原始命令输出。

## 4. 测试用例

| 用例 | 输入 | 预期 | 入口 |
|---|---|---|---|
| 1 | 执行 Windows `swift build` 与 `PaperCalcUITests` | 退出码为 0，`KeyboardTests` 与 `PrototypeWiringTests` 全部通过 | SwiftPM CLI |
| 2 | 执行跨平台全量包测试 | 退出码为 0，无回归失败 | `scripts/test-linux.ps1` / SwiftPM |
| 3 | 检查 Git 提交作者与开放 PR 列表 | 新提交作者为 `Ye Jianqin`，PR #8、#9、#10 均保持 `OPEN` | `git log` / `gh pr list` |
