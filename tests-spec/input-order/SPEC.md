# PaperCalc 输入顺序用例约定（FormulaTree JSON v0）

> 状态：**临时约定 v0**，等 Backend 的 IR 草案冻结后只改字段名，不改语义。
> 需求来源：`01-PRD-产品需求.md` §5.1（13 行结构表 + 6 条补充规则）。
> 消费方：`MathEditorCore` 单元测试。测试把编辑模型序列化成同一结构后做深比较。

## 1. 公式树

公式树是**格子的树**。每个格子（cell）是原子的有序列表；结构原子的每个槽位也是格子。
不插入隐式乘法节点，不把 `2+3` 预先折叠成表达式树——编辑模型保存的是书写顺序。

```json
{"schema": "papercalc.formula-tree/0", "root": {"kind": "cell", "items": [...]}}
```

空槽位就是空 items：`{"kind":"cell","items":[]}`。

### 1.1 原子

| kind | 字段 | 说明 |
|---|---|---|
| `number` | `text` 字符串 | 连续数字和一个小数点合成一个原子；保留用户输入文本，不做数值归一化 |
| `variable` | `name` 单字母 | `x` `y` `a` `b` `c` `k` `n` 等 |
| `constant` | `name` | `pi` 或 `e`；由 `pi` / `e` 键插入 |
| `operator` | `text`、`role` | `text` ∈ `+ - * / =`；`role` ∈ `binary` `prefix` |
| `fraction` | `numerator`、`denominator` 两个 cell | 分子 / 分母 |
| `power` | `base`、`exponent` 两个 cell | 底数是被吸入的前项，指数是格子 |
| `radical` | `index`（cell 或 `null`）、`radicand` cell | `null` = 平方根；`index` 为空 cell = n 次根但次数未填 |
| `log` | `base`（cell 或 `null`）、`argument` cell | `null` = `ln`；否则为 `logₐ` |
| `integral` | `lower`、`upper`、`body` cell，`variable` 字符串 | `lower`/`upper` 为空即不定积分；`dx` 由渲染层补，不存节点 |
| `sum` | `lower`、`upper`、`body` cell | 求和变量写在 `lower` 里（如 `k=1`），不单独存 |
| `derivative` | `variable` 字符串、`body` cell | `d/dx` |
| `function` | `name`、`argument` cell、`close` | `close` ∈ `ghost` `real` |
| `paren` | `content` cell、`close` | `close` ∈ `ghost` `real` |
| `abs` | `content` cell、`close` | `close` ∈ `ghost` `real` |

`close` 表示右括号状态：`ghost` = 灰色幽灵括号（还没输入 `)`），`real` = 用户输入过 `)`。
函数、括号、绝对值都用这一套；**幽灵括号不是独立节点**，挂在所属原子上。

## 2. 光标

光标 = `(path, position)`：

```json
{"path": [{"atom": 0, "slot": "denominator"}], "position": 0}
```

- `path` 从根格子开始，每一级先在当前格子里选第 `atom` 个原子，再进入它的 `slot` 格子。
- `position` 是最终格子里的插入位，取值 `0..items.length`；`0` = 第一个原子之前，`len` = 最后一个原子之后。
- 根格子：`path` 为 `[]`。
- 光标在空格子里是合法的：`position` 为 `0`。

## 3. 按键词表

`keys` 数组里只出现下列字符串。一个元素 = 一次按键（不是一次编辑合并）。

| 类别 | 键 |
|---|---|
| 数字 | `0`–`9`、`.` |
| 变量 | `x` `y` `a` `b` `c` `k` `n` |
| 常数 | `pi` `e` |
| 运算符 | `+` `-` `*` `/` `=` |
| 括号 | `(` `)` |
| 结构 | `fraction`（▭/▭）、`pow`（xⁿ）、`sq`（x²）、`sqrt`（√）、`nthroot`（ⁿ√）、`log_a`（logₐ）、`ln`、`integral`（∫）、`sum`（Σ）、`derivative`（d/dx）、`sin` `cos` `tan`、`abs` |
| 光标/编辑 | `left` `right` `backspace` `undo` `redo` `ac` |

显示字符与存储字符不同：`*` 显示 `×`，`/` 显示 `÷`，`-` 显示 `−`；JSON 里一律用 ASCII。

## 4. 输入规则

### 4.1 插入与吸收

- 原子键在光标 `position` 处插入，光标右移一位。
- **只有 `fraction`、`pow`、`sq` 吸收前项**；`sqrt`、`nthroot`、`log_a`、`ln`、`integral`、`sum`、`derivative`、函数键都是"先按结构、再填格子"的前缀结构，不吸收。
- 吸收范围 = 光标左侧**一个完整前项**：
  - 一个 `number`（多位数整体，不是最后一位）；
  - 一个 `variable`；
  - 一个 `paren` / `abs` / `function` 原子（无论 `close` 是 `ghost` 还是 `real`，都视为一个整体）；
  - 一个槽位都已填满的结构原子（`fraction`、`power`、`radical`、`log`、`integral`、`sum`、`derivative`）；未完成的结构不是前项。
  - 运算符不是前项；遇运算符停止。
