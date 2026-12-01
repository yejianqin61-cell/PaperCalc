# T-P304-01 · 恢复键盘锁定页点击拦截与双向滑动越过

## 1. 任务位置

- **Phase 1 锁定矩阵页不可进入且测试分层准确**，目标是点击与左右滑均无法进入置灰的矩阵·统计页，且微积分与变量可双向滑动直达。
- **本任务推进 R-1 恢复 M1 矩阵·统计页的点击禁用与双向滑动越过规则**，最小化修正键盘状态模型与页签视图。
- **前置**：已合入 PR #9 最新任务书 `3f7cabb`。**后续**：`修正键盘分页与常驻行模型测试并将角度单位测试迁回屏幕接线测试` 依赖本任务的模型行为。

## 2. 开发者须知

**先读**

- `design/keyboard-v1/layout.md` — 第 11 行关于五个页签、左右滑切换及 M1 矩阵·统计置灰的规格依据。
- `docs/tasks/m1-p3-04-keyboard-pages.md` — `3f7cabb` 更新后的验收标准（矩阵·统计置灰且不可进入）。
- `Sources/PaperCalcUI/Keyboard/KeyboardModel.swift` — `selectTab`、`stepPage` 与 `handleHorizontalSwipe` 当前实现。
- `Sources/PaperCalcUI/Keyboard/KeyboardView.swift` — 页签按钮禁用态与置灰前景色判定顺序。

**已定**

- 五个页签依次为基础、函数、微积分、矩阵·统计、变量，M1 中仅矩阵·统计 `isLockedInM1 == true`（`design/keyboard-v1/layout.md:11`）。
- 矩阵·统计在 M1 点击与滑动均不可进入；滑动须越过锁定页在微积分与变量间双向切换（`docs/tasks/m1-p3-04-keyboard-pages.md`）。
- 保留已实现的长按变体展开/收起、常驻行槽位查询与工具栏 `AngleUnitButton`（PM 指派）。

**边界与测试入口**

- 仅修改 `Sources/PaperCalcUI/Keyboard/KeyboardModel.swift` 与 `Sources/PaperCalcUI/Keyboard/KeyboardView.swift`，不触碰数学内核与编辑器逻辑。
- 测试入口：现有 `KeyboardTests` 中的 `KeyboardInteractionState` 模型入口，不新增 seam。

**运行**

- `swift build --scratch-path C:\Temp\papercalc-p304-build`
- `swift test --scratch-path C:\Temp\papercalc-p304-build --filter PaperCalcUITests`

**未知与停点**

- 若跳过锁定页导致首尾边界越界或破坏非基础页图钉重置规则，立即停止并在模型单测定位后再继续。

## 3. 工作步骤

1. 阅读第 2 节并用一句话复述任务：恢复 M1 矩阵·统计页签的点击拦截、禁用属性与置灰优先级，并使左右滑动双向跳过锁定页。
2. 先在 `Tests/PaperCalcUITests/KeyboardTests.swift` 写出断言点击与双向滑动均不可进入矩阵·统计且微积分与变量可互滑的失败用例。
3. 在 `KeyboardInteractionState` 的初始化与 `selectTab` 中恢复 `!page.isLockedInM1` 守卫，并在 `stepPage(by:)` 中沿步进方向跳过 `isLockedInM1` 页；若前方无可用页则保持当前页不变。
4. 在 `KeyboardView` 页签按钮恢复 `.disabled(page.isLockedInM1)`，并将 `tabForeground` 中 `page.isLockedInM1` 置灰分支置于选中色之前。
5. 运行 `PaperCalcUITests` 与 `swift build` 验证通过。
6. 按约定身份提交修复。

## 4. 测试用例

| 用例 | 输入 | 预期 | 入口 |
|---|---|---|---|
| 1 | 依次对五个 `KeyboardPage` 调用 `selectTab` | 访问到的当前页依次为基础、函数、微积分、微积分、变量，从不进入矩阵·统计 | `KeyboardInteractionState.selectTab` |
| 2 | 从微积分左滑一次（`translationX: -60`）再左滑一次 | 第一次越过矩阵·统计直达变量，第二次仍停留在变量 | `KeyboardInteractionState.handleHorizontalSwipe` |
| 3 | 从变量右滑一次（`translationX: 60`）再连续右滑至开头 | 第一次越过矩阵·统计直达微积分，随后依次回到函数、基础并停在基础 | `KeyboardInteractionState.handleHorizontalSwipe` |
| 4 | 初始化传入 `.matrixStats` | 回退至默认可用页 `.basic`，不落入锁定页 | `KeyboardInteractionState.init` |
