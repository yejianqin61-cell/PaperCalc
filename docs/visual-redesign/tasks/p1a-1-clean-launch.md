# P1A-1 干净的演示启动参数

## 1. 这个任务在哪

- **阶段 1A 截图与演示工作流**，目标是云端恢复后一条命令拿到全套截图和演示视频。
- **本任务落地 R-13 在 Windows 上也能看到运行效果** 的干净演示模式。
- **前置**：阶段 6 完成。**等它的**：P1A-2 截图与演示测试。

## 2. 开发者需要知道的

**先读**

- `ios/PaperCalcApp/PaperCalcApp.swift` — 现有 `--dark-mode` 与 `--engine-demo` 启动参数。
- `Sources/PaperCalcUI/App/CalculatorScreen.swift`、`Sources/PaperCalcUI/Graph/GraphView.swift` — `--ui-diagnostics` 调试探针。
- `scripts/gate/rules.py` — Swift 源码命名不能含首字母大写的 `Demo` 或 `Prototype`。

**已定**

- 新增启动参数 `--clean-demo`：启动时清空应用支持目录下的历史、待恢复日志与变量文件，重置角度与外观偏好，并强制关闭 `--ui-diagnostics` 与 `--engine-demo` 调试视图。
- 参数解析和清理逻辑抽到跨平台纯 Swift 类型 `PresentationLaunchOptions`，在 Linux 单元测试里直接验证。

**运行**

- `python scripts/gate/gate.py --filter PresentationLaunchOptionsTests`
