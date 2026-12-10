# P6-3 写死字号换成文字样式

## 1. 这个任务在哪

- **阶段 6 门面与适配**。
- **本任务落地 R-11 各种显示条件下不走样**。
- **前置**：无。**等它的**：阶段总结。

## 2. 开发者需要知道的

**先读**

- 在 `Sources/PaperCalcUI` 里搜 `.system(size:` — 现在哪些地方写死了字号。
- `Sources/PaperCalcUI/Keyboard/KeyboardView.swift` — 按键缩放动画和字号。
- 在 `Sources/PaperCalcUI` 里搜 `Color.` 和 `.red`、`.white` — 哪些颜色没走语义色。

**已定**

- 固定字号只留在公式渲染和键盘按键。
- 键盘的动态字号有上限；开启“减少动态效果”时按键不缩放。
- 颜色用语义色资源。

**边界与接缝**

- 接缝：门禁新规则，上述两类之外出现 `.system(size:` 就报错。

**运行**

- `python -m unittest discover -s scripts/gate/tests -p test_rules.py`
- `python scripts/gate/gate.py --only rules --only typecheck`

**会卡的地方**

- 大字号下会不会重叠或截断，没有模拟器看不到。写进总结，标“本期未验证”。

## 3. 步骤

1. 搜出全部固定字号和写死颜色，用一句话复述任务。
2. 写字号规则和规则测试，跑一次确认现有代码被报出来。
3. 逐处换成文字样式和语义色。
4. 键盘加字号上限，按键缩放看“减少动态效果”。
5. 跑门禁，提交。

## 4. 测试用例

| 输入 | 期望 |
|---|---|
| 普通页面里 `.font(.system(size: 13))` | 报错并给出行号 |
| 键盘目录里的固定字号 | 放过 |
| `.font(.footnote)` | 放过 |
| 改完的仓库 | 规则零问题 |
