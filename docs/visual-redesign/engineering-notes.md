# 工程经验（2026-12-10）

## 1. CI 任务几秒内全部失败，先看提示文字

- **现象**：最近一次推送的三个任务在 3 秒内失败。重跑 run `47860086379` 里的 linux 任务，结果一样。
- **原因**：任务根本没启动。GitHub 的提示是 "The job was not started because recent account payments have failed or your spending limit needs to be increased"。
- **以后怎么做**：看到这句就别查代码，也别再重跑。只有账号主人能在 Billing & plans 里恢复。

## 2. Windows 上编译不了 iOS

- **现象**：本机是 Windows，编译不了 iOS。WSL 里只有 docker-desktop 发行版。
- **原因**：iOS 编译需要 Xcode，Xcode 只能在 macOS 上运行。
- **以后怎么做**：用本机现有的工具：Docker Desktop（`swift:6.0` 镜像）、Python 3.11、Node 24、gh。改完界面代码跑 `python scripts/gate/gate.py`。它在 Linux 容器里用桩模块（只有声明的假 SwiftUI、UIKit、SwiftMath 等）做类型检查。通过了也不等于在 Mac 上一定能编过。

## 3. 容器里跑 Swift，用具名卷缓存构建目录

- **现象**：改版前基线（`main`，`8384ea1`）在 Docker 里跑 `swift build` 和 `swift test`，1212 个测试全过，约 80 秒。
- **原因**：构建目录缓存在具名卷里，可以重复使用。
- **以后怎么做**：沿用具名卷。改版后的测试结果拿这个基线做对照。

## 4. Docker 会在 NTFS 上留下 Windows 打不开的软链接

- **现象**：Windows 上的 git 打不开 `.build/debug`，报 "Function not implemented"。
- **原因**：Docker 在 NTFS 上生成的 `.build/debug` 是 WSL 软链接。
- **以后怎么做**：删工作树之前，先单独删掉这个链接本身。

## 5. 改版前的 UI 测试在 CI 上就没有全绿

- **现象**：CI run `47855207129` 的 macOS 任务在 "Run Simulator vertical slice with recording" 这一步失败，退出码 65。
- **原因**：待确认。
- **以后怎么做**：以后 UI 测试失败，先和这次对比，别直接算到改版头上。从这次 run 下载的 7 张模拟器截图和一段 mp4，可以当改版前的对照。

## 6. 只用 `-typecheck` 会漏错

- **现象**：缺 `return`、属性未初始化、Swift 6 数据竞争，`swiftc -typecheck` 都查不出来。
- **原因**：这些错误到 SIL 阶段才报。
- **以后怎么做**：用 `swiftc -c` 编译。发现一种漏网的错误，就在 `scripts/gate/negative/` 加一个反例（故意写错、必须被拒的代码）。

## 7. 全绿之后，还要证明门禁会变红

- **现象**：阶段 0 做了两种验证。9 个反例全部被拒。把一个颜色名和一个方法名改错，门禁报出正确的文件和行号，退出码 1。
- **原因**：只看全绿，分不清是代码没错，还是检查没起作用。
- **以后怎么做**：新加一条检查时，同时给一个应该失败的例子。

## 8. Linux 缺苹果平台的类型和接口，补在桩里

- **现象**：Linux 的 Foundation 缺 `NSMapTable`、`CFIndex`、`CGLineCap`、`CGLineJoin`、`CGVector`。`NSPredicate(format:)` 标为不可用。
- **原因**：Linux 版 Foundation 和苹果版不一样。
- **以后怎么做**：缺的类型补在 `scripts/gate/stubs/PlatformShim`。不可用的接口，在桩里加同名重载。

## 9. 桩写得不对，报错看起来像源码的错

- **现象**：`CalculatorScreen` 报属性未初始化。UI 测试里的非主线程方法报隔离错误。
- **原因**：问题在桩里。`FocusState`、`AppStorage` 的初始化器访问级别不对，`FocusState` 的默认初始化器没写在结构体本体里。XCUI 桩类没标 `@preconcurrency @MainActor`。
- **以后怎么做**：门禁报了奇怪的错，先查桩。属性包装器的初始化器要核对访问级别和位置。

