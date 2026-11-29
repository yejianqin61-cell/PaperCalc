# Task F1 — 分页键盘骨架（SwiftUI）

## 1. 所在阶段

- **Phase 1 编辑器原型**，目标：模拟器里输入"3 → 分数 → x+1"，看到 3/(x+1) 正确排版。
- **本任务推进 R-3 分页键盘**：五页 + 运算符行 + 常驻行 + 长按变体，只发出按键，不含规则。
- **前置**：macOS 构建环境确认（本机 Windows 无法编译）。**后续等它**：F4 串联。

## 2. 开发者须知

**先读**
- `design/keyboard-v1/layout.md` — 每页每键是什么，第 5、6 行为什么固定。
- `design/keyboard-v1/gen_keyboard.py` — `PAGES / OPROW / PERSIST` 就是键位数据源，直接照抄成 Swift 数组。
- `01-PRD-产品需求.md` §5.2 — 长按变体的原文。
- `Sources/MathEditorCore/MathEditor.swift` — `input(_ key: String)` 能接受哪些键名。

**已定**
- 键盘只发出"按键标识字符串"，**不写任何输入规则**（团队分工：规则全在 `MathEditorCore`）。
- 6 列；第 5 行运算符、第 6 行常驻行在所有页相同（`layout.md` §1）。
- 没有 SHIFT/ALPHA；键面只印一个主功能。
- UI 代码放新目录 `Sources/PaperCalcUI`，SwiftPM library target，文件顶部 `#if canImport(SwiftUI)`。若 Backend 已定别的目录，以它为准。

**边界**
- 只动 `Sources/PaperCalcUI/Keyboard/` 与对应测试。不碰 `MathEditorCore`。
- 键 → 编辑器键名的映射写在**一张表**里（`KeyMap.swift`），F4 才接线。

**运行**（只能在 macOS / CI 上跑）
- `swift build --target PaperCalcUI`
- `xcodebuild test -scheme PaperCalcUI -destination 'platform=iOS Simulator,name=iPhone 16'`

**未知**
- 键名与 `MathEditor.input` 不一致（目前只认 `"fraction"`、`sin/cos/tan/log/ln` 和数字/字母）。**停下并升级**，不要自己发明键名。
- 非基础页"按键后自动回基础页"是 PM 待拍板项（`layout.md` §5）；默认实现，做成一个开关常量。

## 3. 工作步骤

1. 读第 2 部分，用一句话复述任务。→ 一行复述。
2. 写红灯测试 1–4（见第 4 部分）。→ 测试失败。
3. 建 `KeyboardPage`、`KeyDef`（标识、主标签、长按变体、类别）和五页数据。→ 测试 1–3 绿。
4. 建 `KeyboardView`：页签 + 6 列网格 + 第 5、6 行；键点击回调 `onKey(String)`。→ 测试 4 绿。
5. 加长按菜单（`.contextMenu` 或自写 `LongPressGesture`），选中变体回调同样的 `onKey`。→ 测试 5 绿。
6. 加 SwiftUI 预览：三种机型（SE、16、16 Pro Max），截图存 `design/keyboard-v1/previews/`。→ 三张图。
7. 跑第 2 部分两条命令，提交。→ 一个 commit。

## 4. 测试用例

| 用例 | 输入 | 期望 | 接缝 |
|---|---|---|---|
| 1 | 取"基础"页 | 4 行 × 6 列，第 1 行是 ▭/▭ xⁿ x² 7 8 9（`layout.md` §2 表） | `KeyboardPage.basic` |
| 2 | 取全部 5 页的第 6 行 | 都是 ← → ANS ⌫ AC =（PRD §5.2 常驻行） | `KeyboardPage.allCases` |
| 3 | 遍历所有键 | 没有标签为 SHIFT、ALPHA 的键 | `KeyDef.label` |
| 4 | 点"=" | 回调收到 `"="` 一次 | `KeyboardView.onKey` |
| 5 | 长按 sin | 菜单项依次为 sin⁻¹、sinh、sinh⁻¹（PRD §5.2） | `KeyDef.variants` |
