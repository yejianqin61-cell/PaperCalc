# Phase A / A1 · 开源方程求解在 iPhone 上跑通

## 1. 位置

- Phase A 先证实所选技术能在 iPhone 上工作；目标是模拟器求解结果与图像演示均可复核。
- 本任务推进 R-1 方程求解、R-5 库与许可证，先证明真实开源内核可调用。
- 前置：`main` 的 Phase 1 原型。后续：Phase B 接 `MathIR` 与完整求解。

## 2. 开发者须知

**先读**

- `docs/m2-equations-graphs-plan.md` — Phase A 的边界和证明是什么。
- `Package.swift` — 当前包里有哪些实际依赖。
- `ios/project.yml` — iOS 构建入口和版本是多少。
- `Sources/MathEditorCore/MathEditor.swift` — `MathIR` 边界到哪里为止。
- 桌面项目 `02-技术选型调研.md` §4 — 为何首选 SymEngine，许可证条件是什么。

**已定**

- 用 SymEngine 的真实 iOS 构建验证；不得用手写二次公式冒充库集成。来源：技术选型 §4、计划 R-5。
- 桥接选用 SymEngine 已提供的 C 接口 `basic_solve_poly`，通过 CMake 编译静态库供 iOS target 链接；使用 `INTEGER_CLASS=boostmp` 并关闭 FLINT、ARB、MPFR。来源：SymEngine `CMakeLists.txt`、`symengine/cwrapper.h` 和技术选型 §4。
- Phase A 只做固定代表题的真实库调用，不接编辑器，也不声称支持任意方程。来源：计划 Phase A。
- 保持本机 Ye Jianqin 的 git 身份，不设置作者覆盖。来源：团队约定。

**边界与测试入口**

- 独立分支；只碰开源依赖的 iOS 构建、最小公开求解入口及其测试。测试入口是公开求解入口和 iOS 模拟器。
- 不改 UI，也不重写 CAS、求根算法；复用已有包结构。

**运行**

- `swift test`；`xcodebuild -project ios/PaperCalcApp.xcodeproj -scheme PaperCalcApp -sdk iphonesimulator -configuration Debug build CODE_SIGNING_ALLOWED=NO`（先按仓库 CI 生成工程）。
- 若本机无 Xcode，在 GitHub macOS CI 跑同一命令；报告 run 链接和模拟器架构。

**未知与停点**

- 先核对 SymEngine 仓库 LICENSE、整数后端和传递依赖；若无法满足闭源许可，停止集成并上报。
- 若 CMake 的 iOS 交叉编译或 C 接口桥接失败，先提交最小失败复现、配置和完整报错；不能仅因仓库没有 `Package.swift` 就停止，也不换成自研求解器。

## 3. 执行

1. 阅读第 2 节，复述本任务只验证真实库求解。
2. 用已知题写公开入口的失败测试，记录依赖与预期来源。
3. 用 CMake 的 `boostmp` 整数后端构建 SymEngine，调用已有 C 接口，让测试转绿。
4. 加入无实根和重根用例，逐例先红后绿。
5. 在 iOS 模拟器构建并调用，记录许可证、包尺寸与耗时。
6. 提交一个意图明确的 commit，开 PR，附测试与构建证据。

## 4. 测试用例

| 用例 | 输入 | 期望 | 入口 |
|---|---|---|---|
| 1 | `x²−5x+6=0` | 实根 2、3 | 公开求解入口 |
| 2 | `x²−2x+1=0` | 唯一实根 1 | 公开求解入口 |
| 3 | `x²+1=0`，实数模式 | 无实根，不能显示伪解 | 公开求解入口 |

预期由代入原方程独立核算；`x²+1` 对所有实数严格为正。