## 10. 类型检查发现不了系统版本问题

- **现象**：用了超出 iOS 17 / macOS 14 的 API，门禁不会报错。
- **原因**：Linux 忽略 `@available`。
- **以后怎么做**：用新 API 前人工查最低版本。给桩补接口前，也要确认最低版本里就有。例如 `sizeThatFits`、`ProposedViewSize` 从 iOS 16、macOS 13 起就有，所以可以补（`9760a58`）。

## 11. 容器里只跑 Swift，其余在宿主机跑

- **现象**：`swift:6.0` 镜像里没有 python。从 Git Bash 调 docker，还要设 `MSYS_NO_PATHCONV=1`。
- **原因**：镜像没装 python。Git Bash 会改写传给 docker 的路径。
- **以后怎么做**：python 在宿主机跑。用 python 直接调 docker，不经过 Git Bash。

## 12. 过滤测试时，一个都没跑也算成功

- **现象**：`swift test --filter` 一个用例都没匹配到，退出码还是 0。
- **原因**：`swift test` 不把「没匹配到」当错误。
- **以后怎么做**：别只看退出码，还要确认日志里至少执行了 1 个测试。门禁的 `--filter` 已经这么查。

## 13. Windows 控制台打印数学符号会让 Python 崩

- **现象**：打印含 `π` 的测试日志时，Python 崩溃。
- **原因**：Windows 控制台默认编码是 cp1252。
- **以后怎么做**：`gate.py` 已强制 UTF-8。写临时脚本时设 `PYTHONIOENCODING=utf-8`。

## 14. 让独立子代理只按简报写测试

- **现象**：独立子代理写了 129 项测试，抓出 2 个缺陷：201 字符的输入照样被排版；`2*(1/3)` 排版后像带分数。
- **原因**：它只按简报的要求写测试，不跟着实现的思路走。
- **以后怎么做**：后面的阶段照做。有上限的规则，测试要正好踩在边界上。

## 15. 公式写成一行文字时，分数要加括号

- **现象**：分数 `3/(x+1)` 写成了 `3/x+1`。
- **原因**：旧的转换（`AbsorbAnimator.swift` 里的 `plainText`）只用 `/` 连接分子和分母。
- **以后怎么做**：给人看的公式文字用 `FormulaReadableText`。历史页在 `0943674` 换过来了。

## 16. 本机通过不等于界面能用

- **现象**：到阶段 5 为止，界面代码只过了 Linux 桩类型检查和纯逻辑测试。没用 Xcode 编译，UI 测试一次没跑。
- **原因**：没有 Mac，GitHub Actions 又因账单问题跑不起来。
- **以后怎么做**：汇报时分开写「已验证」和「没验证」。Actions 恢复后先跑一次编译和 UI 测试。

## 17. 界面标识要直接写在 `accessibilityIdentifier("…")` 里

- **现象**：把标识挪进数据结构，门禁会判定标识丢了。
- **原因**：门禁只扫描源码文字，只认 `accessibilityIdentifier(…)` 括号里直接写出的字符串。
- **以后怎么做**：功能清单可以放进数据模型，标识仍在视图里逐个写出。`ToolsView.swift` 就是这样写的。

## 18. 两个面板叠着开，会丢一个

- **现象**：第一个面板还开着时弹第二个，第二个会被丢掉。
- **原因**：SwiftUI 不接受在前一个面板没关时再弹一个。
- **以后怎么做**：先关掉当前面板，在它的 `onDismiss` 里打开下一个。工具页已这样写（`3b47b89`），还没在模拟器上验证。

## 19. UI 测试的辅助函数接收元素，不接收字符串

- **现象**：辅助函数如果接收标识字符串，门禁就查不出这个标识在源码里有没有声明。
- **原因**：门禁只认 `app.buttons["…"]` 这类查元素写法里的字符串。
- **以后怎么做**：调用处写出 `app.buttons["matrix-open"]`，把元素传给辅助函数。

