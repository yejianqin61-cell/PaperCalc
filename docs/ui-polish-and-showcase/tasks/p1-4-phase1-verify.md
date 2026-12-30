# Task Brief: p1-4-phase1-verify

## 1. Where this task sits

- **Phase 1 — 界面高级感与布局缺陷收口**，目标是确认阶段 1 全部改动通过全量门禁且零回归。
- **本任务收口 R-1 至 R-4**：运行全量门禁单测与三关门禁。
- **Starts after**：`p1-1-graph-polish`、`p1-2-home-card-keyboard`、`p1-3-matrix-history`。**Waits on it**：Phase 2。

## 2. What the developer needs to know

**Read first**

- `docs/ui-polish-and-showcase/plan.md` — 核对 Phase 1 全部交付物是否齐全。
- `scripts/gate/gate.py` — 全量三关门禁入口。

**Settled**

- 所有改动仅限 `Sources/PaperCalcUI`、`Tests/PaperCalcUITests`、`docs/`，不触碰 `Sources/MathEditorCore` 与 `Sources/MathSolverCore`。

**Edges and seam**

- 不改动生产代码；仅在门禁报错时单独修复并独立 commit。
- Seam：全量 `unittest` + `gate.py`。

**Run**

- `python3 -m unittest discover -s scripts/gate/tests`
- `python3 scripts/gate/gate.py`

**Unknowns**

- 无。

## 3. The workflow

1. 核对工作树仅包含已提交的 Phase 1 改动，用一句话复述任务。
2. 运行 `python3 -m unittest discover -s scripts/gate/tests`。
3. 运行全量 `python3 scripts/gate/gate.py`（rules + typecheck + 全部 Swift 单测）。
4. 确认 0 失败、0 规则问题后进入 Phase 2。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | 门禁单测 | 全部通过（0 failures） | `unittest` |
| 2 | 全量三关门禁 | rules 0 问题，双端 typecheck 通过，全部 Swift 测试通过 | `gate.py` |
