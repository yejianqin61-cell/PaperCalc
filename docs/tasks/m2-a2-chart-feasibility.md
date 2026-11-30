# Phase A / A2 · iOS 18 函数图像交互验证

## 1. 位置

- Phase A 先证实所选技术能在 iPhone 上工作；本任务推进 R-2 函数绘图、R-4 离线与平台。
- 在模拟器用 Swift Charts 展示 `y=x²−1`，验证拖动缩放与间断点。
- 前置：`main` 的 iOS 原型。后续：Phase C 接真实公式与求根标注。

## 2. 开发者须知

**先读**

- `docs/m2-equations-graphs-plan.md` — Phase A 目标与边界。
- `ios/project.yml` — 当前原型声明 iOS 17，正式版本决策尚未变更。
- `Sources/PaperCalcUI/App/CalculatorScreen.swift` — 可从哪里打开独立演示。
- `design/editor-visual-spec.md` — 已有界面语言。
- 桌面项目 `02-技术选型调研.md` §6 — Charts `LinePlot` 选型。

**已定**

- 采用系统 Swift Charts `LinePlot`，验证在 iOS 18 模拟器运行；不加入图表第三方依赖。来源：技术选型 §6。
- 演示图像使用固定函数，不假装已接编辑器；不全局上调 M1 最低系统版本。来源：计划 Phase A、R-4。
- 函数断点应断线，不跨过不可定义区连接。来源：计划 R-2。

**边界与测试入口**

- 独立分支；只加可打开的图像演示和必要的视口状态。入口是 iOS 18 模拟器交互。
- 不接 `MathIR`、不加入求根/极值/交点算法、不重做计算器主屏。

**运行**

- 按仓库 CI 生成 iOS 工程，在 iOS 18 模拟器执行 `xcodebuild -project ios/PaperCalcApp.xcodeproj -scheme PaperCalcApp -sdk iphonesimulator -configuration Debug build CODE_SIGNING_ALLOWED=NO`。
- 运行现有 UI 测试；附模拟器录像或连续截图及机型、系统版本。

**未知与停点**

- 若 iOS 17 编译目标不能引用 `LinePlot`，仅在 iOS 18 条件下隔离演示；若隔离不成立，停止并报 PM 决定版本策略。
- 若手势与 Charts 自带交互冲突，记录可复现步骤，不改用自绘 Canvas。

## 3. 执行

1. 阅读第 2 节，复述这是固定函数的 iOS 18 Charts 验证。
2. 加入可打开的 `y=x²−1` 图像演示，先保证图像可见。
3. 加入最小视口状态与拖动缩放交互，记录屏幕范围。
4. 加入含间断点的固定函数，确认曲线在断点处断开。
5. 跑模拟器构建和现有 UI 测试，留截图或录像。
6. 提交独立 commit 和 PR，记录平台限制与是否可沿用 Charts。

## 4. 测试用例

| 用例 | 输入 | 期望 | 入口 |
|---|---|---|---|
| 1 | `y=x²−1`，视口 `[-2,2]` | 曲线过 `(0,-1)`、`(-1,0)`、`(1,0)` | 模拟器 |
| 2 | 左右拖动视口 | 横轴范围与图像同步移动 | 模拟器 |
| 3 | 缩放视口 | 可见范围变化，曲线仍过正确坐标 | 模拟器 |
| 4 | `y=1/x`，视口跨 0 | `x=0` 处断线 | 模拟器 |

坐标期望由代入函数式独立计算；图像仅作技术验证，不代表已实现通用绘图。
