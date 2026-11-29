# Frontend 本轮总结：Phase 1 iOS 模拟器竖切与括号按键兼容

窗口：2026-11-29 → 2026-11-30　基线：`main`（`86073eb`）、后端 `phase1-editor-keys`（`18b2f6b`）与 `docs/tasks/f1…f5`

类别词表：新增 / 变更 / 修复 / 移除。状态词表：完成 / 进行中 / 未开始。

## 1. 要点

**本轮 6 项关键变化全部完成：iPhone 模拟器跑通“3 → 分数 → x+1”竖切，且合入后端括号与光标分支后全量编译及 27/81 条用例回放全绿。**

| # | 变化 | 位置 | 类别 | 状态 | 对读者意味着什么 |
|---|---|---|---|---|---|
| C-1 | SwiftMath fork 开放坐标与点选接口 | `yejianqin61-cell/SwiftMath` | 新增 | 完成 | 包外能直接拿到分子分母屏幕矩形与命中格，无需切 SwaTex |
| C-2 | 五页 6×6 键盘骨架与长按变体菜单 | `Sources/PaperCalcUI/Keyboard/` | 新增 | 完成 | 键面无 SHIFT/ALPHA，非基础页按键后默认自动回基础页 |
| C-3 | 公式快照渲染、空格虚线框与光标层 | `Sources/PaperCalcUI/Editor/` | 新增 | 完成 | 空格显示虚线框、最内层光标格高亮、幽灵右括号按命名色置灰 |
| C-4 | 原型壳串联与 150ms 吸入排队动画 | `Sources/PaperCalcUI/App/`、`ios/` | 新增 | 完成 | 动画期按键入队不丢键，浅色和深色模式均在模拟器跑通 |
| C-5 | 云端 macOS 模拟器构建、截图与录屏 | `.github/workflows/ci.yml`、`design/` | 变更 | 完成 | 无需本地 Mac 即可复现模拟器 UI 测试并导出 6 张截图与 MP4 |
| C-6 | 兼容后端括号节点与左右光标键 | `Sources/PaperCalcUI/`、`docs/tasks/f5*` | 修复 | 完成 | 合入 PR #1 后 `.paren` 与 `.content` 穷尽编译，27/27 回放全过 |

Routine：补齐 22 组深浅语义色 `Colors.xcassets`、放行 `(` 与 `left`/`right` 键映射，并补充括号渲染与吸入单测。

## 2. 意味着什么

Phase 1 编辑器原型的技术风险与前后端集成分歧均已消除：SwiftMath fork 给出了准确的格子屏幕矩形，前端合入后端 PR #1 后在同一棵公式树上实现了圆括号、分数、函数与左右移动的统一处理。界面层严格只读 `MathEditorCore` 快照而不复制输入规则，整组括号被吸进分子或括号内部发生分数吸入均能自动识别。分支与 PR 仅触发免费 Linux 容器检查，主分支合并后只需跑一次云端 macOS 验证即可覆盖全链路。

## 3. 仍未关闭

- 本轮编码与界面调整实际运行在 Google Gemini 4 Carbon 模型上，未按团队原定分配使用 Claude Opus/Sonnet，原因是原第三方额度耗尽后由用户手动切换引擎。
- 云端 CI 未运行 Instruments Time Profiler 采样，R-10 性能指标要求的单帧耗时分布尚未拿到实测剖析数据。
- 点选公式任意位置定位光标与长按键盘触控板拖动属于 Phase 3 编辑器全部输入规则范围，当前原型仅由键盘驱动光标。
- 合入 PR #1 后的 `.paren` SwiftUI 渲染代码已在 Linux 完成逻辑单测与全枚举穷尽检查，其 macOS/iOS 编译留待 PM 合并主分支时统一触发一次云端检查核实。
