# 错误台账（2026-12-10）

规则：出现过的错误都记在这里，并写进命令行门禁和 CI。

**共 15 条（其中 1 条待确认）。已固化 5 条，待固化 10 条。**

已固化的 5 条：E-8、E-9、E-10、E-12、E-13。本机门禁会自动查。CI 里也写了同样的任务，但账单问题没解决，还没在 GitHub 上跑过。

## 环境和 CI

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-1 | GitHub Actions 三个任务 3 秒内失败，原因是账单问题。 | 查最近一次推送的 CI 结果时。重跑 run `47860086379` 的 linux 任务，结果一样。 | 未修。要账号主人在 Billing & plans 里恢复。 | 待固化 |
| E-2 | 改版前的 macOS 任务在 "Run Simulator vertical slice with recording" 失败，退出码 65。 | 从 run `47855207129` 取改版前截图时。 | 未修。原因待确认。 | 待固化 |
| E-3 | Windows 的 git 打不开 Docker 生成的 `.build/debug` 软链接，报 "Function not implemented"。 | 更早的清理工作中。 | 删工作树前，先单独删掉链接本身。 | 待固化 |

## 改版前就有的界面问题

三条都在改版前截图里确认过。

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-4 | 预览行直接显示 LaTeX 源码，如 `\frac{3}{x+1}`。 | 看改版前截图时。 | 未修。阶段 2 处理：预览行不再显示 LaTeX。 | 待固化（打算用排版转换器的测试） |
| E-5 | 编辑区和键盘之间大片空白。 | 看改版前截图时。 | 未修。阶段 2 处理：重排主屏。 | 待固化（打算用布局规则的测试） |
| E-6 | 变量页有两整行虚线空键。 | 看改版前截图时。 | 未修。阶段 3 处理：删掉空键。 | 待固化（打算用键盘测试断言没有空键） |

## 待确认

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-7 | 待确认：上游计划第 5 节的演示脚本写「输入 `√8` 得到 `2√2`」，但代码里平方根的精确结果看起来是直接拼成 `√8`。 | 读代码时。 | 待确认。要先写测试看实际结果。 | 待固化 |

## 阶段 0 做门禁时踩的坑

下表的 typecheck 指 `python scripts/gate/gate.py --only typecheck`。

| 编号 | 错误现象 | 在哪一步发现 | 修法 | 自动检查 |
|---|---|---|---|---|
| E-8 | Linux 的 Foundation 缺 `NSMapTable`、`CFIndex`、`CGLineCap`、`CGLineJoin`、`CGVector`。 | 阶段 0 类型检查。 | 已修。在 `scripts/gate/stubs/PlatformShim` 里补齐。 | typecheck |
| E-9 | Linux 上 `NSPredicate(format:)` 标为不可用。 | 阶段 0 类型检查。 | 已修。在 `XCUIStub` 里加了同名重载。 | typecheck（会编译 UI 测试目标） |
| E-10 | `swiftc -typecheck` 查不出缺 `return`、属性未初始化、Swift 6 数据竞争。 | 阶段 0 类型检查。 | 已修。门禁改用 `-c` 编译。 | typecheck：`scripts/gate/negative/shared/` 下的 `missing_return`、`uninitialized_property`、`data_race` 反例必须被拒 |
| E-11 | Linux 忽略 `@available`，用了超出 iOS 17 / macOS 14 的 API 也查不出来。 | 阶段 0 类型检查。 | 没修。只能靠审查，并且桩里不放新 API。 | 待固化 |
| E-12 | Swift 6 下，UI 测试里的非主线程方法报隔离错误。 | 阶段 0 类型检查。 | 已修。给 XCUI 桩类标上 `@preconcurrency @MainActor`。 | typecheck |
| E-13 | 桩里 `FocusState`、`AppStorage` 的初始化器写得不对，`CalculatorScreen` 报属性未初始化。 | 阶段 0 类型检查。 | 已修。改对访问级别，`FocusState` 的默认初始化器写进结构体本体。 | typecheck |
| E-14 | `swift:6.0` 镜像里没有 python。 | 阶段 0 写门禁。 | 已绕开。python 在宿主机跑，容器里只跑 swift。 | 待固化 |
| E-15 | 从 Git Bash 调 docker，要设 `MSYS_NO_PATHCONV=1`。 | 阶段 0 写门禁。 | 已绕开。门禁用 python 直接调 docker。 | 待固化 |
