# T-P2-03 在 iOS App 展示 libbf 计算结果

## 1. Where this task sits

- Phase 2 计算内核在 iOS 上跑通：模拟器 App 调用 libbf 并展示 `2^0.5`。
- 移动 R-4 基础运算打底与 R-11 数值精度打底的 App 调用证明。
- 开始前 T-P2-02 libbf 幂运算门面已通过单测；本任务完成后形成首条纵向链路。

## 2. What the developer needs to know

**Read first**

- `docs/tasks/phase2-batch1.md` — 目标与本批不包含项。
- `Sources/PaperCalcUI/App/CalculatorScreen.swift` — 现有屏幕布局与状态。
- `ios/PaperCalcApp/PaperCalcApp.swift` — App 入口。
- `ios/project.yml` — UI test target 与 scheme。

**Settled**

- 固定演示输入为 `2^0.5`；结果必须来自 `CalcEngine`，不硬编码显示值。
- 不把编辑器 IR 接入计算，不改变现有输入与预览行为（M1 Phase 2 边界）。
- CI 在 iOS Simulator 运行 App UI 测试，截图或测试日志保留作证据。

**Edges and seam**

- 增加独立计算演示区域及 UI 断言；不改键盘或编辑器状态模型。
- Seam：`PaperCalcAppUITests` 的启动后可访问结果标签。

**Run**

- `xcodebuild test -project ios/PaperCalcApp.xcodeproj -scheme PaperCalcApp -destination 'platform=iOS Simulator,name=iPhone 16'`
- `xcodebuild build -project ios/PaperCalcApp.xcodeproj -scheme PaperCalcApp -destination 'generic/platform=iOS Simulator'`。

**Unknowns**

- 若 SwiftPM framework 未被 App target 链接，先核对 scheme 构建日志；不能把 mock 或预置字符串当成功。

## 3. The workflow

1. 阅读第二部分并用一句话复述任务。
2. 先写 UI 测试，断言启动后结果区域呈现独立参考值。
3. 让 App 区域调用 `CalcEngine.power` 计算固定演示输入。
4. 运行 UI 测试并检查失败日志没有跳过或 mock 计算。
5. 在 CI 保存 iOS Simulator 测试结果与截图证据。
6. 提交本任务的独立 commit。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | App 启动 | 显示 `2^0.5` 计算结果 | UI 测试 |
| 2 | App 启动时计算出错 | 显示错误状态，不显示参考值冒充结果 | UI 测试 |
