# 错误台账（2026-12-10）

规则：出现过的错误都记在这里，并写进命令行门禁和 CI。「待补」指还没有自动检查。

**共 30 条（其中 1 条待确认）。已固化 19 条，待补 11 条。**

已固化的 19 条：E-4、E-5、E-6、E-8、E-9、E-10、E-12、E-13、E-16、E-17、E-18、E-19、E-20、E-22、E-23、E-24、E-25、E-26、E-27。本机能自动查，只有一项要苹果平台（见 E-23）。CI 里也写了对应任务，但账单问题没解决，还没在 GitHub 上跑过。

最近一次全量门禁在 `f2de414` 上通过：1396 个测试 0 失败，规则 0 问题，类型检查通过。

## 环境和 CI

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-1 | GitHub Actions 三个任务 3 秒内失败，原因是账单问题。 | 查最近一次推送的 CI 结果时。重跑 run `47860086379` 的 linux 任务，结果一样。 | 未修。要账号主人在 Billing & plans 里恢复。 | 待补 |
| E-2 | 改版前的 macOS 任务在 "Run Simulator vertical slice with recording" 失败，退出码 65。 | 从 run `47855207129` 取改版前截图时。 | 未修。原因待确认。 | 待补 |
| E-3 | Windows 的 git 打不开 Docker 生成的 `.build/debug` 软链接，报 "Function not implemented"。 | 更早的清理工作中。 | 删工作树前，先单独删掉链接本身。 | 待补 |

## 改版前就有的界面问题

三条都在改版前截图里确认过。

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-4 | 预览行直接显示 LaTeX 源码，如 `\frac{3}{x+1}`。 | 看改版前截图时。 | 已改（`f70f8e5`）。预览行改为显示 `3/(x+1)`。画面还没看过。 | `ResultPanelStateTests` 要求预览文字是 `3/(x+1)` |
| E-5 | 编辑区和键盘之间大片空白。 | 看改版前截图时。 | 已改（`8365ef0`、`e5dd3e0`）。编辑区高度随算式伸缩，下面列最近 3 条历史。画面还没看过。 | `EditorHeightTests`（只测高度规则） |
| E-6 | 变量页有两整行虚线空键。 | 看改版前截图时。 | 已改（`026ec1d`）。空键、灰键和矩阵统计页都删了。画面还没看过。 | `KeyboardTests` 的 `testEveryPageMatchesTheRedesignedLayoutWithoutBlankKeys` |

## 待确认

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-7 | 待确认：上游计划第 5 节的演示脚本写「输入 `√8` 得到 `2√2`」，但代码里平方根的精确结果看起来是直接拼成 `√8`。 | 读代码时。 | 待确认。要先写测试看实际结果。 | 待补 |

## 阶段 0 做门禁时踩的坑

下表的 typecheck 指 `python scripts/gate/gate.py --only typecheck`。

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-8 | Linux 的 Foundation 缺 `NSMapTable`、`CFIndex`、`CGLineCap`、`CGLineJoin`、`CGVector`。 | 阶段 0 类型检查。 | 已修。在 `scripts/gate/stubs/PlatformShim` 里补齐。 | typecheck |
| E-9 | Linux 上 `NSPredicate(format:)` 标为不可用。 | 阶段 0 类型检查。 | 已修。在 `XCUIStub` 里加了同名重载。 | typecheck（会编译 UI 测试目标） |
| E-10 | `swiftc -typecheck` 查不出缺 `return`、属性未初始化、Swift 6 数据竞争。 | 阶段 0 类型检查。 | 已修。门禁改用 `-c` 编译。 | typecheck：`scripts/gate/negative/shared/` 下的 `missing_return`、`uninitialized_property`、`data_race` 反例必须被拒 |
| E-11 | Linux 忽略 `@available`，用了超出 iOS 17 / macOS 14 的 API 也查不出来。 | 阶段 0 类型检查。 | 没修。只能靠审查，并且桩里不放新 API。 | 待补 |
| E-12 | Swift 6 下，UI 测试里的非主线程方法报隔离错误。 | 阶段 0 类型检查。 | 已修。给 XCUI 桩类标上 `@preconcurrency @MainActor`。 | typecheck |
| E-13 | 桩里 `FocusState`、`AppStorage` 的初始化器写得不对，`CalculatorScreen` 报属性未初始化。 | 阶段 0 类型检查。 | 已修。改对访问级别，`FocusState` 的默认初始化器写进结构体本体。 | typecheck |
| E-14 | `swift:6.0` 镜像里没有 python。 | 阶段 0 写门禁。 | 已绕开。python 在宿主机跑，容器里只跑 swift。 | 待补 |
| E-15 | 从 Git Bash 调 docker，要设 `MSYS_NO_PATHCONV=1`。 | 阶段 0 写门禁。 | 已绕开。门禁用 python 直接调 docker。 | 待补 |