## 20. 排版时省掉乘号，可能换成另一个数

- **现象**：`2*(1/3)` 去掉乘号后像带分数，会读成 7/3，实际是 2/3。
- **原因**：数字后面直接跟分数，读法就是带分数。
- **以后怎么做**：数字和分数之间保留乘号。改排版规则时，用测试写明期望的输出。

## 21. 要测的纯逻辑，别放在只在苹果平台编译的文件里

- **现象**：一个算子名映射能让应用崩溃，门禁却没法测它。
- **原因**：门禁跑在 Linux 上。映射写在只在苹果平台编译的文件里，Linux 上根本不编译。
- **以后怎么做**：先把逻辑挪成纯函数，放进不分平台的文件，再写测试。这次挪到了 `Display/LatexOperatorName.swift`（`5115e87`）。

## 22. 批量改名后，不带单词边界再搜一遍旧词

- **现象**：图像页去掉 Demo 命名时，漏掉了 `_isShowingGraphDemo`。提交前靠搜索发现。
- **原因**：下划线也算单词的一部分，按单词边界匹配时匹配不到它。
- **以后怎么做**：改完名后直接搜旧词本身。门禁规则 `leftover_name_problems` 已不带单词边界扫描 `Demo` 和 `Prototype`。

## 23. 原生 Linux 跑 Swift 增量构建，工作目录路径必须固定

- **现象**：把 `.build` 软链到缓存目录、但每次在 `/tmp` 下新建随机名字的工作目录跑 `swift build` 时，第二次运行报 `PCH was compiled with module cache path ...` 失败。
- **原因**：Swift 预编译头把工作目录的绝对路径写进了模块缓存（Docker 里之所以没遇到，是因为容器内路径永远叫 `/work`）。
- **以后怎么做**：原生 Linux 门禁固定使用 `~/.cache/papercalc-gate/work`，每次清空除 `.build` 外的源码再解压，既隔离工作树又能数秒完成增量编译。

## 24. Ubuntu 26.04 用户态装 Swift 6.0，补齐 `clang.cfg` 与 `libxml2.so.2`

- **现象**：Ubuntu 26.04 自带 `libxml2.so.16`，不带 `gcc` 默认库目录；直接跑官方 Swift 6.0.3 包会报找不到 `crtbeginS.o` 和 `libxml2.so.2`。
- **原因**：Swift 6.0.3 按 Ubuntu 24.04 ABI 链接 `libxml2.so.2`，内置 `clang` 依赖 GCC 的 `crtbeginS.o` 与 `libgcc.a`。
- **以后怎么做**：无需 root，用 `micromamba` 在 `~/.local/conda/envs/papercalc` 装 `gcc`/`gxx`/`gmp`/`libxml2=2.13`，在 Swift `usr/bin/clang.cfg` 写明 `--gcc-install-dir` 与 `-fuse-ld=/usr/bin/ld`，并把 `libxml2.so.2`、`libiconv.so.2` 链进 Swift 的 `$ORIGIN/../lib/swift/linux`。

## 25. Linux XCTest 里标了 `@MainActor` 的测试函数必须加 `async`

- **现象**：`@MainActor func testFoo()` 在苹果 XCTest 和桩 `typecheck` 下都能编过，到了 Linux `swift test` 自动生成测试表时报隔离错误。
- **原因**：Linux 的测试发现器按非隔离同步闭包引用同步测试函数，只有 `async` 测试才会切到主线程执行器。
- **以后怎么做**：需要 `@MainActor` 的单元测试统一写成 `@MainActor func testFoo() async`，测试类加 `@unchecked Sendable`。

## 26. 减少动态效果不仅要关动画，还要关掉按键缩放本身

- **现象**：`KeyPressStyle` 原先只写了 `.animation(reduceMotion ? nil : ...)`，但 `.scaleEffect(isPressed ? 0.94 : 1)` 照样瞬间跳变缩放。
- **原因**：关掉过渡动画只会让缩放变成无过渡跳变，并没有取消几何缩放。
- **以后怎么做**：条件直接写进变形本身：`.scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1)`。

