# P4-1 功能目录模型

## 1. 这个任务在哪

- **阶段 4 工具页与统一模板**，目标是主屏一键进工具页，任一功能页外观一致。
- **本任务落地 R-6 功能入口一目了然** 的数据部分：有哪些功能、分在哪组、什么时候不能点。
- **前置**：无。**等它的**：P4-2 共用组件、P4-3 分组工具页。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/App/CalculatorScreen.swift` 的 `toolsMenu` — 现有 16 个入口叫什么、哪些带公式、哪些会置灰。
- `docs/visual-redesign/plan.md` 的 R-6 — 分组名和验收条目。

**已定**

- 分组与组内顺序：方程（方程组）；代数（多项式展开、因式分解、恒等式化简、有理式化简、复数）；微积分（有限点极限、零点级数、不定积分）；矩阵与向量（矩阵、向量）；统计与概率（统计、二项分布、几何分布）；换算（单位换算）；图像（函数图像）。
- 依赖当前公式的 8 个：多项式展开、因式分解、恒等式化简、有理式化简、有限点极限、零点级数、不定积分、函数图像。公式过复杂时只有它们不能点（现状）。
- 没有展开引擎时不列多项式展开（现状）。
- 功能名沿用旧菜单文字。

**边界与接缝**

- 新文件 `Sources/PaperCalcUI/Tools/ToolCatalog.swift`，不包在 `#if canImport(SwiftUI)` 里，Linux 测试要用。
- 接缝：`CalculatorTool`（`title`、`summary`、`symbolName`、`group`、`usesCurrentFormula`、`isEnabled(formulaTooComplex:)`）和 `ToolCatalog.sections(includingExpansion:)`，后者返回 `[ToolSection]`（`group`、`tools`）。
- 打开标识不放进目录：门禁只认 `accessibilityIdentifier("…")` 里的字面量。

**运行**

- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.ToolCatalogTests`

**会卡的地方**

- 如果旧菜单里的入口数和这里的 16 个对不上，停下来报告。

## 3. 步骤

1. 读上面两处，用一句话复述任务。
2. 写 `Tests/PaperCalcUITests/ToolCatalogTests.swift`，跑一次确认编译失败。
3. 写目录模型，`switch` 不写 `default`，加功能时编译器会提醒。
4. 跑测试和 `--only rules`。
5. 提交。

## 4. 测试用例

| 输入 | 期望 |
|---|---|
| `sections(includingExpansion: true)` 的组名 | 方程、代数、微积分、矩阵与向量、统计与概率、换算、图像 |
| 同上，所有功能名 | 16 个，各出现一次 |
| `sections(includingExpansion: false)` | 15 个，没有“多项式展开” |
| `isEnabled(formulaTooComplex: true)` 为假的功能 | 恰好是“已定”里列的 8 个 |
| `isEnabled(formulaTooComplex: false)` | 全部为真 |
