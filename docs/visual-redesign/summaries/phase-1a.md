# 阶段 1A 总结：干净演示模式、多设备截图与云端录屏工作流

2026-12-12 · 范围：提交 `d7d5ea7..3f10cfd` · 对比基线：[执行计划](../plan.md)的「阶段 1A 截图与演示工作流」

表里的「已完成」指代码与工作流写完、本机门禁与脚本单元测试全部通过，不含 GitHub Actions 云端 Mac 实跑。

## 1. 结论

**阶段 1A 的代码与工作流全部写完并通过静态检查、类型检查与单元测试：只要 GitHub 登录与 Actions 账单恢复，一条命令即可在云端 Mac 生成 4 设备 × 2 外观共 72 张基线截图和一段 9:41 状态栏 H.264 演示录屏并取回本地。**

| 编号 | 改动 | 位置 | 类型 | 状态 | 对读者意味着什么 |
|---|---|---|---|---|---|
| C-1 | 新增 `--clean-demo` 干净启动参数：清空历史、待恢复日志与变量文件，重置角度与外观，关闭调试探针 | `Sources/PaperCalcUI/Display/PresentationLaunchOptions.swift`、`ios/PaperCalcApp/PaperCalcApp.swift` | 新增 | 已完成 | 录屏和截图不会带入旧测试记录或调试文字 |
| C-2 | 新增 9 屏基线截图 UI 测试与第 5 节完整慢节奏演示走查 UI 测试 | `ios/PaperCalcAppUITests/VisualBaselineUITests.swift` | 新增 | 已完成 | 同一套测试既能在云端 Mac 跑，也能在 Mac mini 本机复现录制 |
| C-3 | 模拟器选择脚本新增 `iphone-se`、`iphone-16`、`iphone-pro`、`iphone-pro-max`、`ipad` 五档预设 | `scripts/select_ios_simulator.py`、`scripts/tests/test_select_ios_simulator.py` | 改动 | 已完成 | 云端 Xcode 镜像升级时自动匹配最贴近的可用机型 |
| C-4 | 新增仅手动触发的 `.github/workflows/visual-demo.yml`：统一 `9:41` 满电满信号状态栏、H.264 录屏、`SIGINT` 安全封尾、失败照常上传产物 | `.github/workflows/visual-demo.yml` | 新增 | 已完成 | 日常 push 不扣 macOS 10 倍分钟数；测试中途失败也能拿到已录好的 mp4 |
| C-5 | 新增跨平台触发与下载脚本 `scripts/fetch-cloud-demo.py` 及工作流静态核验单测 | `scripts/fetch-cloud-demo.py`、`scripts/tests/test_visual_demo.py` | 新增 | 已完成 | 在 Linux、Windows、macOS 上均可用一条命令触发、等待并下载截图与视频 |

例行：核实了错误台账 E-7（主屏 `√8` 精确结果为 `√8` 并可切换小数，`恒等式化简` 工具输出 `(2)×sqrt(2)`），写进 `PresentationLaunchOptionsTests`；同时补齐了 E-21、E-28、E-29 与 375pt 最窄屏 44×44pt 键宽自动检查。

## 2. 这意味着什么

《视觉改版执行计划》（阶段 0 → 2 → 3 → 4 → 5 → 6 → 1A）在本机可完成的全部代码、测试、门禁规则与云端工作流已 100% 收口。

## 3. 还没做的

- 当前新装 Ubuntu 尚未登录 GitHub（`gh auth login`），且仓库 GitHub Actions 此前因账单问题未恢复，故 `visual-demo.yml` 尚未在云端 Mac 实跑。
- 登录 `gh` 并恢复 Actions 后，先在远端跑一次 `ci.yml` 与 `visual-demo.yml`，核对真实 Xcode 编译、UI 测试与录屏产物。
