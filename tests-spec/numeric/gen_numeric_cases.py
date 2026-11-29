#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate the first 500 numeric reference cases (PRD 7 / R-11).

Reference values: mpmath at 80 dps, printed to 50 significant digits.
Independent cross-check: sympy at 60 dps. Exact values (0, integers, finite
decimals) are stored exactly and marked.

Deterministic: no randomness, no timestamps. Run with `python -I`.
"""
from __future__ import annotations

import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import numeric_ref  # noqa: E402

QUOTAS = {
    "arithmetic": 70,
    "power": 55,
    "root": 45,
    "log": 45,
    "trig": 55,
    "inverse_trig": 35,
    "hyperbolic": 30,
    "factorial": 20,
    "combinatorics": 25,
    "percent": 20,
    "constants": 40,
    "scientific_notation": 30,
    "boundary": 30,
}

CASES = []
_SEEN = set()


def add(category, expression, tags=(), note=""):
    if expression in _SEEN:
        raise SystemExit("duplicate expression: %s" % expression)
    _SEEN.add(expression)
    record = numeric_ref.reference(expression)
    case = {
        "id": None,
        "category": category,
        "expression": expression,
        "mpmath_expression": numeric_ref.to_python(expression),
        "sympy_expression": str(record["_sym_value"]),
        "expected": record["expected"],
        "expected_kind": record["expected_kind"],
        "expected_sig_digits": record["expected_sig_digits"],
        "expected_display_30": record["expected_display_30"],
        "expected_exact_form": record["expected_exact_form"],
        "compare": record["compare"],
        "tags": sorted(set(tags) | ({"exact"} if record["expected_kind"].startswith("exact") else set())),
        "notes": note,
    }
    CASES.append(case)


# ------------------------------------------------------------------ arithmetic
PAIRS = [
    (1, 2), (3, 4), (5, 8), (7, 3), (12.5, 7.25), (0.1, 0.2), (100, 7), (2.5, 4),
    (9, 11), (1, 3), (25, 4), (6.5, 2), (18, 7), (0.75, 0.25), (123, 456), (10, 8),
]
for a, b in PAIRS:
    for op in ("+", "-", "*", "/"):
        add("arithmetic", "%s%s%s" % (a, op, b), tags=["four-operations"])
for expr in [
    "(12.5+7.25)*3-4/8",
    "2+3*4-5/2",
    "(1+2)*(3+4)/7",
    "100-3*(4+5)",
    "((2+3)*4-6)/2",
    "0.1+0.2-0.3",
]:
    add("arithmetic", expr, tags=["mixed-precedence"])

# ----------------------------------------------------------------------- power
for base in range(2, 13):
    add("power", "%d^2" % base)
    add("power", "%d^3" % base)
for base in range(2, 9):
    add("power", "%d^4" % base)
    add("power", "%d^5" % base)
for expr in ["2^-1", "2^-2", "2^-3", "2^-4", "2^-5", "3^-2", "4^-2", "10^-3", "10^-6"]:
    add("power", expr, tags=["negative-exponent"])
for expr in ["2^0.5", "3^0.5", "5^0.5", "7^0.5", "2^1.5", "3^1.5", "10^0.5", "2^2.5"]:
    add("power", expr, tags=["fractional-exponent"])
for expr in ["(-2)^3", "(-3)^3"]:
    add("power", expr, tags=["negative-base"])

# ------------------------------------------------------------------------ root
for n in range(2, 16):
    add("root", "sqrt(%d)" % n)
for n in [25, 36, 49, 64, 81, 100, 121, 144, 169, 196]:
    add("root", "sqrt(%d)" % n, tags=["perfect-square"])
for n in [2, 3, 4, 5, 8, 27, 64, 125]:
    add("root", "cbrt(%d)" % n)
for n, x in [(4, 16), (5, 32), (3, 1000), (6, 64)]:
    add("root", "nthroot(%d,%d)" % (n, x), tags=["nth-root"])
for expr in ["sqrt(0.25)", "sqrt(0.04)", "sqrt(2.25)", "sqrt(1e-6)", "sqrt(1e6)"]:
    add("root", expr, tags=["decimal-radicand"])
for expr in ["sqrt(1/2)", "sqrt(3/4)", "sqrt(13/4)", "sqrt(2/9)"]:
    add("root", expr, tags=["fraction-radicand"])

# ------------------------------------------------------------------------- log
for k in range(-5, 6):
    if k == 0:
        continue
    add("log", "log10(10^%d)" % k, tags=["exact-power"])
for k in range(-2, 3):
    add("log", "ln(e^%d)" % k, tags=["exact-power"])
for k in range(1, 9):
    add("log", "log(2^%d,2)" % k, tags=["exact-power"])
for n in [2, 3, 5, 7, 11, 13]:
    add("log", "log10(%d)" % n)
for n in [2, 3, 5, 7, 10, 0.5]:
    add("log", "ln(%s)" % n)
for expr in ["log(9,3)", "log(27,3)", "log(81,3)", "log(125,5)", "log(64,4)"]:
    add("log", expr, tags=["exact-power"])
for expr in ["ln(0.1)", "ln(0.25)", "ln(1.5)"]:
    add("log", expr, tags=["decimal-argument"])
add("log", "log(1000,100)", tags=["exact-power"])
add("log", "ln(1/e)", tags=["exact-power"])

# ------------------------------------------------------------------------ trig
for denom in (6, 4, 3):
    for k in range(1, denom):
        add("trig", "sin(%d*pi/%d)" % (k, denom), tags=["special-angle"])
        add("trig", "cos(%d*pi/%d)" % (k, denom), tags=["special-angle"])
        if not (k * 2 == denom):
            add("trig", "tan(%d*pi/%d)" % (k, denom), tags=["special-angle"])
for x in [0.5, 1, 2, 3, 10]:
    for fn in ("sin", "cos", "tan"):
        add("trig", "%s(%s)" % (fn, x), tags=["radian"])
for expr in ["sin(pi)", "cos(pi/2)", "tan(pi)", "sin(2*pi)", "cos(3*pi/2)", "cos(pi)"]:
    add("trig", expr, tags=["integer-point", "boundary"],
        note="整数点必须精确显示 0（或 ±1），不能是 1e-61。")
for expr in ["sin(2e-20)", "tan(3e-20)", "1-cos(2e-11)"]:
    add("trig", expr, tags=["near-zero", "boundary"])
for expr in ["sin(100)", "cos(1000)", "tan(100)"]:
    add("trig", expr, tags=["large-argument"])

# ---------------------------------------------------------------- inverse trig
for x in [-1, -0.5, 0, 0.5, 1]:
    add("inverse_trig", "asin(%s)" % x)
    add("inverse_trig", "acos(%s)" % x)
for x in [-1, -0.5, 0, 0.5, 1, 10]:
    add("inverse_trig", "atan(%s)" % x)
for expr in ["asin(0.25)", "asin(0.75)", "acos(0.25)", "acos(0.75)", "atan(0.25)", "atan(2.5)"]:
    add("inverse_trig", expr, tags=["decimal-argument"])
for expr in ["asin(sqrt(2)/2)", "acos(sqrt(2)/2)", "atan(sqrt(3))",
             "asin(sqrt(3)/2)", "atan(1/sqrt(3))"]:
    add("inverse_trig", expr, tags=["special-value"])
for expr in ["asin(0.999)", "acos(-0.999)", "atan(1e6)", "atan(1e-6)"]:
    add("inverse_trig", expr, tags=["boundary"])
for expr in ["atan(pi)", "asin(1/3)", "acos(2/3)", "asin(-0.999)"]:
    add("inverse_trig", expr, tags=["boundary"])

# ------------------------------------------------------------------- hyperbolic
for x in [0, 0.5, 1, 2, 5, 10]:
    for fn in ("sinh", "cosh", "tanh"):
        add("hyperbolic", "%s(%s)" % (fn, x))
for x in [0, 1, -1, 2]:
    add("hyperbolic", "asinh(%s)" % x)
for x in [1, 2, 10]:
    add("hyperbolic", "acosh(%s)" % x)
for x in [0, 0.5, -0.5, 0.9]:
    add("hyperbolic", "atanh(%s)" % x)
add("hyperbolic", "cosh(20)", tags=["large"])

# -------------------------------------------------------------------- factorial
for n in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 15, 20, 25, 30, 40, 50, 100, 170]:
    add("factorial", "%d!" % n, tags=["integer"])

# ---------------------------------------------------------------- combinatorics
for n, r in [(5, 2), (10, 3), (10, 0), (10, 10), (52, 5), (100, 50), (6, 3), (20, 7), (49, 6), (8, 4)]:
    add("combinatorics", "nCr(%d,%d)" % (n, r), tags=["combination"])
for n, r in [(5, 2), (10, 3), (10, 0), (52, 5), (6, 3), (20, 7), (7, 3), (12, 4), (9, 9), (8, 1)]:
    add("combinatorics", "nPr(%d,%d)" % (n, r), tags=["permutation"])
for expr in ["nCr(1000,2)", "nCr(30,15)", "nPr(15,5)",
             "nCr(4,2)+nPr(4,2)", "nCr(5,2)*nPr(5,2)"]:
    add("combinatorics", expr, tags=["mixed"])

# ---------------------------------------------------------------------- percent
for expr in [
    "50%*20", "200*15%", "12.5%", "25%*80", "10%*250", "0.5%*1000",
    "100%*7", "33.3%*3", "150%*40", "75%*16", "(50+10)%*20",
    "200*(1+15%)", "200*(1-15%)", "80/50%", "5%+5%", "50%*50%",
    "1.5%*2000", "0.25%*8000", "99%*99", "125%*8",
]:
    add("percent", expr, tags=["percent"])

# -------------------------------------------------------------------- constants
for expr in [
    "pi", "e", "2*pi", "pi/2", "pi/3", "pi/4", "pi/6", "3*pi",
    "pi^2", "pi^3", "1/pi", "sqrt(pi)", "e^2", "e^3", "1/e", "sqrt(e)",
    "e^pi", "pi^e", "e^-1", "2^e", "e^0.5", "exp(1)", "exp(0)", "exp(-1)",
    "pi*e", "pi/e", "e/pi", "4*pi/3", "1/(2*pi)", "sqrt(2*pi)",
    "pi/180", "180/pi", "e^10", "pi^0.5", "ln(pi)",
    "ln(e)", "2*e", "e/2", "pi^0", "pi/pi",
]:
    add("constants", expr, tags=["constant"])

# ----------------------------------------------------------- scientific notation
for expr in [
    "1.23e5", "1e3", "1e-3", "6.022e23", "6.626e-34", "1.6e-19",
    "9.11e-31", "3e8", "1.38e-23", "5.97e24",
    "1.23e5+4.56e4", "6.022e23*2", "1e-9/3", "1.6e-19*1e10",
    "9.11e-31*9e16", "3e8*2.5", "1e100/1e40", "1e-100*1e40",
    "2.5e-3+7.5e-3", "4.2e6-1.2e5", "1e0", "0.000123",
    "1.23456789e10", "9.999999e-10", "1e308", "1e-308",
    "6.02e23/3.01e23", "1.5e-5*2e5", "sqrt(1e10)", "1/(2e-3)",
]:
    add("scientific_notation", expr, tags=["scientific-notation"])

# --------------------------------------------------------------------- boundary
for expr in [
    "0", "0+0", "0*5", "0/5", "0^5",
    "-1", "-0.5", "-100", "-(2^2)", "-2^3",
    "10^100", "10^300", "2^1000", "1000!",
    "10^-100", "10^-300", "1/10^300", "2^-1000",
    "sin(1e-20)", "tan(1e-20)", "1-cos(1e-10)", "exp(1e-10)-1",
    "1-1", "pi-pi", "sqrt(0)", "ln(1)", "sin(0)", "cos(0)",
    "10^15+1", "1e15-1",
]:
    add("boundary", expr, tags=["boundary"])

# ---------------------------------------------------------------------- finalize
for index, case in enumerate(CASES, 1):
    case["id"] = "NC-%04d" % index

counts = {}
for case in CASES:
    counts[case["category"]] = counts.get(case["category"], 0) + 1

problems = []
for category, quota in QUOTAS.items():
    if counts.get(category, 0) != quota:
        problems.append("%s: %d != %d" % (category, counts.get(category, 0), quota))
if len(CASES) != 500:
    problems.append("total: %d != 500" % len(CASES))
if problems:
    raise SystemExit("category quotas not met:\n  " + "\n  ".join(problems))

canonical = json.dumps(CASES, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
digest = hashlib.sha256(canonical.encode("utf-8")).hexdigest()

meta = {
    "schema": "papercalc.numeric-meta/1",
    "version": "1.0.0",
    "total": len(CASES),
    "categories": {name: counts[name] for name in QUOTAS},
    "precision": {
        "generator_dps": numeric_ref.MP_DPS,
        "reference_significant_digits": numeric_ref.REF_SIG,
        "crosscheck": "sympy at %d dps" % numeric_ref.SYM_DPS,
        "crosscheck_tolerance": numeric_ref.CROSSCHECK_TOL,
        "display_digits": numeric_ref.DISPLAY_SIG,
        "engine_internal_digits": 40,
    },
    "cases_sha256": digest,
    "generated_by": "gen_numeric_cases.py",
}
payload = {
    "schema": "papercalc.numeric-cases/1",
    "meta": meta,
    "cases": CASES,
}
with open(os.path.join(HERE, "numeric_cases.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(payload, fh, ensure_ascii=False, indent=2)
    fh.write("\n")
with open(os.path.join(HERE, "meta.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(meta, fh, ensure_ascii=False, indent=2)
    fh.write("\n")

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")
print("wrote %d cases" % len(CASES))
for name in QUOTAS:
    print("  %-22s %d" % (name, counts[name]))
print("sha256 %s" % digest)
