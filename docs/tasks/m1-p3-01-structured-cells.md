# M1 P3-01：结构化格子输入顺序

## 1. 任务位置

- Phase 3 编辑器全部输入规则：PRD §5.1 每条输入都能在 App 演示，模型单测覆盖率 ≥90%。
- 本任务建立幂、平方、根、n 次根、对数、积分、求和、导数的结构和格子顺序。
- 开始前无需其他 P3 brief；P3-02 与 P3-06 等待本任务结构稳定。

## 2. 开发者须知

**先读**
- `tests-spec/input-order/SPEC.md` — Phase 3 完整树 schema、键词表和格子顺序。
- `Sources/MathEditorCore/MathEditor.swift` — 现有节点、输入分发和光标路径。
- `Tests/MathEditorCoreTests/MathEditorCoreTests.swift` — 当前输入顺序断言。
- `tests-spec/input-order/executable-subset.json` — 当前已可回放与阻塞的 case 清单。

**已定**
- `tests-spec/input-order/SPEC.md` §1–4 冻结结构节点和完整格子顺序；PRD §5.1 是产品来源。
- expected tree/cursor 直接依 SPEC §4 和 PRD §5.1 手写，不从实现推导。
- 当前 Swift `FormulaNode` 仍落后于 SPEC §1 的 power、radical、log、integral、sum、derivative、abs 节点；SPEC 已定 schema，无须重新设计。`Package.swift` 没有 App target，iOS App shell 在 `ios/project.yml`，由 macOS CI 构建；Windows 无法验收 App 演示。仓库暂无覆盖率收集命令，90% 指标目前不可验。若 SPEC 与源码生成的实际调用约定冲突，停止并反馈。

**边界与接口**
- 使用现有 `MathEditor.input(_:)` seam；实现结构化节点和格子光标，不实现新的 UI 交互或求值。
- 节点按 SPEC §1 增补；`Cell` 槽位需包含 exponent、radicand、index、base、lower、upper、body 等新增节点使用的槽位。本任务不做 constant；不扩展 MathIR 的求值或运算优先级语义。
- 为保持 `PaperCalcUI` 编译，可在 `SnapshotToMathList.swift` 和 `AbsorbAnimator.swift` 的穷尽匹配中加入新节点分支。仅做静态显示/匹配适配，不能以占位文本或丢失子格内容宣称 UI 已验收；若现有渲染 API 无法表达新结构，停止并反馈具体缺口。

**运行**
- `swift test --filter MathEditorCoreTests`
- `swift build`

**未知**
- `tests-spec/input-order/SPEC.md` 已固定节点字段、积分变量 `x`、输入 key 名及光标顺序。若执行中发现 SPEC 内自相矛盾，停止并引用冲突条款。
- 指数格运算符默认留在格内，按 `right` 跳出；SPEC §4.4 已解决 PRD 冲突。

## 3. 工作步骤

1. 阅读本节并用一句话复述范围。
2. 核对 `MathEditor.input(_:)` 是否仍是核心测试 seam，记录结果。
3. 为每种可表达格子顺序添加独立失败用例。
4. 实现经确认的节点和格子游标顺序。
5. 运行指定测试和构建，记录未覆盖结构。
6. 若仍缺节点决策，停止提交并汇报；否则提交本任务。

## 4. 验收用例

| 用例 | 输入 | 预期 | seam |
|---|---|---|---|
| 1 | 输入 `x` 后按 `pow` | power(base:[x], exponent:[])，光标在 exponent[0] | `input(_:)` |
| 2 | 输入 `x` 后按 `sq` | power(base:[x], exponent:[2])，光标在 power 之后 | `input(_:)` |
| 3 | 按 `sqrt` 后输入 `4` | radical(index:null, radicand:[4])，光标在 radicand[1] | `input(_:)` |
| 4 | 输入 `log_a`、底数 `2`、`right`、真数 `8` | log(base:[2], argument:[8])，光标在 argument[1] | `input(_:)` |
| 5 | 输入 `integral, 0, right, 1, right, x` | integral(lower:[0], upper:[1], body:[x], variable:"x")，光标在 body[1] | `input(_:)` |
| 6a | 输入 `sum, right, right` | sum(lower:[], upper:[], body:[])，光标在 body[0] | `input(_:)` |
| 6b | 输入 `derivative` | derivative(variable:"x", body:[])，光标在 body[0] | `input(_:)` |
