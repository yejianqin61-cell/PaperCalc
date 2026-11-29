# Frontend 本轮总结：Phase 1 iOS 模拟器竖切原型

窗口：2026-11-29 → 2026-11-30　基线：`main`（`86073eb`）与 `docs/tasks/f1…f4`

类别词表：新增 / 变更 / 修复 / 移除。状态词表：完成 / 进行中 / 未开始。

## 1. 要点

**本轮 5 项关键变化全部完成：云端 iPhone 模拟器已跑通“3 → 分数 → x+1”输入、150ms 吸入动画与 SwiftMath 排版，并留存截图与录屏。**

| # | 变化 | 位置 | 类别 | 状态 | 对读者意味着什么 |
|---|---|---|---|---|---|
| C-1 | SwiftMath fork 开放坐标与点选接口 | `yejianqin61-cell/SwiftMath` | 新增 | 完成 | 包外能直接拿到分子分母屏幕矩形与命中格，无需切 SwaTex |
| C-2 | 五页 6×6 键盘骨架与长按变体菜单 | `Sources/PaperCalcUI/Keyboard/` | 新增 | 完成 | 键面无 SHIFT/ALPHA，非基础页按键后默认自动回基础页 |
| C-3 | 公式快照渲染、空格虚线框与光标层 | `Sources/PaperCalcUI/Editor/` | 新增 | 完成 | 空格显示虚线框、最内层光标格高亮、幽灵右括号按命名色置灰 |
| C-4 | 原型壳串联与 150ms 吸入排队动画 | `Sources/PaperCalcUI/App/`、`ios/` | 新增 | 完成 | 动画期按键入队不丢键，浅色和深色模式均在模拟器跑通 |
| C-5 | 云端 macOS 模拟器构建、截图与录屏 | `.github/workflows/ci.yml`、`design/` | 变更 | 完成 | 无需本地 Mac 即可复现模拟器 UI 测试并导出 6 张截图与 MP4 |

Routine：补齐 22 组深浅语义色 `Colors.xcassets`、按键映射表 `KeyMap.swift` 及模拟器筛选脚本 `select_ios_simulator.py`。

## 2. 意味着什么

Phase 1 编辑器原型最大的技术未知项已落定：SwiftMath fork 在不改动排版算法的前提下给出了准确的分子分母矩形与点选命中结果（云端运行 `46284131280` 全部通过）。界面层只读取 `MathEditorCore` 快照而不内置输入规则，后续扩充根号和幂只需补充快照转换分支。分支推送与 PR 只跑免费 Linux 容器单测，云端 macOS 仅在手动触发或合入主分支时消耗额度。

## 3. 仍未关闭

- 本轮编码与界面调整实际运行在 Google Gemini 4 Carbon 模型上，未按团队原定分配使用 Claude Opus/Sonnet，原因是原第三方额度耗尽后由用户手动切换引擎。
- 云端 CI 未运行 Instruments Time Profiler 采样，R-10 性能指标要求的单帧耗时分布尚未拿到实测剖析数据。
- 点选公式任意位置定位光标与长按键盘触控板拖动属于 Phase 3 编辑器全部输入规则范围，当前原型仅由键盘驱动光标。
- 后端 PR #1 的左括号与左右光标移动尚未合入本分支基线，合并后 `KeyMap` 里已预留的对应键名才会驱动光标跨格移动。
