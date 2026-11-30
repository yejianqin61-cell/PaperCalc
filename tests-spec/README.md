# tests-spec

Phase 1–2 的测试契约与用例库。三块内容互相独立，都由本目录的脚本生成并可重跑。

| 目录 | 内容 | 数量 | 消费方 |
|---|---|---:|---|
| `input-order/` | PRD §5.1 输入顺序用例：按键序列 → 公式树 → 光标 | 81 条，覆盖 13 行表 + 6 条补充规则 | `MathEditorCore` 单测 |
| `numeric/` | 数值对照用例，mpmath 50 位参考值 | 500 条，13 类 | `CalcEngine` IR 接口 |
| `cas/` | CAS 题库，sympy 复核答案 | 300 题（80/60/100/60） | SymEngine + Eigenmath 报告 |
| `cas/m2_cases.json` | M2 方程/图像参考用例，sympy 独立复核 | 9 条（方程 4 + 图像 5） | A1/A2 及后续 Phase B/C |

## 快速校验

```bash
python -I input-order/gen_input_order_cases.py
python -I input-order/validate_input_order_cases.py

python -I numeric/gen_numeric_cases.py
python -I numeric/verify_numeric_cases.py

python -I cas/gen_cas_bank.py
python -I cas/verify_cas.py
```

最后三条命令的期望输出：`OK: 81 cases ...`、`OK: 500/500 cases verified ...`、`OK: 300/300 verified ...`，以及同一脚本追加的 `OK: 9/9 M2 reference cases verified ...; mutations 9/9 rejected`。

CI 的 Linux job 用 Python 3.11 + `sympy==1.14.0` + `mpmath==1.3.0` 运行 `cas/verify_cas.py` 与 `input-order/validate_input_order_cases.py`；macOS job 仍只跑 Swift。

## 约定

- 所有 JSON 带 `schema` 与版本；输入顺序的树格式见 `input-order/SPEC.md`。
- 生成脚本确定性：无随机、无时间戳；重复运行字节一致，`cases_sha256` 不变。
- 期望值不来自被测代码：数值来自 mpmath + sympy 双算，CAS 来自 sympy + 二次校验，输入顺序来自 PRD 原文。
- M2 参考用例沿用 CAS 的字段命名，单独存 `cas/m2_cases.json`，不改动 300 题题库；方程区分精确/数值/无实根，图像存根、极值、断点与交点。
- `input-order` 里 `confidence = derived` 的用例是按 PRD 原则推导的，失败时先确认规则，不要直接改期望值。

## 当前缺口

- `input-order` 与 `docs/ir-draft.md` v0.1 的光标路径不一致：草案 `Cursor.path` 没有原子下标，只能定位最后一个根结构。详见 `input-order/SPEC.md` §8。
- 数值用例只覆盖弧度；DEG/RAD 换算属算前检验。
- CAS 只覆盖单变量实数范围；三角方程、方程组、复数根不在本批。
- M2 只有 9 条代表用例，不是完整函数题库；方程组、极坐标、参数图、三维图和多实根数值稳定性留给后续批次。
