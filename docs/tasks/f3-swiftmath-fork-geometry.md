# Task F3 — SwiftMath fork：开放位置并加 rect / hitTest

## 1. 所在阶段

- **Phase 1 编辑器原型**；**本任务验证 R-1 的难点**：SwiftMath 能否返回格子屏幕位置。
- 做法见 `docs/swiftmath-feasibility.md`（结论：部分能，fork 后能）。
- **前置**：macOS 构建环境、GitHub 私有 fork。**后续等它**：F2。

## 2. 开发者须知

**先读**
- `docs/swiftmath-feasibility.md` — 5 类改动清单和行号。
- 上游 `Sources/SwiftMath/MathRender/MTMathListDisplay.swift` — `position`（:92）与各 Display 类。
- 上游 `MTMathListIndex.swift` — 字段访问级别。

**已定**
- 只加访问级别和只读访问器，**不改排版算法**。
- 新增代码放新文件 `MTDisplay+Geometry.swift`，方便合并上游。
- fork 的 MIT 许可保留，README 写明改了什么。
- 退出条件：3 个工作日内做不通"点分母中心得到分母格"，停止并上报，不自己切 SwaTex。

**边界**
- 只改 fork 仓库。不碰 PaperCalc 主仓库代码。

**运行**（macOS / CI）
- `swift test` （在 fork 仓库）

**未知**
- `position` 在嵌套里是否按父级累加。测试 2 不过就**停下并升级**，不要改算法。
- 多行换行（`preferredMaxLayoutWidth`）下坐标是否正确，列为单独用例，失败只记录不修。

## 3. 工作步骤

1. 读第 2 部分，用一句话复述任务。→ 一行复述。
2. fork `mgriebling/SwiftMath` 到私有仓库，记上游提交 `dc079d84`。→ 仓库地址。
3. 写红灯测试 1–3。→ 失败。
4. 改访问级别（feasibility 表 #1–#3）。→ 编译过。
5. 写 `rect(in:)`（#4）。→ 测试 1、2 绿。
6. 写 `hitTest`（#5）。→ 测试 3 绿。
7. 跑 `swift test`，提交，README 记录改动。→ 一个 commit。

## 4. 测试用例

| 用例 | 输入 | 期望 | 接缝 |
|---|---|---|---|
| 1 | 渲染 `\frac{3}{x+1}` | 分子矩形的 maxY 小于分母矩形的 minY（分子在上，数学常识） | `rect(in:)` |
| 2 | 同上 | 分母矩形的水平中心与分子矩形的水平中心相差 ≤ 分母宽度的一半（分数居中） | `rect(in:)` |
| 3 | 点分母矩形中心 | 命中的是分母显示块，不是分子 | `hitTest` |
| 4 | 点分数外右侧空白 | 命中根列表末尾位置 | `hitTest` |
