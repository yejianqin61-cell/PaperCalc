# P1A-2 截图基线与演示走查 UI 测试

## 1. 这个任务在哪

- **阶段 1A 截图与演示工作流**。
- **本任务落地 R-12 有截图基线供对比和演示、R-13 演示测试脚本**。
- **前置**：P1A-1。**等它的**：P1A-3 云端工作流。

## 2. 开发者需要知道的

**先读**

- `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` — 现有截图保存方式与工具页打开辅助函数。
- `06-视觉改版开发计划.md` §5 — 演示录屏的逐步操作与停顿节奏。
- `docs/visual-redesign/error-ledger.md` E-7 — 主屏 `√8` 精确结果为 `√8`，可切换小数。

**已定**

- 在 `ios/PaperCalcAppUITests/VisualBaselineUITests.swift` 新增两条测试：
  - `testVisualBaselineScreenshots`：依次截主屏分数结果、键盘其余三页、分组工具页、矩阵样板页、历史面板、全屏函数图像、设置页共 9 张 PNG。
  - `testVisualWalkthroughRecording`：按第 5 节脚本操作并每步停顿 1–2 秒，覆盖后缀吸分子、分数精确/小数切换、根号、角度单位切换、算前检验一键填入修复、最近历史点回、结果长按菜单、键盘翻页、二次方程与详解、矩阵计算、全屏函数图像缩放复位、历史面板、设置切深色模式。
- 常规 CI 的 `macos` 垂直切片步骤跳过 `VisualBaselineUITests`，由专用工作流按需单独调用。

**运行**

- `python scripts/gate/gate.py --only rules --only typecheck`