- 吸收后：`fraction` 光标到分母 `0`；`pow` 光标到指数 `0`；`sq` 把指数填成 `number "2"`，光标落在新原子之后（"直接完成，光标在右侧"）。

### 4.2 光标落点（表 13 行）

| 结构 | 按键后光标 |
|---|---|
| `fraction` | 分母 `0`（有/无前项都一样） |
| `power` | 指数 `0` |
| `sq` | 新原子右侧（父格子里） |
| `radical`（`sqrt` / `nthroot`） | 被开方数 `0`；次数格用 `left` 或点选进入 |
| `log`（`log_a` / `ln`） | `log_a`：底数 `0`；`ln`：真数 `0` |
| `integral` | 下限 `0` → `right` 到上限 → `right` 到被积式 |
| `sum` | 下限 `0` → `right` 到上限 → `right` 到通项 |
| `derivative` | 表达式 `0` |
| `function` | 参数 `0` |
| `paren` / `abs` | 内容 `0` |

### 4.3 幽灵括号

- 按 `(` / `abs` / 函数键时，右括号是 `ghost`。
- 按 `)` 时匹配**最近一个祖先格子里**的 `ghost` 原子，把它改成 `real`，光标移到该原子之后；没有可匹配的 `ghost` 时按键被忽略（树和光标都不变）。
- `)` 不新增 `operator` 或 `paren` 原子，只改状态。

### 4.4 跳出格子

- 默认 `operatorAutoExit = false`：在指数、分母等格子里按 `+ - * /` 留在当前格子内。
- `right` 在格子末尾先进入同一结构的下一个槽位开头；走完最后一个槽位才跳出到父格子该原子之后。`left` 在格子开头先进入上一个槽位末尾；走到第一个槽位开头才回到结构之前。
- 槽位书写顺序：fraction 分子→分母；power 底数→指数；radical 次数（有次数时）→被开方数；log 底数（有底数时）→真数；integral 下限→上限→被积式；sum 下限→上限→通项。只有一个槽位的结构走完后直接跳出。
- `settings.operatorAutoExit = true` 时，运算符先跳出格子再插入父格子。用例通过 `settings` 字段覆盖默认值。

### 4.5 结构化删除

- `backspace` 在空格子（`position == 0` 且 `items` 为空）里：拆掉所在结构，内容回到父格子原位置，光标落回内容之后。
  - 空分母的 `fraction` → 分子内容回到父格子，分数原子消失。
  - 空参数的 `function` → 整个函数消失。
  - 空指数的 `power` → 底数回到父格子，幂原子消失（与"绝不出现删掉一半结构"一致，**推导规则**）。
  - 空根号 / 空括号 / 空绝对值 → 整个结构消失（**推导规则**）。
- `backspace` 在非空格子里：删掉光标前一个字符/原子，结构保留。

### 4.6 光标移动

- `left` / `right` 按书写顺序跨格子移动：分母开头向左 → 分子末尾 → 分数之前。
- 在根格子两端继续按方向键，光标夹在 `0` / `len`，不越界。
- 点选定位、触控板拖动依赖界面坐标，**不在本用例集断言**，由前端 UI 清单覆盖。

### 4.7 撤销/重做

- 一次按键 = 一个撤销步（多字符输入不合并）。至少保留 50 步。
- `undo` 在空栈上无变化；`redo` 在无重做项时无变化。
- 撤销后产生新的编辑时，清空旧的重做分支；此后 `redo` 无变化。

## 5. 用例文件格式

`cases.json`：

```json
{
  "schema": "papercalc.input-order-cases/0",
  "formula_tree_schema": "papercalc.formula-tree/0",
  "generated_by": "gen_input_order_cases.py",
  "count": 81,
  "cases": [
    {
      "id": "IO-001",
      "prd_ref": "§5.1 表-01 分数 a/b",
      "rule": "fraction.absorb-front-term",
      "description": "输入 3 后按分数键，3 被吸成分子，光标进分母",
      "confidence": "prd-explicit",
      "keys": ["3", "fraction"],
      "selection": null,
      "settings": null,
      "expected_tree": {"schema": "papercalc.formula-tree/0", "root": {"kind": "cell", "items": []}},
      "expected_cursor": {"path": [], "position": 0},
      "ui_expectations": null,
      "notes": "",
      "also_covers": []
    }
  ]
}
```

- `confidence`：`prd-explicit` = PRD 原文；`derived` = 按 PRD 原则推导，等 PM/Backend 确认；`prd-conflict-resolved` = PRD 内部冲突，已按第 6 节取舍。
- `selection`：非空时表示"重放完前 `after_keys` 个键后，在 `path` 指向的格子里选中 `range`（`[start, end)` 原子下标），再继续重放剩下的键"。`path` 为 `[]` 即根格子。
- `settings`：非空时覆盖默认编辑设置。
- `ui_expectations`：界面层断言（如吸入动画 150ms），核心单测忽略。
- `also_covers`：该用例顺带覆盖的 PRD 条目，只用于覆盖统计，不改变断言。

