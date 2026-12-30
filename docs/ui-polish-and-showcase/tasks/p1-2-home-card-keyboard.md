# Task Brief: p1-2-home-card-keyboard

## 1. Where this task sits

- **Phase 1 — 界面高级感与布局缺陷收口**，目标是修复 4 处实机截图瑕疵并提升原生质感，且本机三关门禁全绿。
- **本任务推进 R-1 主屏紧凑层次与最近历史无裁切、R-4 卡片与键盘视觉质感升级**：升级卡片与键盘层级，收紧结果卡片间距，将最近历史改为横向紧凑胶囊芯片条。
- **Starts after**：无。**Waits on it**：`p1-4-phase1-verify`。

## 2. What the developer needs to know

**Read first**

- `Sources/PaperCalcUI/Components/CardStyle.swift` — 公共卡片样式修饰符。
- `Sources/PaperCalcUI/Components/ResultPanel.swift` — 结果卡片布局与纵向间距。
- `Sources/PaperCalcUI/Components/RecentHistoryList.swift` — 最近历史渲染与 `recent-history-row` 标识。
- `Sources/PaperCalcUI/App/CalculatorScreen.swift` — 主屏卡片与 `ScrollView` 间距。
- `Sources/PaperCalcUI/Keyboard/KeyboardView.swift` — 按键圆角、边框与投影样式。

**Settled**

- 不改动 `CalculatorLayout.editorHeight` 与 `KeyboardLayout.pageRowHeight` 既有单测契约。
- 保留 `recent-history-row`、`calculation-result`、`calculation-format-toggle` 等全部无障碍标识与 `.contentShape(Rectangle())` + `.contextMenu`。
- 禁止在含 `MathFormula` / `ResultValue` / `HistoryFormula` 的视图里使用 `.clipped()`。

**Edges and seam**

- 仅修改 `CardStyle.swift`、`ResultPanel.swift`、`RecentHistoryList.swift`、`CalculatorScreen.swift`、`KeyboardView.swift`。
- Seam：本机三关门禁（`rules`、`typecheck`、`swift` 全量 `PaperCalcUITests`）。

**Run**

- `python3 scripts/gate/gate.py --only rules --only typecheck`
- `python3 scripts/gate/gate.py --only swift --filter PaperCalcUITests`

**Unknowns**

- `RecentHistoryList` 改横向 `ScrollView(.horizontal, showsIndicators: false)` 后，门禁 `formula_overflow_problems` 与 `clipped_formula_problems` 必须仍为 0 问题。

## 3. The workflow

1. 阅读第 2 节文件，用一句话复述任务。
2. 升级 `CardStyle.swift` 圆角（14pt）、细描边与轻投影，并同步 `CalculatorScreen.swift` 卡片圆角与紧凑间距。
3. 收紧 `ResultPanel.swift` 纵向间距与内边距，腾出更多主屏可视空间。
4. 将 `RecentHistoryList.swift` 改为横向滚动的紧凑胶囊芯片条，单行完整展示公式与结果并保留 `recent-history-row`。
5. 细化 `KeyboardView.swift` 按键圆角（9pt）与轻微物理投影质感。
6. 跑规则、双端类型检查与 `PaperCalcUITests` 后提交 commit。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | `CardStyle` 与 `RecentHistoryList` 改动 | 门禁 `rules` 报告 0 问题（无 `.clipped()`、无非法固定字号） | `gate.py --only rules` |
| 2 | iOS 与 macOS 双端桩编译 | 全部 UI 文件与测试编译通过 | `gate.py --only typecheck` |
| 3 | `PaperCalcUITests` 全量单测 | `EditorHeightTests`、`KeyboardRowHeightTests`、`ResultPanelStateTests` 等全绿 | `gate.py --only swift` |
