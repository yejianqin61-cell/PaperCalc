# P6-2 改显示名、入口类名和包名

## 1. 这个任务在哪

- **阶段 6 门面与适配**，目标是装到 Mac 上能看到正式图标和名字。
- **本任务落地 R-10 品牌门面齐全** 的命名。
- **前置**：P6-1。**等它的**：P6-4 的一键脚本要用新包名启动。

## 2. 开发者需要知道的

**先读**

- `ios/PaperCalcApp/PaperCalcApp.swift` — 入口类名叫 `PaperCalcPrototypeApp`。
- `ios/project.yml` — 四个目标的包名带 `prototype`，没有显示名和版本号。
- `.github/workflows/ci.yml` — 它按目标名和用例名跑测试，这两样不能变。

**已定**

- `PaperCalcPrototypeApp`→`PaperCalcApp`，`LibBFCalculationDemoView`→`EngineProbeView`，`PrototypeWiringTests`→`AppWiringTests`。
- 包名 `com.papercalc.app`、`com.papercalc.app.mac`，UI 测试目标各加 `.uitests`。显示名 `PaperCalc`，版本 `1.0`。
- 无障碍标识和启动参数不改。

**边界与接缝**

- 接缝：门禁新规则，Swift 代码里出现首字母大写的 `Demo` 或 `Prototype` 就报错。

**运行**

- `python -m unittest discover -s scripts/gate/tests -p test_rules.py`
- `python scripts/gate/gate.py --only rules --only typecheck`

**会卡的地方**

- 如果某个脚本或工作流按旧包名启动 App，连它一起改，并在提交里写明。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 写命名规则和规则测试，跑一次确认现有代码被报出来。
3. 改名，改工程配置。
4. 跑门禁和受影响的测试，提交。

## 4. 测试用例

| 输入 | 期望 |
|---|---|
| `struct FooDemoView: View {}` | 报错并给出行号 |
| `"open-graph-demo-button"` | 放过 |
| `CommandLine.arguments.contains("--engine-demo")` | 放过 |
| 改名后的仓库 | 规则零问题 |
