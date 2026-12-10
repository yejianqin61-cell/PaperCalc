# P0-3 三条规则：无注释、标识符保留、核心模块不动

## 1. 这个任务在哪

- **阶段 0 本机能证明界面代码可编译**。
- 推动 R-15 新增代码不写注释、R-14 一条命令的本机门禁。
- 开始前：无。等它的：P0-4 门禁入口脚本。

## 2. 开发者需要知道的

**先读**

- `docs/visual-redesign/plan.md` — R-15 的验收和上游约束
- `ios/PaperCalcAppUITests/PaperCalcAppUITests.swift` — 标识符怎么被引用
- `Sources/PaperCalcUI/App/CalculatorScreen.swift` — 标识符怎么声明，有插值写法

**已经定了**

- 基线是 `main` 分支；只检查相对基线新增的行（计划 R-15）。
- 核心模块指 `Sources/MathEditorCore` 和 `Sources/MathSolverCore`（上游 §0）。

**边界和测试入口**

- 模块 `scripts/gate/rules.py`，纯 Python 标准库。
- 接口：`find_comments(path, text) -> list[tuple[int, str]]`，行号从 1 开始。
- 接口：`extract_identifiers(text) -> set[str]`，插值统一写成 `\()`。

**运行**

- `python -m unittest discover -s scripts/gate/tests`

**可能卡住**

- Swift 多行字符串、正则字面量里的 `//`：宁可漏报特殊写法，不可把普通网址字符串报成注释。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 实现 `find_comments`，支持 `.swift`、`.py`、`.sh`、`.yml`、`.yaml`、`.ps1`、`.html`、`.css`、`.js`。
3. 实现 `extract_identifiers`。
4. 实现核心模块未改动检查：`git diff` 基线，路径下零改动。
5. 跑单元测试。
6. 提交。

## 4. 测试用例

| 用例 | 输入 | 期望 | 入口 |
|---|---|---|---|
| 1 | Swift：`let a = 1 // note` | 报第 1 行 | `find_comments` |
| 2 | Swift：`let u = "https://example.com"` | 空列表 | `find_comments` |
| 3 | Python：首行 shebang，第二行 `x = "#1"` | 空列表 | `find_comments` |
| 4 | YAML：`name: x  # why` | 报第 1 行 | `find_comments` |
| 5 | `.accessibilityIdentifier("matrix-\(name)-\(row)")` | 含 `matrix-\()-\()` | `extract_identifiers` |
