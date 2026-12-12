# P3-4 分页标签换成分段样式

## 1. 这个任务在哪

- **阶段 3 原生键盘**，目标是所有分页没有空键和灰键。
- **本任务落地 R-4 键盘有原生质感** 的分页标签外观。
- **前置**：P3-1 键位表。**等它的**：P3-5 UI 测试。

## 2. 开发者需要知道的

**先读**

- `Sources/PaperCalcUI/Keyboard/KeyboardView.swift` 的 `tabBar` — 现在的标签和固定图钉。
- `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` 里 `tab-基础`、`tab-函数` — UI 测试依赖什么。
- `design/visual-redesign/prototype.png` — 分段控件长什么样。

**已定**

- 不用系统分段 `Picker`：它不能表达“再点一次固定这一页”。
- 外观是一条圆角底槽，选中项是浮起的圆角块。
- 标识 `tab-<标题>`、选中特征、固定时的值 `已固定` 都保留。

**边界与接缝**

- 接缝：无新增。只改 `tabBar` 的画法。
- 标签高度仍用 `metrics.tabHeight`。

**运行**

- `python scripts/gate/gate.py --only typecheck --only rules`
- `python scripts/gate/gate.py --only swift --filter PaperCalcUITests.KeyboardTests`

**会卡的地方**

- 如果换样式需要改分页状态模型，停下来报告。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 改 `tabBar` 的画法。
3. 确认标识、选中特征、固定值三样都还在。
4. 跑门禁，提交。

## 4. 测试用例

| 输入 | 期望 |
|---|---|
| 类型检查两个平台 | 通过 |
| `KeyboardTests` | 全过 |
| 规则检查 | 没有丢失的无障碍标识 |
