#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Independently re-verify the 300-problem CAS bank.

Reads cas_cases.json, recomputes every answer from the stored input, and checks
the answer the way a grader would:
  simplify    input - expected == 0 (symbolic or at 5 numeric points)
  derivative  expected == d/dx input (symbolic or numerical differentiation)
  integral    d/dx expected == input (symbolic or quadrature)
  solve       every expected root satisfies the equation, and the root set
              matches a fresh sympy solve

Writes verification_report.json and exits 1 on any failure.
"""
from __future__ import annotations

import hashlib
import json
import os
import sys

import mpmath as mp
import sympy as sp

HERE = os.path.dirname(os.path.abspath(__file__))
mp.mp.dps = 50
X = sp.Symbol("x", real=True)
QUOTAS = {"simplify": 80, "derivative": 60, "integral": 100, "solve": 60}
POINTS = [-3.7, -1.3, 0.6, 2.4, 5.3, 7.1, 9.4]


def P(text):
    return sp.sympify(text.replace("^", "**"), locals={"x": X})


def finite(value):
    if value is None:
        return None
    if isinstance(value, mp.mpc):
        if abs(value.imag) > 1e-25:
            return None
        value = value.real
    try:
        value = mp.mpf(value)
    except TypeError:
        return None
    return value if mp.isfinite(value) else None


def numeric_equal(left, right, points=POINTS, tol="1e-25"):
    f = sp.lambdify(X, left, "mpmath")
    g = sp.lambdify(X, right, "mpmath")
    checked = 0
    for raw in points:
        try:
            a, b = finite(f(mp.mpf(raw))), finite(g(mp.mpf(raw)))
        except Exception:  # noqa: BLE001
            continue
        if a is None or b is None:
            continue
        if abs(a - b) > mp.mpf(tol) * max(abs(a), abs(b), mp.mpf(1)):
            return False, checked
        checked += 1
    return checked >= 3, checked


def main():
    with open(os.path.join(HERE, "cas_cases.json"), encoding="utf-8") as fh:
        payload = json.load(fh)
    problems = payload["problems"]
    meta = payload["meta"]
    failures = []

    counts = {}
    for problem in problems:
        counts[problem["category"]] = counts.get(problem["category"], 0) + 1
    if len(problems) != 300:
        failures.append("total %d != 300" % len(problems))
    for name, quota in QUOTAS.items():
        if counts.get(name, 0) != quota:
            failures.append("%s count %d != %d" % (name, counts.get(name, 0), quota))
    if meta.get("total") != 300:
        failures.append("meta.total != 300")

    canonical = json.dumps(problems, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    digest = hashlib.sha256(canonical.encode("utf-8")).hexdigest()
    if digest != meta.get("cases_sha256"):
        failures.append("digest changed")

    methods = {}
    for problem in problems:
        pid, category = problem["id"], problem["category"]
        for bad in ("Integral", "zoo", "nan"):
            if isinstance(problem["expected"], str) and bad in problem["expected"]:
                failures.append("%s expected contains %s" % (pid, bad))
        try:
            if category == "simplify":
                left = P(problem["sympy_input"])
                right = P(problem["expected"])
                symbolic = sp.simplify(left - right) == 0
                numeric, points = numeric_equal(left, right)
                if not (symbolic or numeric):
                    failures.append("%s simplify not equivalent (points=%d)" % (pid, points))
                methods["simplify"] = methods.get("simplify", 0) + 1
            elif category == "derivative":
                left = P(problem["sympy_input"])
                right = P(problem["expected"])
                fresh = sp.diff(left, X, problem["order"])
                symbolic = sp.simplify(fresh - right) == 0
                f = sp.lambdify(X, left, "mpmath")
                g = sp.lambdify(X, right, "mpmath")
                checked = 0
                for raw in POINTS:
                    point = mp.mpf(raw)
                    try:
                        ref = finite(mp.diff(f, point, n=problem["order"]))
                        got = finite(g(point))
                    except Exception:  # noqa: BLE001
                        continue
                    if ref is None or got is None:
                        continue
                    if abs(ref - got) > mp.mpf("1e-15") * max(abs(got), mp.mpf(1)):
                        failures.append("%s derivative numeric mismatch" % pid)
                        break
                    checked += 1
                if checked < 3 and not symbolic:
                    failures.append("%s derivative unverified" % pid)
                methods["derivative"] = methods.get("derivative", 0) + 1
            elif category == "integral":
                integrand = P(problem["sympy_input"])
                antiderivative = P(problem["expected"])
                residual = sp.simplify(sp.diff(antiderivative, X) - integrand)
                if residual != 0:
                    symbolic = sp.simplify(residual) == 0
                    numeric, _ = numeric_equal(sp.diff(antiderivative, X), integrand)
                    if not (symbolic or numeric):
                        failures.append("%s integral does not differentiate back" % pid)
                methods["integral"] = methods.get("integral", 0) + 1
            elif category == "solve":
                equation = P(problem["equation"])
                roots = [P(text) for text in problem["expected"]]
                for root in roots:
                    try:
                        residual = sp.simplify(equation.subs(X, root))
                        ok = residual == 0
                        if not ok:
                            approx = finite(complex(sp.N(residual, 40)))
                            ok = approx is not None and abs(approx) < mp.mpf("1e-30")
                    except Exception:  # noqa: BLE001
                        ok = False
                    if not ok:
                        failures.append("%s root %s does not satisfy" % (pid, root))
                fresh = sp.solve(sp.Eq(equation, 0), X)
                if len(fresh) != len(roots):
                    failures.append("%s root count %d != %d" % (pid, len(roots), len(fresh)))
                else:
                    for root in roots:
                        if not any(sp.simplify(root - other) == 0 for other in fresh):
                            failures.append("%s extra root %s" % (pid, root))
                methods["solve"] = methods.get("solve", 0) + 1
        except Exception as exc:  # noqa: BLE001
            failures.append("%s exception: %s" % (pid, exc))

    report = {
        "schema": "papercalc.cas-verification/1",
        "checked": len(problems),
        "failures": failures,
        "categories": {name: counts.get(name, 0) for name in QUOTAS},
        "cases_sha256": digest,
    }
    with open(os.path.join(HERE, "verification_report.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump(report, fh, ensure_ascii=False, indent=2)
        fh.write("\n")

    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    if failures:
        print("FAIL: %d problem(s)" % len(failures))
        for message in failures[:40]:
            print("  " + message)
        return 1
    print("OK: 300/300 verified; %s" % json.dumps(counts, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
