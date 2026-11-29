#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Validate tests-spec/input-order/cases.json against the v0 contract.

Checks ids, required fields, key vocabulary, tree shape, cursor paths,
selection ranges, and PRD 5.1 coverage. Exit code 1 on any failure.
"""
from __future__ import annotations

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TREE_SCHEMA = "papercalc.formula-tree/0"
CASES_SCHEMA = "papercalc.input-order-cases/0"

KEYS = set("0123456789.")
KEYS |= set("x y a b c k n".split())
KEYS |= {"pi", "e", "+", "-", "*", "/", "=", "(", ")"}
KEYS |= {
    "fraction", "pow", "sq", "sqrt", "nthroot", "log_a", "ln",
    "integral", "sum", "derivative", "sin", "cos", "tan", "abs",
    "left", "right", "backspace", "undo", "redo", "ac",
}
SLOTS = {
    "fraction": ["numerator", "denominator"],
    "power": ["base", "exponent"],
    "radical": ["index", "radicand"],
    "log": ["base", "argument"],
    "integral": ["lower", "upper", "body"],
    "sum": ["lower", "upper", "body"],
    "derivative": ["body"],
    "function": ["argument"],
    "paren": ["content"],
    "abs": ["content"],
}
FUNCTION_NAMES = {"sin", "cos", "tan"}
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

errors = []


def fail(case_id, message):
    errors.append("%s: %s" % (case_id, message))


def is_cell(value):
    return isinstance(value, dict) and value.get("kind") == "cell" and isinstance(value.get("items"), list)


def check_cell(case_id, cell_value, where="root"):
    if not is_cell(cell_value):
        fail(case_id, "%s is not a cell" % where)
        return
    for index, atom in enumerate(cell_value["items"]):
        check_atom(case_id, atom, "%s.items[%d]" % (where, index))


def check_atom(case_id, atom, where):
    if not isinstance(atom, dict) or "kind" not in atom:
        fail(case_id, "%s is not an atom" % where)
        return
    kind = atom["kind"]
    if kind == "number":
        if not isinstance(atom.get("text"), str) or not atom["text"]:
            fail(case_id, "%s number.text missing" % where)
    elif kind in ("variable", "constant"):
        name = atom.get("name")
        if not isinstance(name, str) or not name:
            fail(case_id, "%s %s.name missing" % (where, kind))
        elif kind == "variable" and (len(name) != 1 or not name.isalpha()):
            fail(case_id, "%s variable.name must be one letter" % where)
        elif kind == "constant" and name not in ("pi", "e"):
            fail(case_id, "%s constant.name must be pi or e" % where)
    elif kind == "operator":
        if atom.get("text") not in ("+", "-", "*", "/", "="):
            fail(case_id, "%s operator.text invalid" % where)
        if atom.get("role") not in ("binary", "prefix"):
            fail(case_id, "%s operator.role invalid" % where)
    elif kind in SLOTS:
        for slot in SLOTS[kind]:
            value = atom.get(slot)
            if value is None and kind == "radical" and slot == "index":
                continue
            if value is None and kind == "log" and slot == "base":
                continue
            if not is_cell(value):
                fail(case_id, "%s %s.%s is not a cell" % (where, kind, slot))
            else:
                check_cell(case_id, value, "%s.%s" % (where, slot))
        if kind == "function":
            if atom.get("name") not in FUNCTION_NAMES:
                fail(case_id, "%s function.name invalid" % where)
            if atom.get("close") not in ("ghost", "real"):
                fail(case_id, "%s function.close invalid" % where)
        if kind in ("paren", "abs") and atom.get("close") not in ("ghost", "real"):
            fail(case_id, "%s %s.close invalid" % (where, kind))
        if kind in ("integral", "derivative"):
            if not isinstance(atom.get("variable"), str) or len(atom["variable"]) != 1:
                fail(case_id, "%s %s.variable invalid" % (where, kind))
    else:
        fail(case_id, "%s unknown atom kind %r" % (where, kind))


def resolve_cell(case_id, root, path, where):
    current = root
    for depth, step in enumerate(path):
        if not isinstance(step, dict) or "atom" not in step or "slot" not in step:
            fail(case_id, "%s path[%d] malformed" % (where, depth))
            return None
        items = current["items"]
        index = step["atom"]
        if not isinstance(index, int) or index < 0 or index >= len(items):
            fail(case_id, "%s path[%d].atom out of range" % (where, depth))
            return None
        atom = items[index]
        slot = step["slot"]
        if atom.get("kind") not in SLOTS or slot not in SLOTS[atom["kind"]]:
            fail(case_id, "%s path[%d] %s has no slot %s" % (where, depth, atom.get("kind"), slot))
            return None
        value = atom.get(slot)
        if not is_cell(value):
            fail(case_id, "%s path[%d] slot %s is null/not a cell" % (where, depth, slot))
            return None
        current = value
    return current


def check_cursor(case_id, tree, cursor):
    root = tree["root"]
    if not isinstance(cursor, dict) or "path" not in cursor or "position" not in cursor:
        fail(case_id, "expected_cursor malformed")
        return
    cell_value = resolve_cell(case_id, root, cursor["path"], "cursor")
    if cell_value is None:
        return
    position = cursor["position"]
    if not isinstance(position, int) or position < 0 or position > len(cell_value["items"]):
        fail(case_id, "cursor.position %r out of 0..%d" % (position, len(cell_value["items"])))


def main():
    cases_path = os.path.join(HERE, "cases.json")
    if not os.path.exists(cases_path):
        print("cases.json missing; run gen_input_order_cases.py first")
        return 1
    with open(cases_path, encoding="utf-8") as fh:
        payload = json.load(fh)

    if payload.get("schema") != CASES_SCHEMA:
        fail("<file>", "schema mismatch")
    cases = payload.get("cases")
    if not isinstance(cases, list):
        print("cases is not a list")
        return 1
    if payload.get("count") != len(cases):
        fail("<file>", "count %r != actual %d" % (payload.get("count"), len(cases)))

    seen = set()
    for position, case in enumerate(cases, 1):
        case_id = case.get("id", "IO-??%d" % position)
        expected_id = "IO-%03d" % position
        if case_id != expected_id:
            fail(case_id, "id is not sequential; expected %s" % expected_id)
        if case_id in seen:
            fail(case_id, "duplicate id")
        seen.add(case_id)

        for field in ("prd_ref", "rule", "description", "confidence", "keys",
                      "expected_tree", "expected_cursor"):
            if field not in case:
                fail(case_id, "missing field %s" % field)
        if case.get("confidence") not in ("prd-explicit", "derived", "prd-conflict-resolved"):
            fail(case_id, "confidence invalid")

        keys = case.get("keys")
        if not isinstance(keys, list) or not keys:
            fail(case_id, "keys empty")
        else:
            unknown = sorted({k for k in keys if k not in KEYS})
            if unknown:
                fail(case_id, "unknown keys %s" % unknown)

        tree = case.get("expected_tree")
        if not isinstance(tree, dict) or tree.get("schema") != TREE_SCHEMA:
            fail(case_id, "expected_tree schema mismatch")
        else:
            check_cell(case_id, tree.get("root"))
            check_cursor(case_id, tree, case.get("expected_cursor"))

        selection = case.get("selection")
        if selection is not None:
            if not isinstance(selection.get("after_keys"), int):
                fail(case_id, "selection.after_keys missing")
            elif not 0 <= selection["after_keys"] <= len(keys):
                fail(case_id, "selection.after_keys out of range")
            if not isinstance(selection.get("path"), list):
                fail(case_id, "selection.path missing")
            rng = selection.get("range")
            # The range refers to the tree *before* the wrapping key is applied,
            # so it cannot be checked against expected_tree; check shape only.
            if (not isinstance(rng, list) or len(rng) != 2
                    or not all(isinstance(v, int) for v in rng)
                    or not 0 <= rng[0] < rng[1]):
                fail(case_id, "selection.range invalid")

        settings = case.get("settings")
        if settings is not None and set(settings) - {"operatorAutoExit"}:
            fail(case_id, "unknown settings keys")

    coverage = {}
    for case in cases:
        for ref in [case.get("prd_ref")] + list(case.get("also_covers") or []):
            coverage.setdefault(ref, []).append(case.get("id"))
    for ref in TABLE_REFS + SUPPLEMENT_REFS:
        if not coverage.get(ref):
            fail("<coverage>", "uncovered PRD ref %s" % ref)

    if errors:
        print("FAIL: %d problem(s)" % len(errors))
        for message in errors:
            print("  " + message)
        return 1

    derived = sum(1 for c in cases if c["confidence"] != "prd-explicit")
    print("OK: %d cases, %d PRD refs covered, %d derived/conflict cases"
          % (len(cases), len(TABLE_REFS) + len(SUPPLEMENT_REFS), derived))
    return 0


if __name__ == "__main__":
    sys.exit(main())
