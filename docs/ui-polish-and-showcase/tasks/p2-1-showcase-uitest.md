# Task Brief: p2-1-showcase-uitest

## 1. Where this task sits

- **Phase 2 — 洁净高光录屏与极速云端出片**，目标是在云端 Mac 生成 75–90 秒洁净无字幕高光录屏并抽帧验收通过。
- **本任务推进 R-5 洁净高光演示录屏与极速云端出片工作流**：新增节奏紧凑、观赏性强的 `testShowcaseRecording` UI 用例，覆盖六大核心卖点。
- **Starts after**：Phase 1 全量门禁通过。**Waits on it**：`p2-2-showcase-workflow`、`p2-3-cloud-run-audit`。

## 2. What the developer needs to know

**Read first**

- `ios/PaperCalcAppUITests/VisualBaselineUITests.swift` — 既有 `testVisualWalkthroughRecording` 与通用交互辅助函数。
- `Sources/PaperCalcUI/App/MatrixCalculatorView.swift` — 新版二维网格矩阵输入与标识。
- `Sources/PaperCalcUI/Components/RecentHistoryList.swift` — 横向最近历史芯片条标识 `recent-history-row`。

**Settled**

- 视频保持完全洁净（不加任何字幕或浮层），启动参数沿用 `--clean-demo`。
- 不改动既有 `testVisualBaselineScreenshots` 与 `testVisualWalkthroughRecording`。
- 禁止在 Swift 文件名或代码中出现 `Demo` / `Prototype`（门禁 `leftover_name_problems`）。

**Edges and seam**

- 仅修改 `ios/PaperCalcAppUITests/VisualBaselineUITests.swift`。
- Seam：本机门禁 `rules` + `typecheck`（编译 `PaperCalcAppUITests`），以及云端 Mac `xcodebuild test-without-building`。

**Run**

- `python3 scripts/gate/gate.py --only rules --only typecheck`

**Unknowns**

- 云端模拟器高负载下按键响应可能略有延迟，需要保留 `tapEqualsForResult` 的重试与元素等待，避免漏击。

## 3. The workflow

1. 阅读第 2 节文件，用一句话复述任务。
2. 在 `VisualBaselineUITests.swift` 新增 `testShowcaseRecording`：
   - 场景 1：纸面输入 `3/(x+1)` 展示分数自动吸收；再算 `1/3 + 1/6 = 1/2` 与精确值/小数切换。
   - 场景 2：`√8` 计算与精确值/小数切换。
   - 场景 3：`3 +` 触发算前诊断，点一键修复补全得 `4`。
   - 场景 4：`x² − 5x + 6 = 0` 求解并展开「解方程详解」步骤。
   - 场景 5：打开工具目录 → 进入二维网格矩阵页快速计算 2×2 矩阵；随后绘制 `x³ − 3x` 全屏函数图像并缩放/复位。
   - 场景 6：打开历史面板查看紧凑列表、点最近历史芯片一键回填、进设置切换原生深色模式回主屏收尾。
3. 跑 `rules` 与 `typecheck`。
4. 提交 commit。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | 新增 `testShowcaseRecording` | `rules` 0 问题（无禁用词、无 `scrollViews.firstMatch`） | `gate.py --only rules` |
| 2 | iOS/macOS 桩编译 `PaperCalcAppUITests` | 0 编译错误 | `gate.py --only typecheck` |
| 3 | 云端 iPhone Pro 模拟器执行 `testShowcaseRecording` | 退出码 0，全程流畅无卡死 | `showcase-video.yml` |
