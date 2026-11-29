# SwiftMath 可行性：能拿到格子的屏幕位置吗？

> 作者：Frontend　日期：2026-11-29（要求 12-04 前给结论，已提前）
> 依据：读源码 `github.com/mgriebling/SwiftMath`，`main` 分支，提交 `dc079d84dfdc2f782a124c1506d025ed15967f4e`（2026-11-25）。
> 对应：开发计划 R-1 难点、PRD §9 开放问题 3。

## 结论

**部分能。** 不改源码的情况下**不能**；fork 后改几行访问级别**能**。建议：fork SwiftMath，不切 SwaTex 或 MathLive。

| 问题 | 答案 | 一句话证据 |
|---|---|---|
| 能拿到每个显示块的宽、上高、下深吗 | **能** | `MTDisplay` 的 `ascent`、`descent`、`width` 是 `public` |
| 能拿到每个显示块在屏幕上的位置吗 | **不能（开箱）** | `MTDisplay.position` 没写 `public`，默认 internal，包外读不到 |
| 能遍历"分数的分子、分母"吗 | **能** | `MTFractionDisplay.numerator`、`.denominator` 是 `public fileprivate(set)` |
| 能遍历"根号的被开方数、次数"吗 | **不能（开箱）** | `MTRadicalDisplay` 整个类没写 `public`，包外看不到这个类型 |
| 能知道显示块对应公式树哪个原子吗 | **部分能** | `MTDisplay.range` 公开，是原子在**所属列表**里的下标区间，不是全局路径 |
| 有点选定位（点一下得到光标位置）吗 | **没有** | 全库搜 `hitTest`、`caret`、`closestPoint`、`indexForPoint`：零命中 |
| 空格子能画成虚线框吗 | **不能直接用** | 占位符 `MTMathAtomFactory.placeholder()` 是白方块字形 `UnicodeSymbol.whiteSquare`，要自己叠虚线框 |

## 证据（文件 → 类型/成员）

文件都在 `Sources/SwiftMath/MathRender/` 下。

**能拿到的（public）**

- `MTMathListDisplay.swift:38` `public class MTDisplay`：`ascent`（:86）、`descent`（:88）、`width`（:90）、`range: NSRange`（:94）、`hasScript`（:96）。
- `MTMathListDisplay.swift:231` `public class MTMathListDisplay`：`subDisplays: [MTDisplay]`（:249），一行里按顺序排的显示块。
- `MTMathListDisplay.swift:323` `public class MTFractionDisplay`：`numerator`、`denominator` 都是 `MTMathListDisplay?`，**位置相对父级**（源码注释原文："Its position is relative to the parent"）。
- `MTMathListDisplay.swift:116` `public class MTCTLineDisplay`：`line: CTLine!`、`atoms: [MTMathAtom]`。有 `CTLine` 就能用 `CTLineGetOffsetForStringIndex` 算一串字符里每个光标位的横坐标。
- `MTMathUILabel.swift:185` `public var displayList: MTMathListDisplay?`：整棵显示树的根，公开。
- `MTMathList.swift:190` `MTMathAtom.indexRange`：原子自己追踪的区间，`public`。

**拿不到的（internal）**

- `MTMathListDisplay.swift:92` `var position = CGPoint.zero`：没有 `public`。位置是"点选"和"画虚线框"的必要数据。
- `MTMathListDisplay.swift:429` `class MTRadicalDisplay`，及 :563 `MTGlyphDisplay`、:666 `MTLargeOpLimitsDisplay`、:782 `MTLineDisplay`、:844 `MTBoxDisplay`、:906 `MTStretchedGlyphDisplay`、:1016 `MTAccentDisplay`：都没有 `public`。其中根号、大运算符（∫、Σ 要用）是我们必须的。
- `MTMathListIndex.swift:53,56,59` `atomIndex`、`subIndexType`、`subIndex`：没有 `public`。这个类型有 `numerator`、`denominator`、`radicand`、`degree` 等子路径种类（:37 附近），设计上就是编辑用的，但**库里没有任何地方在用它**，也没有接到点选。
- 全库没有 `MTEditableMathUILabel` 之类的可编辑控件，没有光标、选区绘制。

## 为什么是"部分能"