## 阶段 2 记下的坑

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-16 | `swift test --filter` 一个用例都没匹配到，退出码还是 0。名字打错也像通过了。 | 给门禁加 `--filter` 时。 | 已防住（`b2d70e2`）。至少执行了 1 个测试才算过。 | 门禁 swift 阶段，单元测试在 `test_swift_stage.py` |
| E-17 | 超过 200 字符的结果不该排版。但长度是去掉首尾空白后才数的，201 字符照样被排版。 | 独立测试子代理写的测试抓到。 | 已修（`ce7f0e1`）。先数长度，再去空白。 | `testLengthLimitCountsCharactersNotBytes`（门禁 swift 阶段、CI linux 任务） |
| E-18 | Windows 控制台默认 cp1252，打印含 `π` 的测试日志时 Python 崩溃。 | 打印测试日志时。 | 已修。`gate.py` 强制用 UTF-8。临时脚本要自己设 `PYTHONIOENCODING=utf-8`。 | 门禁单元测试 `test_chinese_comment_on_a_legacy_console_does_not_crash`（只管门禁，管不到临时脚本） |
| E-19 | 分数 `3/(x+1)` 的历史文字写成 `3/x+1`，读起来是另一个值。 | 做结果排版时。 | 已改。阶段 2 先改了预览行和最近历史，历史页在 `0943674` 改好。画面还没看过。 | `HistoryEntryTextTests` |
| E-20 | `2*(1/3)` 排版成像带分数的 `2\frac13`，会读成 7/3，实际是 2/3。 | 独立测试员报出。 | 已修（`a4a851e`）。数字和分数之间保留乘号。红测试在 `86a64f2`。 | `ResultTypesetterRegressionTests` |

## 阶段 4 记下的坑

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-21 | 七个符号功能页的公式预览撑出框：页面给 90 点高，编辑器写死最少 140 点。改版前就有。 | 给符号功能页套模板时。 | 已修（`529a6d7`）。七页共用 `ToolFormulaPreview`。画面还没看过。 | 待补 |
| E-22 | 本轮自己引入：回归结果缺值时，说明念读出来多一个冒号。 | 阶段 4。 | 已修（`8c3047e`）。红测试在 `7f5a7bf`。 | `StatisticsRowsTests` |

## 阶段 2、3 对抗审查发现的问题

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-23 | 长按选反双曲函数，应用崩溃：SwiftMath 查不到 `asinh` 这类算子名时强制解包。改版前就有。 | 对抗审查。 | 已修（`aab63f2`）。先把算子名映射挪成纯函数（`5115e87`）。红测试 `076865a`。 | `LatexOperatorNameTests`（Linux 门禁能跑）；`FormulaSerializationTests`（只在苹果平台跑，还没跑过） |
| E-24 | 公式的文字读法把 `ln` 读成 `log`。 | 对抗审查。 | 已修（`f28e00b`）。红测试 `74f4dfc`。 | `FormulaReadableAmbiguityTests`、`FormulaReadableTextTests` |
| E-25 | 分数、幂、根号后面紧跟内容时，读法和另一个公式一样，如 `√23`、`1/32`、`x^23`、`3√(x+1)`。 | 对抗审查。 | 已修（`f28e00b`）。中间补上乘号。红测试 `74f4dfc`。 | `FormulaReadableAmbiguityTests`、`FormulaReadableTextTests` |
| E-26 | `log₂`、`∞`、`dx` 三个键按了没反应。改版前就有。 | 对抗审查。 | 已修（`1e920c2`）。`log₂` 能插入了，`∞`、`dx` 换成 `π`、`e`。红测试 `d057a49`、`1c9df7d`。 | `KeyboardCoverageTests`：各页的公式键（含长按选项）和运算符行都必须改到公式。运算符行在 `5948bf9` 补上 |
| E-27 | 长按公式结果弹不出复制菜单：公式视图不响应点击。 | 对抗审查。 | 已修（`8b43368`）。手势本身没在设备上验证。 | 门禁 rules 阶段的新规则（`dbfbf17`），带 5 个单元测试 |
| E-28 | 长结果超出卡片。 | 对抗审查。 | 已修（`8796839`）。放不下时左右滑动。要模拟器才能确认。 | 待补 |
| E-29 | 工具栏看不到当前精度。 | 对抗审查。 | 已改（`f807b48`）。新设置页里能看到。 | 待补 |

## 阶段 5 记下的坑

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-30 | 图像页批量改名漏掉了 `_isShowingGraphDemo`：前面的下划线让按单词边界的匹配找不到它。 | `2af254b` 提交前搜索时。 | 提交前已改掉。 | 待补（阶段 6 的 P6-2 会加门禁规则） |
