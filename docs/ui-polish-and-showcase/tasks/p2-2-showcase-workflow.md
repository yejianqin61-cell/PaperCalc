# Task Brief: p2-2-showcase-workflow

## 1. Where this task sits

- **Phase 2 — 洁净高光录屏与极速云端出片**，目标是在云端 Mac 生成 75–90 秒洁净无字幕高光录屏并抽帧验收通过。
- **本任务推进 R-5 洁净高光演示录屏与极速云端出片工作流**：新增带 XCFramework 缓存与 `ffmpeg` 自动裁切/双版本转码的独立工作流、拉取脚本与静态核验单测。
- **Starts after**：`p2-1-showcase-uitest`。**Waits on it**：`p2-3-cloud-run-audit`。

## 2. What the developer needs to know

**Read first**

- `.github/workflows/visual-demo.yml` — 现有录屏工作流结构、9:41 状态栏覆写与 `SIGINT` 安全封尾方式。
- `scripts/fetch-cloud-demo.py` — 既有云端产物触发、等待与下载 CLI 写法。
- `scripts/tests/test_visual_demo.py` — 既有工作流静态核验单测写法。

**Settled**

- 保持无字幕纯洁净画面，仅用 `ffmpeg` 自动裁切开头启动等待/结尾退出画面，并输出 `papercalc-showcase-hd.mp4`（原画 60fps/高码率）与 `papercalc-showcase-wechat.mp4`（微信直发版，体积 ≤15 MB）及关键时刻抽帧图。
- 仅手动触发（`workflow_dispatch`），不消耗日常 push 的 macOS 分钟数。

**Edges and seam**

- 新增 `.github/workflows/showcase-video.yml`、`scripts/fetch-showcase-video.py`、`scripts/tests/test_showcase_video.py`。
- Seam：Python `unittest` 静态核验 + 本机门禁 `rules`。

**Run**

- `python3 -m unittest discover -s scripts/tests`
- `python3 scripts/gate/gate.py --only rules`

**Unknowns**

- 云端 Mac 启动 App 前的时间取决于首次冷启动；可在测试启动进入主屏后记录一个时间戳文件 `/tmp/papercalc-showcase/start-epoch.txt`（或用视频开头前 4 秒静态黑/桌面帧裁剪 + `recordVideo` 在启动前极短延迟）确保精准去头去尾不误裁。

## 3. The workflow

1. 阅读第 2 节文件，用一句话复述任务。
2. 先写红测试 `scripts/tests/test_showcase_video.py`（核验工作流手动触发、缓存键、9:41 状态栏、`testShowcaseRecording` 目标、`SIGINT` 封尾、双版本 MP4 产物与拉取脚本接口）。
3. 编写 `.github/workflows/showcase-video.yml`（缓存 `.build/LibBF.xcframework` 与 `.build/SymEngine.xcframework`，安装/使用 `ffmpeg` 精准裁切并输出原画版与微信直发版 MP4 + 抽帧预览图）。
4. 编写 `scripts/fetch-showcase-video.py`。
5. 跑 `scripts/tests` 单测与门禁 `rules` 确认全绿。
6. 提交 commit。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | `showcase-video.yml` 静态结构检查 | 包含 `workflow_dispatch`、XCFramework `actions/cache`、9:41 状态栏、`testShowcaseRecording`、`SIGINT` 封尾、`ffmpeg` 裁切双版本产物 | `test_showcase_video.py` |
| 2 | `fetch-showcase-video.py --check` | 输出完整触发、监视与下载命令，退出码 0 | `test_showcase_video.py` |
| 3 | 门禁 `rules` | 0 问题 | `gate.py --only rules` |