## 6. PRD 内部冲突与取舍

1. **表"幂"行**写"按 `→` 或继续输入运算符自动跳出"，**补充规则"跳出格子"**写"默认留在格子内（因为 x^(2+1) 常见）"。
   取舍：以补充规则为准，默认留在格子内；`→` 跳出；`operatorAutoExit = true` 复现表行的行为。PRD §9 开放问题 2 的 A/B 测试只改默认值，不改规则。
2. **`nthroot` 光标**：表行写"光标先进被开方数，次数格可点选或按 ← 进入"。用例按此实现；从被开方数末尾进入次数格需要按两次 `left`（第一次到被开方数开头，第二次进次数格）。
3. **积分变量可改**：PRD 未定义进入变量格的按键。用例只断言默认 `variable = "x"`；改变量交互列为待 PM 确认，不在本批用例里发明按键。
4. **求和变量**：`sum` 节点不单独存变量，变量写在 `lower` 格子（`k=1`），避免和 PRD 的"下标"说法冲突。

## 7. 后端接入

1. 用 `keys` 重放输入，`MathEditorCore` 序列化成 `papercalc.formula-tree/0`。
2. 深比较 `expected_tree`；光标比较 `path` + `position`。
3. `confidence = derived` 的用例失败时先找 PM/测试确认规则，不要直接改期望值。
4. IR 草案字段名不同：改本文件的映射和生成器字段名，保留所有语义与编号。

## 8. 与 `docs/ir-draft.md` v0.1 的对齐

对应 `Sources/MathEditorCore/MathEditor.swift`：

| 本约定 | Swift 草案 | 序列化规则 |
|---|---|---|
| `number.text` | `.number(String)` | `{"kind":"number","text":"12"}` |
| `variable.name` | `.variable(String)` | 同上 |
| `operator.text` | `.operatorSymbol(String)` | 本约定另有 `role`（binary/prefix），序列化时按前后项推导 |
| `fraction.numerator/denominator` | `.fraction([FormulaNode],[FormulaNode])` | 两个数组各包成 `{"kind":"cell","items":[...]}` |
| `function.name/argument/close` | `.function(String,[FormulaNode],ghostClose:Bool)` | `close` = `ghostClose ? "ghost" : "real"` |
| 空 cell `{"kind":"cell","items":[]}` | `.empty` 哨兵 | `[.empty]` 与 `[]` 都序列化为空 cell；写回时省略 `.empty` |
| `path[].atom` + `path[].slot` | `Cursor.path: [CursorPath]`（`atom: Int` + `slot: Cell`） | 同名同义，逐级直接映射 |
| `position` | `Cursor.position` | 同名同义，直接映射 |

**已知差距，不在本批用例里掩盖**：

1. ~~草案 `Cursor.path` 没有原子下标~~ 已解决：`0a74747` 起 `CursorPath` 含 `atom` 与 `slot`，嵌套路径可逐级直接映射。

2. 草案只实现了 `fraction` 和函数键 `sin`/`cos`/`tan`/`log`/`ln`；`pow`、`sq`、`sqrt`、`nthroot`、`integral`、`sum`、`derivative`、`paren`、`abs` 以及选择区、`settings` 属 Phase 3，本用例集提前把契约写死。嵌套格子编辑已于 `355db20` 实现，不再算差距。
3. 草案 `input` 的键名是 `"fraction"`；本约定已改用同名键。其余键（`pow`、`sqrt` 等）由 Backend 在 Phase 3 增加。
4. 草案的 `.empty` 哨兵与空数组混用会产生两种"空"；序列化适配层统一成空 cell，避免测试双重标准。

## 9. 执行现状（2026-11-29，代码 `0f7f5fe`；基线 `86073eb`）

`MathEditorCore` 当前支持数字、变量、四则运算符、分数、函数、圆括号和左右光标键。嵌套格编辑已启用。可执行清单由 `report_executable_subset.py` 根据固定用例生成。

81 条用例中 27 条可执行，逐条回放 27/27 通过，54 条尚未执行。可执行 id 为：

`IO-001`–`IO-007`、`IO-036`–`IO-046`、`IO-055`、`IO-059`–`IO-061`、`IO-072`–`IO-076`

54 条未执行的阻塞原因可重叠：未支持按键 51 条、选区 5 条、设置 2 条。嵌套不是当前阻塞原因；IO-006（二级分数格）已通过。

`executable-subset.json` 只保留一个 `generated_from_commit` 字段；`runnable` 与 `blocked` 无交集，全部 id 不重不漏。`replay-results.json` 与可执行 id 一一对应。PR #1 分支接入 main 的提交 `86073eb` 后，已按该基线重生成这些结果。
