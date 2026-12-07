#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Report which input-order cases the current MathEditorCore can replay.

Reads cases.json, filters out cases the core cannot handle yet, and writes
executable-subset.json next to it. Run with `python -I`.

Blocked reasons (a case may have several):
  keys        uses a key MathEditor.input(_:) does not implement
  selection   needs a selection range, the core has none
  settings    needs a non-default editor setting, the core has none
  nested      cursor sits in a nested cell and the core cannot edit that depth
"""
from __future__ import annotations

import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
CASES = os.path.join(HERE, "cases.json")
OUT = os.path.join(HERE, "executable-subset.json")

# Keys handled by Sources/MathEditorCore/MathEditor.swift input(_:).
# Update this set when the core gains a key, then re-run.
SUPPORTED_KEYS = set("0123456789.")
SUPPORTED_KEYS |= set("x y a b c k n".split())
SUPPORTED_KEYS |= set("+ - * / =".split())
SUPPORTED_KEYS |= {"fraction", "sin", "cos", "tan", "log", "ln", "(", ")"}
SUPPORTED_KEYS |= {"left", "right", "backspace", "pow", "sqrt", "sq", "nthroot"}
SUPPORTED_KEYS |= {"log_a", "e", "integral", "sum", "derivative", "abs", "undo", "redo"}
SUPPORTED_KEYS |= {"10", "ac", "acos", "acosh", "asin", "asinh", "atan", "atanh", "cosh", "exp_10", "exp_e", "mod", "nCr", "nPr", "neg", "reciprocal", "sinh", "tanh", "times10pow"}
SELECTION_EDITING = True
EDITOR_SETTINGS = True

# Nested cell editing landed in 355db20 (recursive cell lookup + replacement).
# Only record "nested" when the core regresses to root-cell-only editing.
NESTED_EDITING = True


def commit_id():
    try:
        return subprocess.check_output(
            ["git", "-C", REPO, "rev-parse", "--short", "HEAD"], text=True
        ).strip()
    except Exception:
        return "unknown"


def main():
    with open(CASES, encoding="utf-8") as f:
        cases = json.load(f)["cases"]

    runnable, blocked = [], {}
    blocked_by_case = {}
    for case in cases:
        reasons = []
        if not set(case["keys"]) <= SUPPORTED_KEYS:
            reasons.append("keys")
        if case.get("selection") and not SELECTION_EDITING:
            reasons.append("selection")
        if case.get("settings") and not EDITOR_SETTINGS:
            reasons.append("settings")
        if not NESTED_EDITING and len(case["expected_cursor"]["path"]) > 1:
            reasons.append("nested")
        if reasons:
            blocked_by_case[case["id"]] = reasons
            for reason in reasons:
                blocked.setdefault(reason, []).append(case["id"])
        else:
            runnable.append(case["id"])

    report = {
        "schema": "papercalc.input-order-executable/0",
        "generated_from_commit": commit_id(),
        "supported_keys": sorted(SUPPORTED_KEYS),
        "nested_editing": NESTED_EDITING,
        "selection_editing": SELECTION_EDITING,
        "editor_settings": EDITOR_SETTINGS,
        "total": len(cases),
        "runnable": runnable,
        "blocked": blocked_by_case,
        "blocked_reason_cases": blocked,
        "blocked_reason_counts": {k: len(v) for k, v in sorted(blocked.items())},
    }
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump(report, f, ensure_ascii=False, indent=2)
        f.write("\n")

    print("runnable %d/%d: %s" % (len(runnable), len(cases), " ".join(runnable)))
    print("blocked: " + ", ".join("%s=%d" % (k, len(v)) for k, v in sorted(blocked.items())))
    print("wrote " + os.path.basename(OUT))
    return 0


if __name__ == "__main__":
    sys.exit(main())

