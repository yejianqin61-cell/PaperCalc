# 视觉改版进度（2026-12-12）

- **做到哪了**：《视觉改版执行计划》全部阶段（阶段 0 → 2 → 3 → 4 → 5 → 6 → 1A）的代码、门禁规则与云端截图录屏工作流均已完成。全量本机门禁通过（1411 个 Swift 测试 0 失败、162 个门禁单测 0 失败、12 个脚本单测 0 失败），并且本机原生 Linux 已完整跑通 CI 里的 30+ 组数值/CAS 对照题库、`libbf` 原生 C 桥接（50 项测试）与 `SymEngine` 原生 C++ 集成（69 项测试）。
- **要你起床后做的两件事**：
  1. 在新装的 Ubuntu 终端执行 `gh auth login && gh auth setup-git` 登录 GitHub，随后在 `PaperCalc` 目录执行 `git push -u origin feat/visual-redesign` 推送本分支（当前新系统尚未配置私有仓库凭据）。
  2. 到 GitHub 的 Billing & plans 页面恢复 GitHub Actions，然后运行 `python scripts/fetch-cloud-demo.py --output-dir .build/cloud-demo` 触发云端 Mac 真实 Xcode 编译、UI 测试并下载全套基线截图和演示 mp4。
- **踩过的坑**：累计记录 34 条，其中 26 条已固化为自动检查（含本轮补齐的 E-7、E-21、E-28、E-29、E-30、固定字号、语义色与 ≥4.5:1 对比度、375pt 最窄屏 44×44pt 键宽检查，以及原生 Linux 工具链迁移中的新发现）。见 [错误台账](error-ledger.md) 和 [工程经验](engineering-notes.md)。

## 各阶段状态

按执行顺序排列。「代码完成」指代码、单元测试与本机三关门禁全部通过，待云端 Mac 或本机 Mac mini 完成真实 Xcode 编译与画面验收。

| 阶段 | 状态 | 证据 |
|---|---|---|
| 0 本机门禁 | 已完成 | 门禁三关全绿，新增无 Docker 时的原生 Linux Swift 6 执行支持，162 个门禁单测 0 失败。[总结](summaries/phase-0.md) |
| 2 新主屏 | 代码完成 | 全量门禁通过；结果过宽横向滚动包裹（E-28）已补齐门禁规则。[总结](summaries/phase-2.md) |
| 3 原生键盘 | 代码完成 | 全量门禁通过；375pt 最窄屏每页每行按键宽高 ≥44×44pt 已补齐自动测试。[总结](summaries/phase-3.md) |
| 4 工具页与统一模板 | 代码完成 | 全量门禁通过；符号页 `ToolFormulaPreview` 高度防撑破（E-21）已补齐门禁规则。[总结](summaries/phase-4.md) |
| 5 历史、设置、图像 | 代码完成 | 全量门禁通过；设置页精度展示（E-29）与旧命名残留拦截（E-30）已固化进门禁。[总结](summaries/phase-5.md) |
| 6 门面与适配 | 代码完成 | 三版 1024px 图标与启动底色、正式包名与类名、动态字体样式与键盘字号上限/减少动态效果、语义色对比度校验、`scripts/run-ios.sh` 与 `README.md` 全部通过门禁。[总结](summaries/phase-6.md) |
| 1A 截图与演示工作流 | 代码完成 | `--clean-demo` 干净启动模式、9 屏截图与完整演示走查 UI 测试、手动触发 `visual-demo.yml` 与 `scripts/fetch-cloud-demo.py` 通过静态核验与双平台类型检查。[总结](summaries/phase-1a.md) |

最近一次全量门禁通过：1411 个 Swift 测试 0 失败，规则 0 问题，iOS/macOS 双端桩类型检查及 14 个负样本检查全部通过。

完整计划见 [plan.md](plan.md)，原型图见 [prototype.png](../../design/visual-redesign/prototype.png)。
