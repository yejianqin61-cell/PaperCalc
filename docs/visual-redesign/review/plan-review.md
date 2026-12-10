# 执行计划对抗性审查（2026-12-10）

**结论：桩检查全绿，只说明代码在一套假接口上过得去，证明不了 Xcode 编得过，也证明不了验收达标。** 标"实测"的两条已在 `swift:6.0` 容器里复现。

## 一、桩检查漏掉的编译错误

| 漏掉什么 | 补救检查 |
|---|---|
| **实测**：`swiftc -typecheck` 遇到缺 `return`、初始化器漏赋值、Swift 6 数据竞争（sending）都退出 0，`-emit-sil` 才报错 | 类型检查阶段改用 `-emit-sil`，不用 `-typecheck` |
| **实测**：Linux 忽略 `@available(iOS 18, *)` 和 `unavailable`，系统版本和平台限制一律不拦 | 桩只声明 iOS 17 / macOS 14 有的接口；iOS 专有项（`.topBarLeading`、`.keyboardType`、触感）只放 iOS 分支 |
| 桩比真接口宽松或抄错签名。"报错改桩、不改源码"到改版阶段会把真错误放行 | 建负样本目录（标签写错、三目里混 `Material` 和 `Color`、`ViewBuilder` 里写 `for`），任何一个编过就红；阶段 0 之后改桩单独提交 |
| 没编到的代码：被删掉的 `#Preview`、UI 测试目标、AppKit 分支（若 macOS 轮次还能导入 UIKit） | `#Preview` 改写成函数照常编；两个平台分支各埋一个错误做自检；UI 测试补 XCUI 桩 |
| 模块边界：库和 App 混编会放过漏写的 `public`；`MathSolverCore` 在 Linux 不构建，手写桩会和真签名走样 | 库先单独出模块再编 App；用 `MathSolverCore` 真源码加 C 头文件编 |
| 真 SwiftUI 重载多：`CalculatorScreen.body` 挂了 17 个以上 `sheet`，桩里秒过，Xcode 可能报推断超时 | 限制单个 `body` 的行数，改版时拆子视图 |
| 资源和工程配置：`Color("拼错", bundle: .module)`、SF Symbol 名、图标、启动画面、`project.yml` | 脚本核对每个颜色名有浅深两套定义；图标 1024×1024 且浅色版无透明通道；`project.yml` 引用到这些资源 |
| Windows 检出是 CRLF，容器里的 `.sh` 会直接跑挂 | `.gitattributes` 固定 `*.sh eol=lf`，或不用 shell 脚本 |

## 二、最容易漏掉或假通过的验收

| 验收项 | 怎么假通过 | 补救检查 |
|---|---|---|
| 现有标识保留 | 标识还在，UI 测试照样挂：结果改数学排版后 `staticTexts["calculation-result"].label` 读不到值（同类引用二十多处）；历史排版后 `staticTexts["123+456"]` 消失；`formula-preview` 还在断言 LaTeX；`tab-矩阵·统计` 和靠空行的滑动手势随 R-4 消失 | 公式组件设 `accessibilityLabel(纯文本)` 和 `.isStaticText`；同一提交改 UI 测试；脚本核对 UI 测试引用的标识在源码里都找得到 |
| 上游验收被悄悄改弱 | R-2 丢了"空白 ≤80pt"；R-2、R-7 的"UI 测试通过"换成"标识在"；R-11 "不截断不重叠"变成"关键行可换行"；R-12 "生成截图"变成"列出截图"；R-9 丢了深色对比度；R-13 丢了"视频能播放" | 恢复原文，做不到的写"本期未验证"，不打勾 |
| 键 ≥44×44pt | 只断言键高常量，没算宽 | 遍历每页每行，按 375pt 屏宽算宽和高，且视图用同一个函数 |
| 深色看得清 | "颜色来自语义色"不等于看得清 | 从 colorset 文件算浅深两套对比度 ≥4.5:1 |
| 没有 Demo/Prototype | 和保留 `open-graph-demo-button` 直接冲突，最后不是规则放水就是标识被改 | 白名单只写这几个标识，其余（含 `com.papercalc.prototype`）全查 |
| 15 个功能齐全 | 只数目录条目，接错页面也过 | 目录项用枚举，打开页面的 `switch` 不写 `default` |
| 门禁单元测试 | P0-5 的 CI 任务只跑 `rules` 和 `typecheck`，门禁自己坏了没人知道 | CI 里加 `python -m unittest discover -s scripts/gate/tests` |

## 三、交付口径

账单恢复前，每项界面验收都注明"未经 Xcode 编译、未跑 UI 测试"。恢复后先跑通 `macos` 任务再合并。
