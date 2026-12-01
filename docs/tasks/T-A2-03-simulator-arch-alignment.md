# T-A2-03 · 对齐 iOS 模拟器构建架构与原生框架切片

## 1. 位置

- **Phase 2 对齐模拟器架构并跑通两组录屏**，目标是让模拟器所有构建与 UI 测试入口统一以 `arm64` 链接原生框架并跑通两组演示录屏。
- **本任务推进 R-4 对齐 iOS 模拟器构建架构与原生框架切片、R-2 保留 libbf 计算链与 A2 图像演示两组检查和 UI 用例、R-3 维持隔离工作树与本机提交身份并推送 PR #8**。
- **前置**：Phase 1 已合入 `main`（`78e2ded`）并通过包测试。**后续**：PM 复核全绿 CI 后决定合并 PR #8。

## 2. 开发者须知

**先读**

- `ios/project.yml` — `PaperCalcApp` 与 `PaperCalcAppUITests` 的工程级与目标级构建设置位置。
- `.github/workflows/ci.yml` — 步骤 8–11 中模拟器构建与两组 UI 录屏测试各自使用的目标参数。
- `scripts/build-libbf-xcframework.sh` — `LibBF.xcframework` 模拟器切片仅构建 `arm64` 的事实依据。
- `scripts/build-symengine-xcframework.sh` — `SymEngine.xcframework` 模拟器切片仅构建 `arm64` 的事实依据。

**已定**

- `LibBF.xcframework` 与 `SymEngine.xcframework` 的模拟器切片均固定为 `arm64`，不额外扩建 `x86_64` 切片（`scripts/build-libbf-xcframework.sh`、`scripts/build-symengine-xcframework.sh`）。
- 完整保留 `prototype-demo.mp4` 与 `m2-a2-chart-demo.mp4` 两组录屏及全部 4 条 UI 测试用例（`docs/tasks/m2-a2-main-merge-plan.md`）。
- 全程在隔离工作树 `PaperCalc-m2-a2` 以本机默认 `Ye Jianqin` 身份提交推送，不覆盖身份配置，不合并 PR #8（PM 指派）。

**边界与测试入口**

- 仅调整 `ios/project.yml` 与 `.github/workflows/ci.yml` 的模拟器架构与目标参数，不改业务源码或原生库编译脚本。
- 测试入口：本机输入顺序校验、Linux Swift 6 容器测试与远端 macOS 模拟器构建及两组 UI 录屏步骤。

**运行**

- `python -I tests-spec/input-order/validate_input_order_cases.py`
- `docker run --rm -v "${PWD}:/workspace" -w /workspace swift:6.0 bash -lc "swift build && swift test"`
- `xcodebuild -project ios/PaperCalcApp.xcodeproj -scheme PaperCalcApp -destination "platform=iOS Simulator,id=$SIM_UDID" -configuration Debug build CODE_SIGNING_ALLOWED=NO`

**未知与停点**

- 若排除模拟器 `x86_64` 后 `xcodegen` 生成异常，或两组 UI 录屏中任一断言在模拟器失败，立即停止猜测并按首个错误日志定位上报。

## 3. 执行

1. 阅读第 2 节，一句话复述任务：让 `PaperCalcApp` 工程与 CI 模拟器步骤统一只构建 `arm64`，消除 `x86_64` 链接错误并跑通两组录屏测试。
2. 记录红色基线：CI run `46384084549`（macOS job `141729958532`）步骤 10 因 `-sdk iphonesimulator` 触发 `x86_64` 链接失败，步骤 11 被跳过。
3. 在 `ios/project.yml` 工程级 `settings.base` 加入 `"EXCLUDED_ARCHS[sdk=iphonesimulator*]": x86_64`，覆盖 `-sdk iphonesimulator`、通用模拟器与指定设备三种调用入口。
4. 在 `.github/workflows/ci.yml` 步骤 10 将预构建命令改为传入 `-destination "platform=iOS Simulator,id=${{ steps.sim.outputs.udid }}"`，与步骤 8、9、10、11 的测试目标完全一致。
5. 运行本机输入顺序校验与 Linux Swift 6 容器测试确认无回归，分别提交计划/任务书与工程构建修复。
6. 按 `easy-summary` 更新阶段总结并提交，推送 `feat/a2-chart-feasibility` 后核验 PR #8 的远端 CI。

## 4. 测试用例

| 用例 | 输入 | 期望 | 入口 |
|---|---|---|---|
| 1 | 模拟器构建 `PaperCalcApp`（指定设备或通用模拟器） | 仅构建链接 `arm64`，无 `x86_64` 架构不匹配错误 | `PaperCalcApp.xcodeproj` |
| 2 | CI 步骤 10 首组模拟器 UI 录屏 | `2^0.5` 显示 `1.414213562373095048801688724209698078570`，`3/(x+1)` 通过并产出 `prototype-demo.mp4` | macOS CI |
| 3 | CI 步骤 11 A2 图像模拟器 UI 录屏 | `y=x²−1` 根坐标、拖动缩放与 `y=1/x` 断线通过，产出 `m2-a2-chart-demo.mp4` | macOS CI |
| 4 | Linux 参考题与跨平台包测试 | `verify_cas.py`、81 条输入顺序校验与 23 项 Swift 单测全部通过 | Linux CI / 本机容器 |
