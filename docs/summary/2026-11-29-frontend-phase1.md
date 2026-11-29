# Frontend 本轮总结：Phase 1 前端（不依赖 Xcode 的部分）

窗口：2026-11-29　基线：`04-开发计划.md` v0.1 的 Phase 1 前端任务

## 1. 要点

**本轮 5 项交付，4 项完成，1 项（SwiftUI 实现）按计划未开始。SwiftMath 的结论是"部分能"：fork 后能拿到格子位置，不 fork 不能。**

| # | 变化 | 位置 | 类别 | 状态 | 对读者意味着什么 |
|---|---|---|---|---|---|
| C-1 | SwiftMath 可行性结论：部分能，建议 fork | `docs/swiftmath-feasibility.md` | 新增 | 完成 | 12-04 前的结论已给出；不换 SwaTex、MathLive，但要多一个 fork 仓库和约 130 行改动 |
| C-2 | 键盘布局 v1：6 列 × 6 行，五页，三尺寸 | `design/keyboard-v1/`（layout.md、15 张 SVG、index.html） | 新增 | 完成 | 不用删键；高频键在拇指轻松区；基础页数字放右侧 |
| C-3 | 编辑框视觉规范 + 浏览器示意 | `design/editor-visual-spec.md`、`design/editor-demo.html` | 新增 | 完成 | 吸入动画定为 50ms 闪 + 100ms 飞入，共 150ms；颜色全走命名色 |
| C-4 | SwiftUI 原型任务简报 F1–F4 | `docs/tasks/f1…f4` | 新增 | 完成 | macOS 环境一确认就能开工，不用再设计 |
| C-5 | SwiftUI 键盘与 MathEditorView 实现 | `Sources/PaperCalcUI`（未建） | 新增 | 未开始 | 本机无 Xcode，任何 Swift UI 代码都没编译过 |

Routine：键盘 SVG 由脚本生成，改键位只改 `gen_keyboard.py`。

## 2. 意味着什么

SwiftMath 能画、能给每个块的大小，但把位置藏在 internal 里，也没有点选和光标。这不是死路：fork 里加一个新文件和约 15 行访问级别就够，工作量落在 Phase 1 第 2 周，不影响 12-11 的原型目标。两个设计选择会影响后面的人：基础页数字放右侧、非基础页按键后自动回基础页。

## 3. 还没定

- 现有 `Cursor.path` 只有 `[Cell]`，同层多个分数分不清；不加稳定标识，点选定位和显示块映射做不出来。
- 分数键和根号键落在"够得着"区而非"轻松区"，是否加左右手镜像或快捷条，没有定。
- 非基础页按键后自动回基础页，PM 没拍板。
- 拇指热区半径（1.0 倍和 1.4 倍屏宽）是经验值，没有实测。
- fork 后"点分母中心得到分母格"没有验证，要等 macOS 构建；SwaTex 的源码本轮没读。
- 笔者本机没有 Xcode，F1–F4 全部未编译、未运行。
