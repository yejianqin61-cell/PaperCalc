# M1 P3-05：点选光标与触控板拖动

## 1. 任务位置

- Phase 3 编辑器全部输入规则：PRD §5.1 每条输入都能在 App 演示，模型单测覆盖率 ≥90%。
- 本任务接通点选命中和触控板式拖动；不实现公式节点操作。
- 开始前：P3-01 格子路径与 P3-02 左右导航已稳定；后续 P3-06 依赖交互 seam。

## 2. 开发者须知

**先读**
- `Tests/PaperCalcUITests/MathEditorViewTests.swift` — 当前编辑器 UI 测试。
- `Tests/PaperCalcUITests/PrototypeWiringTests.swift` — 视图与模型接线。
- `Sources/MathEditorCore/MathEditor.swift` — 光标路径与左右移动。
- `design/editor-visual-spec.md` — 当前编辑器呈现规格。
- `Package.swift` — 测试平台及目标。

**已定**
- PRD §5.1：点击公式任意位置定位；键盘区长按进入触控板模式并拖动；左右键按书写顺序跨格移动。
- 当前 `Package.swift` 没有 App target，只有 UI library 和 UI 测试 target；因此测试不能证明完整 App 演示。

**边界与接口**
- 使用 `PaperCalcUI` 编辑视图和 `MathEditorViewTests` seam；核心位置映射复用 P3-01/02 模型。
- 不改键盘分页、撤销栈或求值行为。

**运行**
- `swift test --filter PaperCalcUITests`
- `swift build`

**未知**
- PRD 未规定触控板激活阈值和点选到格内索引的视觉映射；若设计稿没有明确答案，先停并询问。
- 若 Swift Package UI 测试无法提供 iOS 触控手势环境，报告阻塞，不把模拟 seam 当真机验证。

## 3. 工作步骤

1. 阅读本节并用一句话复述范围。
2. 检查视图是否能映射布局位置到模型游标。
3. 用现有 UI 测试入口增加点选、格间左右移动和长按拖动用例。
4. 接通点击映射及触控板模式的开始、移动、结束。
5. 运行指定 UI 测试和构建。
6. 记录未验证的设备手势；触发停止条件则汇报，否则提交。

## 4. 验收用例

| 用例 | 输入 | 预期 | seam |
|---|---|---|---|
| 1 | 点击表达式中间位置 | 光标落在对应公式位置 | `MathEditorViewTests` |
| 2 | 左右键到分数边界 | 按书写顺序进入相邻格 | 核心光标 seam |
| 3 | 长按键盘区并拖动 | 光标随拖动位置更新 | `MathEditorViewTests` |
| 4 | 结束拖动 | 触控板模式结束 | `MathEditorViewTests` |
