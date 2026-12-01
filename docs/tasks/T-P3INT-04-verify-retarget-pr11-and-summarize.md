# T-P3INT-04：完成双环境校验、阶段总结并将 PR #11 切至 main 推送复核

## 1. 任务位置

- **Phase 1 面向 main 跑通 Phase 3 键盘与结构化格子双端集成**，目标是 PR #11 面向 `main` 无冲突地同时承载五分页键盘与结构化格子并通过双端检查。
- **本任务推进 R-4 维持隔离工作树与本机提交身份，完成本机与远端校验且保持 PR 未合并**：完成全部本机校验、阶段总结文档，将集成提交推送至 PR #11 分支并将其 base 切换为 `main`，随后核验 GitHub CI 全流程结果。
- **前置任务**：`启用 Phase 3 分支 macOS 流水线并新增键盘与结构化格子模拟器 UI 测试`。**等待本任务**：PM 合并验收。

## 2. 开发者须知

**先读**
- `docs/tasks/m1-p3-main-integration-plan.md` — 阶段证明要求与边界。
- `scripts/test-linux.ps1` — 官方 `swift:6.0` 容器构建与测试命令。
- `tests-spec/input-order/validate_input_order_cases.py` — 81 条输入顺序参考题校验脚本。
- `tests-spec/cas/verify_cas.py` — CAS 与 M2 参考题校验脚本。

**已定**
- 所有提交作者必须为本机配置的 `Ye Jianqin <yejianqin61@gmail.com>`，禁止覆盖 `user.name` / `user.email` 或使用 `--author`。
- PR #11（`feat/m1-p3-01-structured-cells`）base 改为 `main`，描述更新为涵盖 PR #10 与 PR #11 集成范围；严禁合并 PR。

**边界与接口**
- 产出 `docs/summary/2026-12-01-m1-phase3-main-integration.md`，更新远端 `feat/m1-p3-01-structured-cells` 与 PR #11 元信息。
- 测试入口：Windows `swift test`、Linux Docker `swift test`、Python 校验脚本与 GitHub Actions 流水线。

**运行**
- `swift test --scratch-path C:\Temp\papercalc-p3-int-build`
- `powershell -ExecutionPolicy Bypass -File scripts/test-linux.ps1`
- `python -I tests-spec/input-order/validate_input_order_cases.py`

**未知**
- 若远端 GitHub Actions `linux` 或 `macos` 任一步骤失败，必须拉取失败作业日志定位根因并继续修复，不得将失败或运行中状态谎报为已通过。

## 3. 工作步骤

1. 阅读第 2 节并用一句话复述本任务目标。
2. 运行本机 Windows `swift build` / `swift test`、Linux `swift:6.0` 容器测试及输入顺序与 CAS Python 校验脚本。
3. 核查主工作树 `PaperCalc` 未提交改动保持原样、隔离工作树 `PaperCalc-m1-p3-integration` 干净、`origin/main..HEAD` 无无关提交且作者身份正确。
4. 按 `easy-summary` 规范编写 `docs/summary/2026-12-01-m1-phase3-main-integration.md` 并提交。
5. 快进推送 `HEAD:feat/m1-p3-01-structured-cells`，执行 `gh pr edit 11 --base main` 更新标题与说明，核对 `mergeable` 状态与新建 CI run。
6. 检查远端 CI 状态与各步骤结论（若失败则读取日志修复），整理 PR 链接、头提交 SHA、CI run 及未验证边界回报 PM。

## 4. 验收用例

| 用例 | 输入 | 预期 | seam |
|---|---|---|---|
| 1 | 本机 Windows 与 Linux Swift 6 容器执行 `swift build && swift test` | 编译零错误，全部可运行包单测通过 | SwiftPM / XCTest |
| 2 | 运行 `validate_input_order_cases.py` 与 `verify_cas.py` | 81 条输入顺序用例及 CAS/M2 参考题校验通过 | Python 校验脚本 |
| 3 | 查询 `gh pr view 11 --json baseRefName,mergeable,state` 与 `git status` | `baseRefName == "main"`、`state == "OPEN"`、无冲突、隔离工作树干净且主工作树未变动 | Git / GitHub PR |
