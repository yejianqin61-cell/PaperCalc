# P5-2 设置页

## 1. 这个任务在哪

- **阶段 5 历史、设置、图像**，目标是三个页面像正式产品。
- **本任务落地 R-8 历史页和设置页做成原生样式** 的设置部分。
- **前置**：无。**等它的**：阶段 6 的改名。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/App/CalculatorScreen.swift` 的 `settingsMenu` — 现在只能改精度。
- `Sources/PaperCalcUI/App/AbsorbAnimator.swift` 里 `precisionDefaultsKey`、`angleDefaultsKey` — 精度和角度已经会保存。
- `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` 里 `calculation-precision` — 两条用例靠它改精度。

**已定**

- 设置页三组：计算（角度单位、显示精度 10 到 30 位）、外观（跟随系统、浅色、深色）、关于（名称、版本）。
- 工具栏齿轮打开设置页，标识 `settings-open`；`calculation-precision` 挂到页内的精度选择上，辅助功能值仍是“N 位有效数字”。
- 外观存在 `UserDefaults` 的 `PaperCalc.appearance`，读到不认识的值按跟随系统。

**边界与接缝**

- 接缝：`AppearancePreference`（`title`、`load(from:)`、`save(to:)`），放 `Sources/PaperCalcUI/Display/AppearancePreference.swift`。
- 视图放 `Sources/PaperCalcUI/App/SettingsView.swift`。不改颜色资源。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.AppearancePreferenceTests`
- `python scripts/gate/gate.py --only typecheck --only rules`

**会卡的地方**

- 如果精度或角度需要换一种存法，停下来报告。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 写外观设置测试，跑一次确认失败。
3. 写 `AppearancePreference`。
4. 写设置页，换掉齿轮菜单，在主屏根上套外观。
5. 改两条 UI 测试里改精度的步骤，不改断言。
6. 跑门禁，提交。

## 4. 测试用例

| 输入 | 期望 |
|---|---|
| 全部选项的名字 | 跟随系统、浅色、深色 |
| 空白存储读取 | 跟随系统 |
| 存深色后从同一存储重新读 | 深色 |
| 存储里是 `neon` | 跟随系统 |