## 27. `MTMathUILabel` 单行公式必须显式给足 `preferredMaxLayoutWidth` 并对尺寸 `ceil`

- **现象**：云端 Mac 跑出的真模拟器画面里，`sin(30)`、`1/3+1/6`、`3+1` 在最近历史、历史面板和预览区断成两行并被上下裁成残片，看起来像乱码；而 `√8` 和 `x²−5x+6=0` 却正常。
- **原因**：`MTMathUILabel` 在 `preferredMaxLayoutWidth == 0` 时，测量尺寸传 `maxWidth = 0`（不换行），但 `layoutSubviews` 排版时改传 `maxWidth = bounds.size.width`。SwiftUI 把浮点宽度交给 UIKit 按 `@3x` 像素网格对齐时，只要向下舍入 `0.01pt`，`MTLineFitter` 就会在 `+`、`(`、`=` 处把公式折成两行，再在单行高度的 `clipsToBounds` 框里垂直居中，把上下两行各削掉一半。
- **以后怎么做**：凡是单行排版组件（外层自己管横向滚动或截断），必须给 `MTMathUILabel` 设足够大的 `preferredMaxLayoutWidth`（如 `100_000`），并在 `sizeThatFits` 里用 `ceil` 向上取整。

## 28. iOS 26 工具栏文字按钮不要加 `.buttonStyle(.plain)`

- **现象**：导航栏左上角的 `DEG` 按钮在 iOS 26 模拟器上全部缩成 `...`。
- **原因**：iOS 26 的导航栏玻璃容器对 `.buttonStyle(.plain)` 自定义按钮按 36pt 图标槽分配宽度；不加 `.plain` 且给文字加 `.fixedSize()` 时，系统才会像右上角「完成」按钮一样自动拉宽成文字胶囊。
- **以后怎么做**：`ToolbarItem` 里的短文字按钮直接用默认按钮样式配 `.lineLimit(1).fixedSize()`。

## 29. `Form` 里的 `Menu` 要包住整行，带输入框的 `Form` 统一加 `.scrollDismissesKeyboard(.immediately)`

- **现象**：设置页 `LabeledContent("显示精度") { Menu ... }` 在 XCUITest 中调 `.tap()` 点不出来菜单；矩阵、几何分布、数值方程等工具页输完数字后，`app.swipeUp()` 要么滑在软键盘上点不到「计算」，要么把上方 `TextField` 猛甩出懒加载 `Form` 或甩进半透明导航栏底下导致 `typeText` 报无键盘焦点。
- **原因**：`LabeledContent` 把整行合成一个无障碍框，中心点落在左右文字之间的空白区而非右侧 `Menu` 按钮；`Form` 底层是懒加载 `UICollectionView`，软键盘未收起时全屏快滑惯性过大，会把屏幕外的单元格直接回收。
- **以后怎么做**：`Form` 里的下拉菜单直接用 `Menu { ... } label: { HStack { ... } }` 铺满整行；凡带 `TextField`/`TextEditor` 的 `Form` 一律加 `.scrollDismissesKeyboard(.immediately)`，UI 测试先收软键盘再用短距离无惯性拖拽把控件移进避开顶栏与底边的安全区。

## 30. 键盘长按触控板模式在所有分页都必须要求非零拖动位移

- **现象**：云端无显卡 Mac 后台跑 `simctl io recordVideo` 时，一次普通点击 `key-=` 从按下到主线程处理抬起超过 `0.45s`，结果 `=` 被直接吞掉，画面停留在 `√8` 预览态。
- **原因**：`KeyboardView` 原先只在「函数」页检查 `(dx * dx + dy * dy) < 25`，在「基础」等分页只要按住满 `0.45s`、哪怕手指 `0pt` 未动也会激活触控板模式并置 `suppressSameTouchTap = true`。
- **以后怎么做**：所有键盘分页统一要求 `(dx * dx + dy * dy) >= 25`（至少移动 `5pt`）才进入触控板光标滑动模式，静止慢点击绝不吞键。