1. 渲染树里**结构信息够**：分数有 `numerator`/`denominator`，每个显示块有 `range` 回指原子。
2. 但**坐标拿不出来**：`position` 是 internal。没有它，格子的屏幕矩形算不出，点选、光标、虚线框、吸入动画终点都做不了。
3. 点选定位、光标、选区、虚线框，**库里都不提供**，一定要我们自己写。库只提供"每块在哪、多大"。

## 建议做法：fork，补 5 类改动

改动都是**加访问级别和只读访问器**，不改排版算法，MIT 许可允许。

| # | 改动 | 位置 | 估计规模 |
|---|---|---|---|
| 1 | `MTDisplay.position` 改 `public internal(set)` | `MTMathListDisplay.swift:92` | 1 行 |
| 2 | 以下类改 `public`：`MTRadicalDisplay`、`MTLargeOpLimitsDisplay`、`MTLineDisplay`、`MTAccentDisplay`，并把 `radicand`、`degree`、`upperLimit`、`lowerLimit`、`inner` 等成员开成只读 | 同文件 | 约 10 行 |
| 3 | `MTMathListIndex` 的三个字段改 `public` | `MTMathListIndex.swift:53–59` | 3 行 |
| 4 | 新增 `func rect(in:) -> CGRect`：沿父链累加 `position`，返回显示块在标签坐标系里的矩形 | 新文件 `MTDisplay+Geometry.swift` | 约 40 行 |
| 5 | 新增 `func hitTest(_ point: CGPoint) -> 格子标识 + 格内位置`：先按显示树找最深的块，再对 `CTLine` 用 `CTLineGetStringIndexForPosition` | 同上 | 约 80 行 |

- 我们**自己的**格子标识来自 `MathEditorCore` 的公式树。目前 `Cursor.path` 只有 `[Cell]` 枚举（numerator、denominator、argument），没有稳定 id；同层有多个分数时分不清，需要 Backend 在冻结公式树时加上"节点下标路径"或节点 id（建议提给 Task A 评审）。渲染前把公式树转成 SwiftMath 的 `MTMathList`，同时记下"显示块 → 格子标识"映射表（靠 `range` + 遍历顺序）。点选命中显示块后，通过映射表查回格子标识。
- 空格子：公式树里空格子照常往 `MTMathList` 里放 `placeholder()` 原子；拿到它的 `rect(in:)` 后，用 SwiftUI `Canvas` 在上面叠虚线框和高亮。占位字形自己改成透明。
- 光标：画在 `rect(in:)` 的某个横坐标，竖线高 = 所在格的行高。

## 未验证的部分（本机没有 Xcode，只读了源码）

| 未验证项 | 影响 | 怎么验证 |
|---|---|---|
| fork 后 `position` 在分数、根号等嵌套里是否真的"相对父级"累加得对 | 点选会偏 | macOS CI 写测试：`3/(x+1)` 渲染后，断言分子矩形在分母矩形上方，且点分母中心 `hitTest` 返回分母格 |
| `MTMathUILabel` 在 SwiftUI 里的重绘开销，是否满足按键 < 16ms | 性能指标 R-10 | Instruments，三种机型 |
| Swift 6 严格并发是否编译通过。`Package.swift` 是 `swift-tools-version: 5.7`，没开严格并发 | 我们的 App 若是 Swift 6 模式，依赖库不一定报错，但要测 | CI 编译 |
| 多行排版（`preferredMaxLayoutWidth` 触发换行）下 `position` 是否仍按行累加 | 长式子的点选 | 同上，加用例 |
| 备选 SwaTex 是否更容易拿位置 | 只在 fork 不成立时才要 | **本次没有读 SwaTex 源码**，不下结论 |

## 兜底和决策点

- **推荐**：fork SwiftMath，Phase 1 第 2 周内用 macOS CI 跑上表前两项验证。通过则 PRD §9 开放问题 3 定为"SwiftMath fork 满足"。
- **退出条件**：如果"点分母中心得到分母格"在 3 个工作日内做不通，才启用 SwaTex 评估；MathLive + WKWebView 是技术选型文档里的最终兜底。
- **维护成本**：fork 后要跟上游合并。改动集中在 1 个新文件 + 约 15 行访问级别，冲突面小。
