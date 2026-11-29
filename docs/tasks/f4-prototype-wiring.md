# Task F4 — 原型串联：按键 → MathEditor → 画面，含 150ms 吸入动画

## 1. 所在阶段

- **Phase 1 编辑器原型**，目标：模拟器里输入"3 → 分数 → x+1"，60fps，光标在虚线格里移动。
- **本任务推进 R-1 验收**："3 → 分数 → x+1 在界面上 60fps 完成""吸入有 150ms 动画"。
- **前置**：F1、F2、F3 完成；Backend 的 Task B 完成。**后续等它**：演示录屏。

## 2. 开发者须知

**先读**
- `design/editor-demo.html` — 动画时序的参照（50ms 琥珀闪 + 100ms 飞入）。
- `design/editor-visual-spec.md` §4 — 吸入动画规则、动画期间按键排队。
- `Sources/MathEditorCore/MathEditor.swift` — `input(_:)` 之后读 `expression` 与 `cursor`。
- `design/keyboard-v1/layout.md` — 键 → 键名映射。

**已定**
- 界面不判断"吸了什么"。是否发生吸入，靠对比按键前后的 `expression`：分数的分子内容等于按键前光标左侧的那段。动画只负责演示，不改结果。
- 动画总长 150ms，期间的按键排队到结束帧处理（spec §4）。
- 无障碍"减少动态效果"开启时只闪不飞。

**边界**
- 只写 App 壳和串联，目录 `Sources/PaperCalcUI/App/`。不加计算、历史、撤销。

**运行**（macOS / CI）
- `xcodebuild test -scheme PaperCalcUI -destination 'platform=iOS Simulator,name=iPhone 16'`
- 录屏：模拟器里按 `3`、`▭/▭`、`x`、`+`、`1`，保存 `design/prototype-demo.mp4`。

**未知**
- 按键后的 `expression` 与 `docs/ir-draft.md` 写的不同。**停下并升级**，不用界面补丁绕过。
- 帧率不到 60fps。先用 Instruments 记录耗时分布再报告，**不要**降低动画时长凑数。

## 3. 工作步骤

1. 读第 2 部分，用一句话复述任务。→ 一行复述。
2. 写红灯测试 1–3。→ 失败。
3. 建 `PaperCalcApp` 与 `CalculatorScreen`：上方 `MathEditorView`，下方 `KeyboardView`。→ 能启动。
4. 接线：`KeyboardView.onKey` → `KeyMap` → `MathEditor.input` → 刷新 `EditorSnapshot`。→ 测试 1、2 绿。
5. 做吸入动画与按键排队。→ 测试 3 绿。
6. 录屏并用 Instruments 记录一次 Time Profiler。→ 录屏文件 + 截图。
7. 跑第 2 部分命令，提交。→ 一个 commit。

## 4. 测试用例

| 用例 | 输入 | 期望 | 接缝 |
|---|---|---|---|
| 1 | 依次按 3、▭/▭ | 分子为 3，光标在分母（PRD §5.1 第 1 行） | `CalculatorScreen` 的 snapshot |
| 2 | 再按 x、+、1 | 分母为 x+1，光标在分母末尾 | 同上 |
| 3 | 按 3、▭/▭，动画期间立刻按 x | 动画 150ms 结束后 x 进入分母，不丢键 | `AbsorbAnimator` 队列 |
