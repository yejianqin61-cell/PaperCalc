# 错误台账（2026-12-10）

规则：出现过的错误都记在这里，并写进命令行门禁和 CI。「待补」指还没有自动检查。

**共 42 条。已固化 33 条，待补 9 条。**

最近一次全量门禁通过：1412 个 Swift 测试 0 失败，163 个门禁测试 0 失败，规则 0 问题，类型检查通过。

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
| E-7 | 上游计划第 5 节写「输入 `√8` 得到 `2√2`」，主屏按 `=` 的精确结果实际是 `√8`（可切小数），`2√2` 在「恒等式化简」工具里产出。 | 读代码时发现，阶段 1A 写测试核实。 | 已确认并锁定行为（本轮不改核心计算语义），演示走查测试按主屏真实行为断言。 | `PresentationLaunchOptionsTests.testMainScreenSquareRootOfEightShowsExactRootAndTogglesDecimal` |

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
| E-21 | 七个符号功能页的公式预览撑出框：页面给 90 点高，编辑器写死最少 140 点。改版前就有。 | 给符号功能页套模板时。 | 已修（`529a6d7`）。七页共用 `ToolFormulaPreview`。画面还没看过。 | 门禁 `tool_formula_preview_problems` 禁止功能页直接调 `MathEditorView` 并核对 `minimumHeight` |
| E-22 | 本轮自己引入：回归结果缺值时，说明念读出来多一个冒号。 | 阶段 4。 | 已修（`8c3047e`）。红测试在 `7f5a7bf`。 | `StatisticsRowsTests` |

## 阶段 2、3 对抗审查发现的问题

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-23 | 长按选反双曲函数，应用崩溃：SwiftMath 查不到 `asinh` 这类算子名时强制解包。改版前就有。 | 对抗审查。 | 已修（`aab63f2`）。先把算子名映射挪成纯函数（`5115e87`）。红测试 `076865a`。 | `LatexOperatorNameTests`（Linux 门禁能跑）；`FormulaSerializationTests`（只在苹果平台跑，还没跑过） |
| E-24 | 公式的文字读法把 `ln` 读成 `log`。 | 对抗审查。 | 已修（`f28e00b`）。红测试 `74f4dfc`。 | `FormulaReadableAmbiguityTests`、`FormulaReadableTextTests` |
| E-25 | 分数、幂、根号后面紧跟内容时，读法和另一个公式一样，如 `√23`、`1/32`、`x^23`、`3√(x+1)`。 | 对抗审查。 | 已修（`f28e00b`）。中间补上乘号。红测试 `74f4dfc`。 | `FormulaReadableAmbiguityTests`、`FormulaReadableTextTests` |
| E-26 | `log₂`、`∞`、`dx` 三个键按了没反应。改版前就有。 | 对抗审查。 | 已修（`1e920c2`）。`log₂` 能插入了，`∞`、`dx` 换成 `π`、`e`。红测试 `d057a49`、`1c9df7d`。 | `KeyboardCoverageTests`：各页的公式键（含长按选项）和运算符行都必须改到公式。运算符行在 `5948bf9` 补上 |
| E-27 | 长按公式结果弹不出复制菜单：公式视图不响应点击。 | 对抗审查。 | 已修（`8b43368`）。手势本身没在设备上验证。 | 门禁 rules 阶段的新规则（`dbfbf17`），带 5 个单元测试 |
| E-28 | 长结果超出卡片。 | 对抗审查。 | 已修（`8796839`）。放不下时左右滑动。要模拟器才能确认。 | 门禁 `formula_overflow_problems` 要求所有公式/结果渲染外层必须有横向滚动或截断容器 |
| E-29 | 工具栏看不到当前精度。 | 对抗审查。 | 已改（`f807b48`）。新设置页里能看到。 | 门禁 `settings_precision_problems` + `PrecisionSettingsTests` |

## 阶段 5 记下的坑

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-30 | 图像页批量改名漏掉了 `_isShowingGraphDemo`：前面的下划线让按单词边界的匹配找不到它。 | `2af254b` 提交前搜索时。 | 提交前已改掉。 | 门禁 `leftover_name_problems`（不按单词边界扫描 `Demo`/`Prototype`） |

## 阶段 6、1A 与 Linux 迁移记下的坑

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-31 | 从 Windows 拷到 Ubuntu 后，2386 个跟踪文件都是 CRLF，`git status` 全红且 `.sh` 脚本无法直接跑。 | 新装 Ubuntu 首次巡检仓库。 | 核对非 CRLF 差异为 0 后设置 `core.autocrlf=input`、清理失效 Windows worktree 并恢复 LF 检出。 | 待补 |
| E-32 | 新装 Ubuntu 没有 Docker，门禁 `container.py` 原先只认 `docker`。 | 阶段 6 在原生 Linux 跑门禁时。 | `container.py` 在无 Docker 且 PATH 有原生 Linux `swift`/`swiftc` 时自动走本机执行。 | `SwiftStageTests.test_native_linux_runner_is_used_when_docker_is_absent_and_swift_is_present` |
| E-33 | 原生 Linux 门禁每次用随机临时目录跑 `swift build`，第二次构建报 PCH 模块缓存路径不一致。 | 连续跑两次 `gate.py` 时。 | 固定工作目录路径为 `~/.cache/papercalc-gate/work`，保留 `.build` 软链增量缓存。 | 连续冷/热两轮 `gate.py` 实测通过 |
| E-34 | Linux `swift-corelibs-xctest` 自动发现测试时，带 `@MainActor` 的同步测试方法编译报错。 | 写 `PresentationLaunchOptionsTests` 时。 | Linux 上 `@MainActor` 测试方法统一标为 `async`，测试类标 `@unchecked Sendable`。 | 门禁 `swift` 阶段编译全部测试目标 |

