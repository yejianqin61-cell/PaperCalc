#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate PaperCalc input-order cases for PRD 5.1.

Deterministic: no randomness, no timestamps. Run with `python -I`.

Outputs (next to this script):
  cases.json      the case library consumed by MathEditorCore unit tests
  coverage.json   PRD row/rule -> case ids
  coverage.md     human-readable coverage matrix
"""
from __future__ import annotations

import json
import os
import sys

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

HERE = os.path.dirname(os.path.abspath(__file__))
SCHEMA = "papercalc.formula-tree/0"
CASES_SCHEMA = "papercalc.input-order-cases/0"

# ---------------------------------------------------------------- tree helpers


def C(*items):
    return {"kind": "cell", "items": list(items)}


def N(text):
    return {"kind": "number", "text": str(text)}


def V(name):
    return {"kind": "variable", "name": name}


def CONST(name):
    return {"kind": "constant", "name": name}


def OP(text, role="binary"):
    return {"kind": "operator", "text": text, "role": role}


def FR(num=None, den=None):
    return {"kind": "fraction",
            "numerator": C() if num is None else num,
            "denominator": C() if den is None else den}


def PW(base=None, exponent=None):
    return {"kind": "power",
            "base": C() if base is None else base,
            "exponent": C() if exponent is None else exponent}


def RAD(index=None, radicand=None):
    return {"kind": "radical", "index": index,
            "radicand": C() if radicand is None else radicand}


def LOG(base=None, argument=None):
    return {"kind": "log", "base": base,
            "argument": C() if argument is None else argument}


def FNC(name, argument=None, close="ghost"):
    return {"kind": "function", "name": name,
            "argument": C() if argument is None else argument,
            "close": close}


def PAR(content=None, close="ghost"):
    return {"kind": "paren",
            "content": C() if content is None else content,
            "close": close}


def ABS(content=None, close="ghost"):
    return {"kind": "abs",
            "content": C() if content is None else content,
            "close": close}


def INT(lower=None, upper=None, body=None, variable="x"):
    return {"kind": "integral",
            "lower": C() if lower is None else lower,
            "upper": C() if upper is None else upper,
            "body": C() if body is None else body,
            "variable": variable}


def SUM(lower=None, upper=None, body=None):
    return {"kind": "sum",
            "lower": C() if lower is None else lower,
            "upper": C() if upper is None else upper,
            "body": C() if body is None else body}


def DER(body=None, variable="x"):
    return {"kind": "derivative", "variable": variable,
            "body": C() if body is None else body}


def T(root):
    return {"schema": SCHEMA, "root": root}


def CUR(position, *steps):
    return {"path": [{"atom": a, "slot": s} for a, s in steps], "position": position}


# ---------------------------------------------------------------- case builder

CASES = []


def add(prd_ref, rule, description, keys, expected_tree, expected_cursor,
        confidence="prd-explicit", selection=None, settings=None,
        ui_expectations=None, notes="", also_covers=None):
    case = {
        "prd_ref": prd_ref,
        "rule": rule,
        "description": description,
        "confidence": confidence,
        "keys": list(keys),
        "selection": selection,
        "settings": settings,
        "expected_tree": expected_tree,
        "expected_cursor": expected_cursor,
        "ui_expectations": ui_expectations,
        "notes": notes,
        "also_covers": list(also_covers or []),
    }
    CASES.append(case)


# ------------------------------------------------------- 5.1 table 1: fraction
add("§5.1 表-01 分数 a/b", "fraction.absorb-front-term",
    "输入 3 后按分数键，3 被吸成分子，光标进分母",
    ["3", "fraction"], T(C(FR(C(N("3")), C()))), CUR(0, (0, "denominator")))

add("§5.1 表-02 分数（无前项）", "fraction.empty",
    "直接按分数键，得到空分数，光标在分子",
    ["fraction"], T(C(FR(C(), C()))), CUR(0, (0, "numerator")))

add("§5.1 表-01 分数 a/b", "fraction.absorb-multi-digit",
    "输入 12 后按分数键，整个数字串 12 被吸入，不是只吸最后一位",
    ["1", "2", "fraction"], T(C(FR(C(N("12")), C()))), CUR(0, (0, "denominator")))

add("§5.1 表-01 分数 a/b", "fraction.decimal-numerator",
    "输入 3.14 后按分数键，小数整体作为分子",
    ["3", ".", "1", "4", "fraction"], T(C(FR(C(N("3.14")), C()))),
    CUR(0, (0, "denominator")))

add("§5.1 表-01 分数 a/b", "fraction.fill-denominator",
    "3 被吸成分子后，分母连续输入 x+1，光标停在分母末尾",
    ["3", "fraction", "x", "+", "1"],
    T(C(FR(C(N("3")), C(V("x"), OP("+"), N("1"))))),
    CUR(3, (0, "denominator")))

add("§5.1 表-01 分数 a/b", "fraction.nested",
    "在分母里再按分数键，分母里的 1 被吸成子分数的分子，光标进子分母",
    ["3", "fraction", "x", "+", "1", "fraction"],
    T(C(FR(C(N("3")), C(V("x"), OP("+"), FR(C(N("1")), C()))))),
    CUR(0, (0, "denominator"), (2, "denominator")),
    notes="光标路径两层，验证嵌套格子的 path 解析。")

add("§5.1 表-01 分数 a/b", "fraction.right-exits",
    "分母输入 x 后按 →，光标跳出分数，落在分数右侧",
    ["3", "fraction", "x", "right"],
    T(C(FR(C(N("3")), C(V("x"))))), CUR(1))

# ---------------------------------------------------------- 5.1 table 3/4: power
add("§5.1 表-03 幂 xⁿ", "power.absorb-base",
    "输入 x 后按 xⁿ，x 成为底数，光标进指数",
    ["x", "pow"], T(C(PW(C(V("x")), C()))), CUR(0, (0, "exponent")))

add("§5.1 表-04 平方 x²", "square.complete-and-move-right",
    "输入 x 后按 x²，指数直接填 2，光标落在幂的右侧",
    ["x", "sq"], T(C(PW(C(V("x")), C(N("2"))))), CUR(1))

add("§5.1 表-03 幂 xⁿ", "power.operator-stays-in-exponent",
    "在指数里按 + 继续输入，默认留在指数格内（x^(2+1)）",
    ["x", "pow", "2", "+", "1"],
    T(C(PW(C(V("x")), C(N("2"), OP("+"), N("1"))))),
    CUR(3, (0, "exponent")),
    confidence="prd-conflict-resolved",
    also_covers=["§5.1 补充-03 跳出格子"],
    notes="PRD 表行说运算符自动跳出，补充规则说默认留在格子内；按补充规则。")

add("§5.1 表-03 幂 xⁿ", "power.right-exits",
    "指数输入 2 后按 →，光标跳出幂，落在幂的右侧",
    ["x", "pow", "2", "right"],
    T(C(PW(C(V("x")), C(N("2"))))), CUR(1))

add("§5.1 表-03 幂 xⁿ", "power.exit-then-operator",
    "跳出幂后再按 +，运算符落在根格子而不是指数里",
    ["x", "pow", "2", "right", "+", "1"],
    T(C(PW(C(V("x")), C(N("2"))), OP("+"), N("1"))), CUR(3),
    also_covers=["§5.1 补充-03 跳出格子"])

add("§5.1 表-03 幂 xⁿ", "power.nested-right-assoc",
    "2 → xⁿ → 3 → xⁿ → 2，指数里的 3 再成为内层底数，形成 2^(3^2)",
    ["2", "pow", "3", "pow", "2"],
    T(C(PW(C(N("2")), C(PW(C(N("3")), C(N("2"))))))),
    CUR(1, (0, "exponent"), (0, "exponent")),
    notes="只断言书写结构，优先级/结合性由 IR 解析，属 L3 歧义用例。")

add("§5.1 表-03 幂 xⁿ", "power.absorb-completed-structure",
    "分数写完后按 xⁿ，整个已完成分数被吸成底数",
    ["1", "fraction", "2", "right", "pow", "3"],
    T(C(PW(C(FR(C(N("1")), C(N("2")))), C(N("3"))))),
    CUR(1, (0, "exponent")),
    also_covers=["§5.1 补充-02 前项判定"])

add("§5.1 表-03 幂 xⁿ", "power.negative-base-binds-number-only",
    "负号后输入 2 再按 xⁿ，只有 2 成为底数，负号留在幂外（-(2^2)）",
    ["-", "2", "pow", "2"],
    T(C(OP("-", "prefix"), PW(C(N("2")), C(N("2"))))),
    CUR(1, (1, "exponent")),
    notes="对应 PRD L3 例 −3²；输入顺序用例只断言结构。")

# ------------------------------------------------------------ 5.1 table 5/6: root
add("§5.1 表-05 根号 √", "sqrt.prefix-empty",
    "按 √ 得到空根号，光标在根号内",
    ["sqrt"], T(C(RAD(None, C()))), CUR(0, (0, "radicand")))

add("§5.1 表-05 根号 √", "sqrt.fill-radicand",
    "根号内输入 2+1，光标停在根号内末尾",
    ["sqrt", "2", "+", "1"],
    T(C(RAD(None, C(N("2"), OP("+"), N("1"))))),
    CUR(3, (0, "radicand")))

add("§5.1 表-06 n 次根", "nthroot.prefix-radicand-first",
    "按 ⁿ√ 得到空根号，光标先落在被开方数，次数格为空",
    ["nthroot"], T(C(RAD(C(), C()))), CUR(0, (0, "radicand")))

add("§5.1 表-06 n 次根", "nthroot.enter-index-with-left",
    "被开方数输入 4 后，按两次 ← 进入次数格并输入 3",
    ["nthroot", "4", "left", "left", "3"],
    T(C(RAD(C(N("3")), C(N("4"))))), CUR(1, (0, "index")),
    notes="第一次 ← 到被开方数开头，第二次 ← 进入次数格。")

add("§5.1 表-06 n 次根", "nthroot.index-then-radicand",
    "按 ⁿ√ 后先 ← 进次数格填 3，→ 回被开方数填 4",
    ["nthroot", "left", "3", "right", "4"],
    T(C(RAD(C(N("3")), C(N("4"))))), CUR(1, (0, "radicand")))

add("§5.1 表-05 根号 √", "sqrt.inside-fraction-denominator",
    "分母里按 √ 再输入 2，根号成为分母里的原子",
    ["3", "fraction", "sqrt", "2"],
    T(C(FR(C(N("3")), C(RAD(None, C(N("2"))))))),
    CUR(1, (0, "denominator"), (0, "radicand")))

# ------------------------------------------------------------ 5.1 table 7: log
add("§5.1 表-07 对数 logₐb", "log.base-first",
    "按 logₐ 得到空对数，光标先进底数",
    ["log_a"], T(C(LOG(C(), C()))), CUR(0, (0, "base")))

add("§5.1 表-07 对数 logₐb", "log.base-then-argument",
    "底数填 2，按 → 进真数，再填 8",
    ["log_a", "2", "right", "8"],
    T(C(LOG(C(N("2")), C(N("8"))))), CUR(1, (0, "argument")))

add("§5.1 表-07 对数 logₐb", "log.ln-natural",
    "按 ln 得到自然对数，光标直接进真数",
    ["ln", "e"], T(C(LOG(None, C(CONST("e"))))), CUR(1, (0, "argument")))

add("§5.1 表-07 对数 logₐb", "log.multi-digit-base-and-argument",
    "底数 10、真数 1000 都是多位数整体",
    ["log_a", "1", "0", "right", "1", "0", "0", "0"],
    T(C(LOG(C(N("10")), C(N("1000"))))), CUR(1, (0, "argument")))

# ------------------------------------------------------- 5.1 table 8/9: integral
add("§5.1 表-08 定积分", "integral.lower-first",
    "按 ∫ 得到空积分，光标先落下限",
    ["integral"], T(C(INT())), CUR(0, (0, "lower")))

add("§5.1 表-08 定积分", "integral.lower-upper-body",
    "下限 0、→ 上限 1、→ 被积式 x，dx 由渲染层补",
    ["integral", "0", "right", "1", "right", "x"],
    T(C(INT(C(N("0")), C(N("1")), C(V("x"))))), CUR(1, (0, "body")))

add("§5.1 表-09 不定积分", "integral.indefinite-leave-bounds-empty",
    "按 ∫ 后连按两次 → 跳过上下限，只填被积式，即不定积分",
    ["integral", "right", "right", "x"],
    T(C(INT(C(), C(), C(V("x"))))), CUR(1, (0, "body")))

add("§5.1 表-08 定积分", "integral.radical-body",
    "被积式里按 √ 再输入 2，光标进根号",
    ["integral", "0", "right", "1", "right", "sqrt", "2"],
    T(C(INT(C(N("0")), C(N("1")), C(RAD(None, C(N("2"))))))),
    CUR(1, (0, "body"), (0, "radicand")))

# ------------------------------------------------------------ 5.1 table 10: sum
add("§5.1 表-10 求和 Σ", "sum.lower-first",
    "按 Σ 得到空求和，光标先落下标",
    ["sum"], T(C(SUM())), CUR(0, (0, "lower")))

add("§5.1 表-10 求和 Σ", "sum.lower-upper-body",
    "下标 k=1、→ 上标 n、→ 通项 k",
    ["sum", "k", "=", "1", "right", "n", "right", "k"],
    T(C(SUM(C(V("k"), OP("="), N("1")), C(V("n")), C(V("k"))))),
    CUR(1, (0, "body")))

add("§5.1 表-10 求和 Σ", "sum.body-square",
    "通项 k 后按 x²，通项变成 k²",
    ["sum", "k", "=", "1", "right", "n", "right", "k", "sq"],
    T(C(SUM(C(V("k"), OP("="), N("1")), C(V("n")), C(PW(C(V("k")), C(N("2"))))))),
    CUR(1, (0, "body")))

# ------------------------------------------------------- 5.1 table 11: derivative
add("§5.1 表-11 导数 d/dx", "derivative.body-first",
    "按 d/dx 得到空导数，光标进表达式",
    ["derivative"], T(C(DER())), CUR(0, (0, "body")))

add("§5.1 表-11 导数 d/dx", "derivative.fill-body",
    "表达式填 x²",
    ["derivative", "x", "sq"],
    T(C(DER(C(PW(C(V("x")), C(N("2"))))))), CUR(1, (0, "body")))

add("§5.1 表-11 导数 d/dx", "derivative.function-body",
    "表达式填 sin(x)，右括号为实括号",
    ["derivative", "sin", "x", ")"],
    T(C(DER(C(FNC("sin", C(V("x")), "real"))))), CUR(1, (0, "body")))

# -------------------------------------------------------- 5.1 table 12/13: function, paren, abs
add("§5.1 表-12 函数 sin 等", "function.ghost-paren",
    "按 sin 插入 sin(▢)，光标在参数格，右括号为幽灵",
    ["sin"], T(C(FNC("sin", C(), "ghost"))), CUR(0, (0, "argument")))

add("§5.1 表-12 函数 sin 等", "function.multi-digit-argument",
    "参数输入 30，仍保持幽灵右括号",
    ["sin", "3", "0"], T(C(FNC("sin", C(N("30")), "ghost"))),
    CUR(1, (0, "argument")))

add("§5.1 表-12 函数 sin 等", "function.close-ghost",
    "输入 ) 覆盖幽灵括号，光标移到函数右侧",
    ["sin", "3", "0", ")"], T(C(FNC("sin", C(N("30")), "real"))), CUR(1))

add("§5.1 表-12 函数 sin 等", "function.close-then-continue",
    "关闭函数后按 +1，运算符落在根格子",
    ["sin", "3", "0", ")", "+", "1"],
    T(C(FNC("sin", C(N("30")), "real"), OP("+"), N("1"))), CUR(3))

add("§5.1 表-12 函数 sin 等", "function.nested-ghost-stack",
    "sin(sin(1))：两个幽灵括号按后进先出关闭",
    ["sin", "sin", "1", ")", ")"],
    T(C(FNC("sin", C(FNC("sin", C(N("1")), "real")), "real"))), CUR(1))

add("§5.1 表-12 函数 sin 等", "function.absorbed-as-front-term",
    "关闭的 sin(30) 整体被分数吸成分子",
    ["sin", "3", "0", ")", "fraction"],
    T(C(FR(C(FNC("sin", C(N("30")), "real")), C()))),
    CUR(0, (0, "denominator")),
    also_covers=["§5.1 补充-02 前项判定"])

add("§5.1 表-13 绝对值、括号", "paren.ghost",
    "按 ( 得到空括号，光标在内容格，右括号为幽灵",
    ["("], T(C(PAR(C(), "ghost"))), CUR(0, (0, "content")))

add("§5.1 表-13 绝对值、括号", "paren.fill-content",
    "括号内输入 2+3，右括号仍为幽灵",
    ["(", "2", "+", "3"], T(C(PAR(C(N("2"), OP("+"), N("3")), "ghost"))),
    CUR(3, (0, "content")))

add("§5.1 表-13 绝对值、括号", "paren.close-ghost",
    "输入 ) 覆盖幽灵括号，不新增括号原子",
    ["(", "2", "+", "3", ")"],
    T(C(PAR(C(N("2"), OP("+"), N("3")), "real"))), CUR(1))

add("§5.1 表-13 绝对值、括号", "paren.empty-immediate-close",
    "空括号立即关闭，括号内容为空、光标在括号右侧",
    ["(", ")"], T(C(PAR(C(), "real"))), CUR(1))

add("§5.1 表-13 绝对值、括号", "paren.unmatched-close-ignored",
    "没有可匹配的幽灵括号时，) 被忽略",
    [")"], T(C()), CUR(0), confidence="derived",
    notes="PRD 只说 ) 覆盖幽灵括号而不新增；无幽灵时的行为按“忽略”推导。")

add("§5.1 表-13 绝对值、括号", "abs.pair",
    "按绝对值键插入 |▢|，输入 x 后再按一次关闭",
    ["abs", "x", "abs"], T(C(ABS(C(V("x")), "real"))), CUR(1))

add("§5.1 表-13 绝对值、括号", "paren.pow-front-term",
    "关闭的括号整体被 xⁿ 吸成底数",
    ["(", "2", "+", "3", ")", "pow"],
    T(C(PW(C(PAR(C(N("2"), OP("+"), N("3")), "real")), C()))),
    CUR(0, (0, "exponent")),
    also_covers=["§5.1 补充-02 前项判定"])

add("§5.1 表-12 函数 sin 等", "function.pow-front-term",
    "关闭的 sin(30) 整体被 xⁿ 吸成底数",
    ["sin", "3", "0", ")", "pow", "2"],
    T(C(PW(C(FNC("sin", C(N("30")), "real")), C(N("2"))))),
    CUR(1, (0, "exponent")))

# ------------------------------------------------------- supplementary 1: selection wrap
add("§5.1 补充-01 选区包裹", "selection.wrap-fraction",
    "选中 2+3 后按分数键，整段被包进分子，光标进分母",
    ["2", "+", "3", "fraction"],
    T(C(FR(C(N("2"), OP("+"), N("3")), C()))),
    CUR(0, (0, "denominator")),
    selection={"after_keys": 3, "path": [], "range": [0, 3]})

add("§5.1 补充-01 选区包裹", "selection.wrap-sqrt",
    "选中 2+3 后按 √，整段被包进根号，光标在根号内末尾",
    ["2", "+", "3", "sqrt"],
    T(C(RAD(None, C(N("2"), OP("+"), N("3"))))),
    CUR(3, (0, "radicand")), confidence="derived",
    selection={"after_keys": 3, "path": [], "range": [0, 3]},
    notes="PRD 只说被包进对应格子；根号只有一个格子，光标落在内容末尾。")

add("§5.1 补充-01 选区包裹", "selection.wrap-power",
    "在 x+1 里选中 x 后按 xⁿ，只有 x 成为底数，+1 留在根格子",
    ["x", "+", "1", "pow"],
    T(C(PW(C(V("x")), C()), OP("+"), N("1"))),
    CUR(0, (0, "exponent")),
    selection={"after_keys": 3, "path": [], "range": [0, 1]})

add("§5.1 补充-01 选区包裹", "selection.wrap-paren",
    "选中 2+3 后按 (，整段被包进成对括号",
    ["2", "+", "3", "("],
    T(C(PAR(C(N("2"), OP("+"), N("3")), "real"))),
    CUR(1), confidence="derived",
    selection={"after_keys": 3, "path": [], "range": [0, 3]},
    notes="包裹已有内容视为成对括号，close=real；PRD 未明说，标注推导。")

add("§5.1 补充-01 选区包裹", "selection.wrap-fraction-then-fill",
    "选区包裹成分子后继续输入分母 x，光标停在分母末",
    ["2", "+", "3", "fraction", "x"],
    T(C(FR(C(N("2"), OP("+"), N("3")), C(V("x"))))),
    CUR(1, (0, "denominator")),
    selection={"after_keys": 3, "path": [], "range": [0, 3]})

# --------------------------------------------------- supplementary 2: front term
add("§5.1 补充-02 前项判定", "front-term.only-last-number",
    "2+3 后按分数键，只吸 3，2+ 留在根格子",
    ["2", "+", "3", "fraction"],
    T(C(N("2"), OP("+"), FR(C(N("3")), C()))),
    CUR(0, (2, "denominator")))

add("§5.1 补充-02 前项判定", "front-term.square-last-number",
    "2+3 后按 x²，只把 3 平方，得到 2+3²",
    ["2", "+", "3", "sq"],
    T(C(N("2"), OP("+"), PW(C(N("3")), C(N("2"))))), CUR(3))

add("§5.1 补充-02 前项判定", "front-term.multi-digit-number",
    "12 后按 x²，整个 12 是前项，不是 2",
    ["1", "2", "sq"], T(C(PW(C(N("12")), C(N("2"))))), CUR(1))

add("§5.1 补充-02 前项判定", "front-term.completed-power",
    "2^3 写完后按分数键，整个幂被吸成分子",
    ["2", "pow", "3", "right", "fraction"],
    T(C(FR(C(PW(C(N("2")), C(N("3")))), C()))), CUR(0, (0, "denominator")))

add("§5.1 补充-02 前项判定", "front-term.function-after-operator",
    "sin(1)+cos(2) 后按分数键，只吸最后一个函数调用",
    ["sin", "1", ")", "+", "cos", "2", ")", "fraction"],
    T(C(FNC("sin", C(N("1")), "real"), OP("+"),
        FR(C(FNC("cos", C(N("2")), "real")), C()))),
    CUR(0, (2, "denominator")))

# -------------------------------------------------- supplementary 3: leave cell
add("§5.1 补充-03 跳出格子", "leave-cell.operator-stays-in-denominator",
    "分母里输入 2 后按 +1，运算符留在分母内",
    ["3", "fraction", "2", "+", "1"],
    T(C(FR(C(N("3")), C(N("2"), OP("+"), N("1"))))),
    CUR(3, (0, "denominator")))

add("§5.1 补充-03 跳出格子", "leave-cell.right-exits-denominator",
    "分母里按 → 跳出后再按 +1，运算符落在根格子",
    ["3", "fraction", "2", "right", "+", "1"],
    T(C(FR(C(N("3")), C(N("2"))), OP("+"), N("1"))), CUR(3))

add("§5.1 补充-03 跳出格子", "leave-cell.operator-auto-exit-setting",
    "设置 operatorAutoExit=true 时，指数里的 + 先跳出格子",
    ["x", "pow", "2", "+"],
    T(C(PW(C(V("x")), C(N("2"))), OP("+"))), CUR(2),
    settings={"operatorAutoExit": True},
    notes="PRD §9 开放问题 2 的 A/B 只改默认值，规则本身由设置开关控制。")

add("§5.1 补充-03 跳出格子", "leave-cell.operator-auto-exit-then-operand",
    "自动跳出后继续输入 1，得到 x²+1",
    ["x", "pow", "2", "+", "1"],
    T(C(PW(C(V("x")), C(N("2"))), OP("+"), N("1"))), CUR(3),
    settings={"operatorAutoExit": True})

# ------------------------------------------------ supplementary 4: structured delete
add("§5.1 补充-04 删除", "delete.unwrap-empty-fraction",
    "分母为空时按删除，拆掉分数，分子 3 回到根格子",
    ["3", "fraction", "backspace"],
    T(C(N("3"))), CUR(1),
    notes="光标落回分子内容之后。")

add("§5.1 补充-04 删除", "delete.remove-empty-function",
    "函数参数为空时按删除，整个函数消失",
    ["sin", "backspace"], T(C()), CUR(0))

add("§5.1 补充-04 删除", "delete.normal-char-inside-fraction",
    "分母非空时按删除只删一个字符，分数结构保留",
    ["3", "fraction", "2", "backspace"],
    T(C(FR(C(N("3")), C()))), CUR(0, (0, "denominator")))

add("§5.1 补充-04 删除", "delete.unwrap-empty-power",
    "指数为空时按删除，拆掉幂，底数 x 回到根格子",
    ["x", "pow", "backspace"], T(C(V("x"))), CUR(1), confidence="derived",
    notes="PRD 只举分数和函数；按“绝不出现删掉一半结构”推导到幂。")

add("§5.1 补充-04 删除", "delete.remove-empty-sqrt",
    "根号内为空时按删除，整个根号消失",
    ["sqrt", "backspace"], T(C()), CUR(0), confidence="derived")

add("§5.1 补充-04 删除", "delete.remove-empty-paren",
    "空括号里按删除，整个括号消失",
    ["(", "backspace"], T(C()), CUR(0), confidence="derived")

add("§5.1 补充-04 删除", "delete.keep-structure-nonempty",
    "分母 x+1 末尾删除 1，分数仍在，光标停在分母剩余内容后",
    ["3", "fraction", "x", "+", "1", "backspace"],
    T(C(FR(C(N("3")), C(V("x"), OP("+"))))),
    CUR(2, (0, "denominator")))

add("§5.1 补充-04 删除", "delete.two-step-unwrap",
    "分母 2 先删掉，再按一次删除才拆掉空分数",
    ["3", "fraction", "2", "backspace", "backspace"],
    T(C(N("3"))), CUR(1))

# ------------------------------------------------------ supplementary 5: cursor move
add("§5.1 补充-05 光标移动", "cursor.left-across-fraction-boundary",
    "分母 x 末尾连按两次 ←：先到分母开头，再到分子末尾",
    ["3", "fraction", "x", "left", "left"],
    T(C(FR(C(N("3")), C(V("x"))))), CUR(1, (0, "numerator")))

add("§5.1 补充-05 光标移动", "cursor.left-out-of-fraction",
    "分母开头连按两次 ←，跳出分数到根格子最前",
    ["3", "fraction", "left", "left"],
    T(C(FR(C(N("3")), C()))), CUR(0))

add("§5.1 补充-05 光标移动", "cursor.left-clamps-at-start",
    "根格子最前按 ←，光标夹在 0",
    ["1", "left"], T(C(N("1"))), CUR(0))

add("§5.1 补充-05 光标移动", "cursor.left-within-root",
    "1+2 后连按两次 ←，光标从末尾退到 + 后",
    ["1", "+", "2", "left", "left"],
    T(C(N("1"), OP("+"), N("2"))), CUR(1))

add("§5.1 补充-05 光标移动", "cursor.right-clamps-at-end",
    "分数后连按两次 →，光标夹在根格子末尾",
    ["3", "fraction", "2", "right", "right"],
    T(C(FR(C(N("3")), C(N("2"))))), CUR(1))

# ------------------------------------------------------- supplementary 6: undo/redo
add("§5.1 补充-06 撤销/重做", "undo.last-key",
    "3+4 后撤销，删掉最后输入的 4",
    ["3", "+", "4", "undo"],
    T(C(N("3"), OP("+"))), CUR(2))

add("§5.1 补充-06 撤销/重做", "redo.restore-key",
    "撤销后重做，4 回到式子",
    ["3", "+", "4", "undo", "redo"],
    T(C(N("3"), OP("+"), N("4"))), CUR(3))

add("§5.1 补充-06 撤销/重做", "undo.empty-stack-noop",
    "空栈上连按两次撤销，树和光标都不变",
    ["3", "undo", "undo"], T(C()), CUR(0))

add("§5.1 补充-06 撤销/重做", "undo.50-step-capacity",
    "连续输入 55 个 x 后撤销 50 步，至少保留 50 步，剩 5 个 x",
    ["x"] * 55 + ["undo"] * 50,
    T(C(*([V("x")] * 5))), CUR(5),
    notes="一次按键一个撤销步；验证至少 50 步容量。")

add("§5.1 补充-06 撤销/重做", "undo.structure-insertion",
    "3 后按分数再撤销，分数结构整体撤销，3 回到根格子",
    ["3", "fraction", "undo"], T(C(N("3"))), CUR(1))

# ---------------------------------------------------------------- assign ids

for i, case in enumerate(CASES, 1):
    case["id"] = "IO-%03d" % i

# ---------------------------------------------------------------- coverage

TABLE_REFS = [
    "§5.1 表-01 分数 a/b",
    "§5.1 表-02 分数（无前项）",
    "§5.1 表-03 幂 xⁿ",
    "§5.1 表-04 平方 x²",
    "§5.1 表-05 根号 √",
    "§5.1 表-06 n 次根",
    "§5.1 表-07 对数 logₐb",
    "§5.1 表-08 定积分",
    "§5.1 表-09 不定积分",
    "§5.1 表-10 求和 Σ",
    "§5.1 表-11 导数 d/dx",
    "§5.1 表-12 函数 sin 等",
    "§5.1 表-13 绝对值、括号",
]
SUPPLEMENT_REFS = [
    "§5.1 补充-01 选区包裹",
    "§5.1 补充-02 前项判定",
    "§5.1 补充-03 跳出格子",
    "§5.1 补充-04 删除",
    "§5.1 补充-05 光标移动",
    "§5.1 补充-06 撤销/重做",
]

coverage = {ref: [] for ref in TABLE_REFS + SUPPLEMENT_REFS}
for case in CASES:
    refs = [case["prd_ref"]] + case["also_covers"]
    for ref in refs:
        if ref in coverage:
            coverage[ref].append(case["id"])

missing = [ref for ref, ids in coverage.items() if not ids]
if missing:
    raise SystemExit("uncovered PRD refs: " + "; ".join(missing))

# ---------------------------------------------------------------- write files

payload = {
    "schema": CASES_SCHEMA,
    "formula_tree_schema": SCHEMA,
    "generated_by": "gen_input_order_cases.py",
    "count": len(CASES),
    "cases": CASES,
}
with open(os.path.join(HERE, "cases.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(payload, fh, ensure_ascii=False, indent=2)
    fh.write("\n")

with open(os.path.join(HERE, "coverage.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump({
        "schema": "papercalc.input-order-coverage/0",
        "total_cases": len(CASES),
        "table": {ref: coverage[ref] for ref in TABLE_REFS},
        "supplement": {ref: coverage[ref] for ref in SUPPLEMENT_REFS},
    }, fh, ensure_ascii=False, indent=2)
    fh.write("\n")

lines = ["# PRD §5.1 覆盖矩阵", "",
         "用例总数：%d。每个 PRD 条目至少被一条用例覆盖。" % len(CASES), "",
         "## 结构表（13 行）", "",
         "| PRD 条目 | 用例 |", "|---|---|"]
for ref in TABLE_REFS:
    lines.append("| %s | %s |" % (ref, "、".join(coverage[ref])))
lines += ["", "## 补充规则（6 条）", "", "| PRD 条目 | 用例 |", "|---|---|"]
for ref in SUPPLEMENT_REFS:
    lines.append("| %s | %s |" % (ref, "、".join(coverage[ref])))
lines += ["", "## 状态说明", "",
          "- `prd-explicit`：PRD 原文直接可断言。",
          "- `derived`：按 PRD 原则推导，需 PM/Backend 确认。",
          "- `prd-conflict-resolved`：PRD 内部冲突，按 `SPEC.md` 第 6 节取舍。", ""]
with open(os.path.join(HERE, "coverage.md"), "w", encoding="utf-8", newline="\n") as fh:
    fh.write("\n".join(lines))

print("wrote %d cases" % len(CASES))
for ref in TABLE_REFS + SUPPLEMENT_REFS:
    print("  %-28s %d" % (ref, len(coverage[ref])))
