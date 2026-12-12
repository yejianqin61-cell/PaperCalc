# P1A-3 多设备截图与录屏手动工作流

## 1. 这个任务在哪

- **阶段 1A 截图与演示工作流**。
- **本任务落地 R-12 四种设备两种外观截图矩阵、R-13 云端 Mac 录屏上传**。
- **前置**：P1A-2。**等它的**：P1A-4 一键触发下载脚本。

## 2. 开发者需要知道的

**先读**

- `.github/workflows/ci.yml` 的 `macos` 任务 — 编译数学库、生成工程、录屏与 `kill -INT` 收尾。
- `scripts/select_ios_simulator.py` — 扩展设备预设（`iphone-se`、`iphone-16`、`iphone-pro`、`iphone-pro-max`、`ipad`）。

**已定**

- 工作流 `.github/workflows/visual-demo.yml` 仅设 `workflow_dispatch` 手动触发，避免日常推送消耗 macOS 额度。
- 每台模拟器启动后统一状态栏为 `9:41`、满电量、满信号。
- 演示测试在 `iphone-pro` 模拟器上以 H.264 录制 `visual-redesign-demo.mp4`；测试失败时仍发 `SIGINT` 正常封尾并上传产物（`if: always()`）。
- 截图测试覆盖 `iphone-se`、`iphone-16`、`iphone-pro-max`、`ipad` × `light`、`dark` 共 8 组目录。

**运行**

- `python -m unittest discover -s scripts/tests -p 'test_*.py'`
