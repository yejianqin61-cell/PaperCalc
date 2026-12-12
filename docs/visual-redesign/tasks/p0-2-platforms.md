# P0-2 按 iOS 和 macOS 各检查一遍

## 1. 这个任务在哪

- **阶段 0 本机能证明界面代码可编译**。
- 推动 R-14 一条命令的本机门禁：抓住"iOS 能编、macOS 编不过"这类错误。
- 开始前：P0-1 桩模块。等它的：P0-4 门禁入口脚本。

## 2. 开发者需要知道的

**先读**

- `ios/project.yml` — 工程同时有 iOS 和 macOS 两个 App 目标
- `Sources/PaperCalcUI/Editor/MathEditorView.swift` — UIKit 和 AppKit 两条分支怎么写
- `.github/workflows/ci.yml` — CI 对 macOS 目标做了什么

**已经定了**

- iOS 专有接口只在 iOS 桩里声明，macOS 桩里没有（计划阶段 0）。
- 用编译开关模拟 `os(iOS)` / `os(macOS)`。

**边界和测试入口**

- 只改 `scripts/gate/`。入口同 P0-1 桩模块。

**运行**

- `python scripts/gate/gate.py --only typecheck`

**可能卡住**

- 改版前代码在 macOS 分支报错：先确认是桩缺声明，不是源码问题；确认不了就停下上报。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 给桩加平台开关：`fullScreenCover`、`navigationBarTitleDisplayMode`、触感反馈等只在 iOS 声明。
3. 让检查脚本跑两遍，分别定义 iOS 和 macOS 开关。
4. 改版前代码两遍都通过。
5. 插入一处无保护的 `fullScreenCover`，确认只有 macOS 变红，再撤掉。
6. 提交。

## 4. 测试用例

| 用例 | 输入 | 期望 | 入口 |
|---|---|---|---|
| 1 | 改版前源码 | 两个平台都通过 | `--only typecheck` |
| 2 | 无保护的 `fullScreenCover` | macOS 失败，iOS 通过 | 同上 |
