# 视觉改版进度（2026-12-30）

- **做到哪了**：《视觉改版执行计划》全部阶段与《UI 高级感打磨与洁净高光录屏》两阶段均已合入 `main`（`95656c9`），云端 Mac 高光录屏工作流（run `52770829360`）已实跑通过并拉回本地：原画版 `.build/showcase-demo/papercalc-showcase-hd.mp4`（5.5 MB）、微信直发版 `.build/showcase-demo/papercalc-showcase-wechat.mp4`（1.6 MB）及 6 张 Retina 审片关键帧。
- **下一步**：将洁净高光录屏发给老板评审，按反馈继续迭代或推进 M3 / 真机签名安装。
- **踩过的坑**：累计记录 42 条，其中 33 条已固化为自动检查。见 [错误台账](error-ledger.md)、[工程经验](engineering-notes.md) 和 [本轮总结](../ui-polish-and-showcase/summary.md)。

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
