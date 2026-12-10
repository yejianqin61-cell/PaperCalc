# P0-1 桩模块让现有界面代码通过类型检查

## 1. 这个任务在哪

- **阶段 0 本机能证明界面代码可编译**，目标是 Windows 上一条命令验证界面代码。
- 推动 R-14 一条命令的本机门禁：先让类型检查这一层成立。
- 开始前：无。等它的：P0-2 两种平台各检查一遍、P0-4 门禁入口脚本。

## 2. 开发者需要知道的

**先读**

- `Package.swift` — 界面目标依赖哪些模块，哪些只在苹果平台有
- `Sources/PaperCalcUI/App/CalculatorScreen.swift` — 用到哪些 SwiftUI 接口
- `../SwiftMath-fork/Sources/SwiftMath` — 公式库的真实签名（固定版本 `8772da8`）
- `ios/PaperCalcApp/PaperCalcApp.swift` — App 入口用到什么

**已经定了**

- 桩只提供声明，函数体直接崩溃即可（计划阶段 0）。
- 改版前代码零改动通过；报错一律改桩，不改源码。
- 公式库的桩照抄真实签名，不凭记忆。

**边界和测试入口**

- 只新增 `scripts/gate/`。不改 `Sources/`、`ios/`。
- 入口：`python scripts/gate/gate.py --only typecheck`。

**运行**

- `python scripts/gate/gate.py --only typecheck`

**可能卡住**

- 结果构造器嵌套太深导致类型推断超时：换更简单的重载，仍超时就停下上报。

## 3. 步骤

1. 读上面四处，用一句话复述任务。
2. 写容器内检查脚本：复制源码、去掉 `#Preview`、把 `os(iOS)` 换成编译开关。
3. 编出 SwiftUI、UIKit、SwiftMath、Charts、CoreText 五个桩模块。
4. 对界面源码和 App 入口做类型检查，按报错逐个补桩，直到零错误。
5. 故意写一处错误，确认命令变红，再撤掉。
6. 提交。

## 4. 测试用例

| 用例 | 输入 | 期望 | 入口 |
|---|---|---|---|
| 1 | 改版前源码 | 退出码 0 | `--only typecheck` |
| 2 | 主屏里调用不存在的模型方法 | 退出码非 0，指出文件和行 | 同上 |
| 3 | 视图里引用不存在的语义色 | 退出码非 0 | 同上 |