## 云端 Mac 首次真实编译与录屏暴露的界面问题

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-35 | 最近历史、历史列表和部分预览公式显示成“乱码”残片（`sin(30)` 断成两行并上下裁掉一半，`1/3+1/6` 只剩 `3` 和 `1`，`3+1` 只剩两个墨点）。 | 云端 Mac run `48917711319` 产出的截图和录屏。 | `MTMathUILabel` 默认 `preferredMaxLayoutWidth=0`，`@2x`/`@3x` 像素对齐使 `bounds.width` 比 `intrinsicContentSize.width` 小不到 `0.33pt` 时触发内部自动换行，并在单行高度框里被 `clipsToBounds` 上下拦腰裁切。已在 `MathFormula` 设 `preferredMaxLayoutWidth = 100_000`、`ceil` 向上取整尺寸与 `2pt` 上下内边距，历史公式直接传 `MTMathList`。 | 门禁 `single_line_formula_problems` |
| E-36 | 导航栏左上角 `DEG`/`RAD` 按钮在 iOS 26 模拟器上变成 `...` 省略号。 | 云端 Mac run `48917711319` 全部机型主屏截图。 | iOS 26 玻璃工具栏给带 `.buttonStyle(.plain)` 的按钮只分配 36pt 圆形图标槽。去掉 `.buttonStyle(.plain)` 与内层方框，给文字加 `.lineLimit(1).fixedSize()`，由系统直接渲染成原生胶囊按钮。 | 门禁 `single_line_formula_problems` |
| E-37 | 点工具栏打开「历史」面板时首屏显示“暂无历史记录”，输入搜索词后记录才出现。 | 云端 Mac 录屏 `07:14`–`07:27` 及 run `48956399421` iPhone `07-history-panel.png`。 | 内联在 `CalculatorScreen` 的 `.sheet` 闭包捕获了弹窗前的空数组快照，仅靠父视图 `.onAppear` 改属性未重算弹窗子树。已拆出独立子视图 `HistorySheetView`，在 `init` 中同步用 `model.historySearch("")` 初始化自身 `@State entries`，首帧即渲染完整历史。 | `VisualBaselineUITests` 断言 `history-row` 首屏即存在 |
| E-38 | 截图基线测试在 `06-tool-matrix.png` 失败（退出码 65）：矩阵页默认展开 A、B 两个矩阵，`matrix-calculate` 在首屏下方未实例化。 | 云端 Mac run `48917711319` 日志。 | `VisualBaselineUITests` 填入 2×2 矩阵数据后先向上滑动表单使「计算」按钮进入屏幕再点击，并在历史搜索后先收起搜索态再关面板。 | 云端 `visual-demo.yml` 实跑校验 |
| E-39 | 设置页 `LabeledContent("显示精度") { precisionMenu }` 在 iOS 26 `Form` 中把整行合并为一个无障碍节点，XCUITest `tap()` 点中行中央空白区而未点中右侧 `Menu`，菜单未弹出导致 `choosePrecision` 失败。 | 云端 Mac CI run `48926768101` 日志。 | 让 `precisionMenu` 直接作为整行 `Menu`（内部 `HStack` 左右排布标题与当前位数并加 `.contentShape(Rectangle())`），测试同时在必要时回退点击右侧区域并等待菜单项与弹窗收起。 | 门禁 `settings_precision_problems` |
| E-40 | 含 `TextField`/`TextEditor` 的 `Form` 工具页（矩阵、几何分布、区间数值求解等）输入后系统软键盘遮挡下方控件；测试调 `app.swipeUp()` 会滑在软键盘上或把懒加载 `Form` 单元格猛甩出顶部/顶栏下方导致失焦失败。 | 云端 Mac run `48926768101` 与 `48928514794` 日志。 | 所有带文本输入的 `Form` 页统一加 `.scrollDismissesKeyboard(.immediately)`；UI 测试先收起软键盘，再按安全视口上下受控慢拖定位并在 `typeText` 前校验 `hasKeyboardFocus == 1`。 | 门禁 `form_keyboard_dismiss_problems` |
| E-41 | 云端模拟器后台 `recordVideo` 高负载卡顿时，普通单点按键按下到抬起耗时超过 `0.45s`，`KeyboardView` 在非函数页对 `0pt` 位移也触发了触控板模式并置 `suppressSameTouchTap = true`，吞掉了 `key-=` 点击。 | 云端 Mac run `48928514794` `testVisualWalkthroughRecording`（`√8` 按 `=` 后仍停留在预览态）。 | `KeyboardView` 触控板手势在全部键盘分页统一要求至少 `5pt` 拖动位移（`dx² + dy² >= 25`）才激活触控板并抑制按键点击。 | 门禁 `form_keyboard_dismiss_problems` |
| E-42 | 一次方程组等 `Form` 页关闭面板时，`TextField` 失焦把未改动的原字符串写回 `Binding.set`，触发 `setValue -> clearResult()` 清空已求出的结果；且格式切换默认无边框按钮在 iOS 26 `Form` 中居中点击落空。 | 云端 Mac CI run `48956398662` `testLinearSystemInputsAndPrecisionPersistence`。 | 各工具模型 `set*` 入口在值未变化时直接返回；`Form` 内格式切换按钮统一改为全宽 `.buttonStyle(.bordered)`；懒加载 `Form` 下方新增的结果区先滚动触发单元格实例化再 `waitForExistence`。 | `LinearSystemModelTests.testSettingUnchangedValuePreservesSolvedResultAndDecimalMode` |
