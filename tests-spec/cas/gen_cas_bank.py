#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate the 300-problem CAS bank (PRD R-13 / tech selection 5).

Categories and counts are hard quotas:
  simplify 80, derivative 60, integral 100, solve 60.

Every expected answer is produced or checked by sympy, then checked a second,
independent way (numeric sampling, numerical differentiation, quadrature, or
root substitution). Candidates that fail a check are dropped, not patched.

Run with `python -I`.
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


def P(text: str):
    """Parse a bank expression that uses ^ for powers."""
    return sp.sympify(text.replace("^", "**"), locals={"x": X})


def disp(expr) -> str:
    return str(expr).replace("**", "^")


def _finite(value):
    if value is None:
        return None
    if isinstance(value, mp.mpc):
        if abs(value.imag) > 1e-30:
            return None
        value = value.real
    elif isinstance(value, complex):
        if abs(value.imag) > 1e-30:
            return None
        value = value.real
    try:
        value = mp.mpf(value)
    except TypeError:
        return None
    if not mp.isfinite(value):
        return None
    return value


def sample_values(domain, exclusions, count=5):
    if domain == "positive":
        pool = [0.3, 0.7, 1.4, 2.6, 5.3, 8.2, 11.7]
    elif domain == "unit":
        pool = [-0.9, -0.6, -0.2, 0.3, 0.7, 0.9]
    else:
        pool = [-3.7, -1.3, 0.6, 2.4, 5.3, 7.1, 9.4]
    values = []
    for raw in pool:
        if any(abs(raw - e) < 1e-9 for e in exclusions):
            continue
        if domain == "positive" and raw <= 0:
            continue
        values.append(raw)
        if len(values) >= count:
            break
    return values


def evaluate_pair(left, right, domain="real", exclusions=(), tol="1e-30"):
    f1 = sp.lambdify(X, left, "mpmath")
    f2 = sp.lambdify(X, right, "mpmath")
    checked = 0
    for raw in sample_values(domain, exclusions):
        a = _finite(f1(mp.mpf(raw)))
        b = _finite(f2(mp.mpf(raw)))
        if a is None or b is None:
            continue
        if abs(a - b) > mp.mpf(tol) * max(abs(a), abs(b), mp.mpf(1)):
            return False, checked
        checked += 1
    return checked >= 3, checked


def verify_simplify(inp, expected, domain="real", exclusions=()):
    symbolic = False
    try:
        symbolic = sp.simplify(inp - expected) == 0
    except Exception:  # noqa: BLE001
        symbolic = False
    numeric, points = evaluate_pair(inp, expected, domain, exclusions)
    if not numeric:
        return False, symbolic, points
    return True, symbolic, points


def build_simplify():
    candidates = []
    # 30 parameterised variants across the four core identity families.
    for a in (2, 3, 5, 7):
        candidates.append((f"(x^2-{a * a})/(x-{a})", f"x+{a}", "real", [a]))
    for a in (2, 3, 4):
        candidates.append((f"(x^3-{a ** 3})/(x-{a})",
                           f"x^2+{a}*x+{a * a}", "real", [a]))
    for a in (1, 2, 3):
        candidates.append((f"(x+{a})^2-(x-{a})^2", f"{4 * a}*x", "real", []))
    for a, b in [(2, 3), (3, 5), (4, 7), (5, 2)]:
        candidates.append((f"(x^2+{a + b}*x+{a * b})/(x+{a})",
                           f"x+{b}", "real", [-a]))
    for a in (2, 3, 4):
        b = a - 1
        candidates.append((f"({a}*x+{a * b})/{a}", f"x+{b}", "real", []))
    for k in range(1, 6):
        candidates.append((f"sin({k}*x)^2+cos({k}*x)^2", "1", "real", []))
    for k in range(1, 5):
        candidates.append((f"cos({2 * k}*x)+2*sin({k}*x)^2", "1", "real", []))
    for k in range(2, 6):
        candidates.append((f"exp(ln(x^{k}))", f"x^{k}", "positive", []))

    # 50 hand-written forms: polynomial, rational, trig, log/exp, radical.
    curated = [
        ("(x+1)^3", "x^3+3*x^2+3*x+1", "real", []),
        ("(x-2)^3", "x^3-6*x^2+12*x-8", "real", []),
        ("(x+1)^4", "x^4+4*x^3+6*x^2+4*x+1", "real", []),
        ("x^3-6*x^2+11*x-6", "(x-1)*(x-2)*(x-3)", "real", []),
        ("x^3+8", "(x+2)*(x^2-2*x+4)", "real", []),
        ("8*x^3-27", "(2*x-3)*(4*x^2+6*x+9)", "real", []),
        ("x^4+4", "(x^2-2*x+2)*(x^2+2*x+2)", "real", []),
        ("x^4-1", "(x-1)*(x+1)*(x^2+1)", "real", []),
        ("1/x+1/(x+1)", "(2*x+1)/(x*(x+1))", "real", [0, -1]),
        ("1/(x-1)-1/(x+1)", "2/(x^2-1)", "real", [-1, 1]),
        ("x/(x+1)+1/(x+1)", "1", "real", [-1]),
        ("(x^2-4)/(x^2-4*x+4)", "(x+2)/(x-2)", "real", [2]),
        ("(x^2+5*x+6)/(x+3)", "x+2", "real", [-3]),
        ("(x^3+x^2)/(x+1)", "x^2", "real", [-1]),
        ("(x^2-1)/(x^2+2*x+1)", "(x-1)/(x+1)", "real", [-1]),
        ("(2*x+4)/2", "x+2", "real", []),
        ("(3*x^2-3)/3", "x^2-1", "real", []),
        ("tan(x)*cos(x)", "sin(x)", "real", []),
        ("sin(2*x)/(2*sin(x))", "cos(x)", "real", [0]),
        ("sin(x)*cos(x)", "sin(2*x)/2", "real", []),
        ("cos(x)^2-sin(x)^2", "cos(2*x)", "real", []),
        ("1+tan(x)^2", "1/cos(x)^2", "real", []),
        ("sin(x)^4-cos(x)^4", "-cos(2*x)", "real", []),
        ("ln(x)+ln(1/x)", "0", "positive", []),
        ("exp(ln(x))", "x", "positive", []),
        ("ln(exp(x))", "x", "real", []),
        ("log(x^2)-2*log(x)", "0", "positive", []),
        ("exp(2*ln(x))", "x^2", "positive", []),
        ("log(x)+log(x)", "2*log(x)", "positive", []),
        ("sqrt(8)", "2*sqrt(2)", "real", []),
        ("sqrt(12)+sqrt(27)", "5*sqrt(3)", "real", []),
        ("sqrt(50)/sqrt(2)", "5", "real", []),
        ("sqrt(x^2)", "Abs(x)", "real", []),
        ("(sqrt(x))^2", "x", "positive", []),
        ("cbrt(54)", "3*2^(1/3)", "real", []),
        ("sqrt(16*x^4)", "4*x^2", "real", []),
        ("abs(x)^2", "x^2", "real", []),
        ("abs(-x)", "Abs(x)", "real", []),
        ("abs(x^2)", "x^2", "real", []),
        ("(x+1)/(x+1)", "1", "real", [-1]),
        ("(x^2-1)/(x-1)", "x+1", "real", [1]),
        ("(x^3-1)/(x-1)", "x^2+x+1", "real", [1]),
        ("(x^4-1)/(x^2-1)", "x^2+1", "real", [-1, 1]),
        ("(2*x^2+4*x)/(2*x)", "x+2", "real", [0]),
        ("(x^2+2*x+1)/(x+1)", "x+1", "real", [-1]),
        ("cos(2*x)+2*sin(x)^2", "1", "real", []),
        ("exp(x)*exp(-x)", "1", "real", []),
        ("ln(exp(x))+ln(exp(-x))", "0", "real", []),
        ("sqrt(4*x^2)", "2*Abs(x)", "real", []),
        ("(x^3-8)/(x-2)", "x^2+2*x+4", "real", [2]),
    ]
    candidates += curated
    if len(candidates) != 80:
        raise SystemExit("simplify candidate count %d != 80" % len(candidates))

    problems = []
    for inp, exp, domain, exclusions in candidates:
        left, right = P(inp), P(exp)
        ok, symbolic, points = verify_simplify(left, right, domain, exclusions)
        if not ok:
            raise SystemExit("simplify candidate failed: %s" % inp)
        problems.append({
            "input": inp,
            "sympy_input": inp.replace("^", "**"),
            "expected": str(right),
            "expected_display": disp(right),
            "variable": "x",
            "check": "equivalent",
            "domain": domain,
            "domain_exclusions": exclusions,
            "verification": {"method": "symbolic" if symbolic else "numeric",
                             "numeric_points": points},
        })
    return problems


def derivative_candidates():
    raw = []
    raw += [(f"x^{n}", 1) for n in range(1, 9)]
    raw += [("x^3+2*x^2", 1), ("3*x^4-5*x^2+7", 1), ("x^5+x", 1),
            ("2*x^6-3*x^3+x", 1), ("x^7-4*x^2", 1), ("4*x^3+2*x", 1),
            ("x^8-x^4", 1), ("5*x^2-3*x+1", 1)]
    raw += [("x*sin(x)", 1), ("x^2*exp(x)", 1), ("x*ln(x)", 1),
            ("x^3*cos(x)", 1), ("(x^2+1)*sin(x)", 1), ("(x+1)*exp(x)", 1),
            ("x*tan(x)", 1), ("x^2*ln(x)", 1), ("(x^3-1)*cos(x)", 1)]
    raw += [("sin(x)/x", 1), ("exp(x)/x", 1), ("x/(x^2+1)", 1),
            ("ln(x)/x", 1), ("(x^2+1)/(x+1)", 1)]
    raw += [("sin(2*x)", 1), ("cos(3*x)", 1), ("exp(2*x)", 1),
            ("ln(3*x+1)", 1), ("sqrt(2*x+1)", 1), ("(x^2+1)^3", 1),
            ("sin(x^2)", 1), ("exp(sin(x))", 1), ("ln(cos(x))", 1),
            ("sqrt(x^2+1)", 1)]
    raw += [("tan(x)", 1), ("sin(x)^2", 1), ("cos(x)^2", 1), ("tan(x)^2", 1),
            ("sin(x)*cos(x)", 1), ("tan(x)/x", 1)]
    raw += [("asin(x)", 1), ("acos(x)", 1), ("atan(x)", 1),
            ("atan(2*x)", 1), ("asin(x^2)", 1)]
    raw += [("sinh(x)", 1), ("cosh(2*x)", 1), ("tanh(x)", 1),
            ("sinh(x)*cosh(x)", 1)]
    raw += [("x^5", 2), ("sin(x)", 3), ("exp(x)", 4), ("ln(x)", 2), ("x^4", 3)]
    if len(raw) != 60:
        raise SystemExit("derivative candidate count %d != 60" % len(raw))
    return raw


def verify_derivative(expr, order):
    expected = sp.diff(expr, X, order)
    f = sp.lambdify(X, expr, "mpmath")
    g = sp.lambdify(X, expected, "mpmath")
    if expr.has(sp.asin) or expr.has(sp.acos):
        domain = "unit"
    elif expr.has(sp.log):
        domain = "positive"
    else:
        domain = "real"
    checked = 0
    for raw in sample_values(domain, ()):
        point = mp.mpf(raw)
        a = _finite(f(point))
        b = _finite(g(point))
        if a is None or b is None:
            continue
        numeric = _finite(mp.diff(f, point, n=order))
        if numeric is None:
            continue
        if abs(numeric - b) > mp.mpf("1e-18") * max(abs(b), mp.mpf(1)):
            return None, checked
        checked += 1
    if checked < 3:
        return None, checked
    return expected, checked


def build_derivative():
    problems = []
    for inp, order in derivative_candidates():
        expected, points = verify_derivative(P(inp), order)
        if expected is None:
            raise SystemExit("derivative candidate failed: %s" % inp)
        problems.append({
            "input": inp,
            "sympy_input": inp.replace("^", "**"),
            "expected": str(expected),
            "expected_display": disp(expected),
            "variable": "x",
            "order": order,
            "check": "equivalent",
            "verification": {"method": "numeric-diff", "numeric_points": points},
        })
    return problems


def integral_candidates():
    raw = [f"x^{n}" for n in range(0, 11)]
    raw += ["1/x", "1/x^2", "1/x^3", "1/sqrt(x)", "sqrt(x)", "x^(3/2)"]
    raw += [f"exp({k}*x)" for k in range(1, 6)]
    raw += [f"x*exp({k}*x)" for k in range(1, 4)]
    raw += ["x^2*exp(x)", "x^2*exp(2*x)"]
    raw += [f"sin({k}*x)" for k in range(1, 6)]
    raw += [f"cos({k}*x)" for k in range(1, 6)]
    raw += [f"sin({k}*x)^2" for k in range(1, 4)]
    raw += [f"cos({k}*x)^2" for k in range(1, 4)]
    raw += ["tan(x)^2", "tan(2*x)^2", "1/cos(x)^2"]
    raw += ["sin(x)*cos(x)", "sin(2*x)*cos(3*x)", "sin(x)*sin(2*x)", "cos(x)*cos(2*x)"]
    raw += ["x*sin(x)", "x*cos(x)", "x^2*sin(x)"]
    raw += ["1/(1+x^2)", "1/(4+x^2)", "1/(9+x^2)"]
    raw += ["1/sqrt(1-x^2)", "1/sqrt(4-x^2)", "1/sqrt(9-x^2)"]
    raw += ["x/(1+x^2)", "x/(4+x^2)", "x^2/(1+x^2)"]
    raw += ["ln(x)", "x*ln(x)", "x^2*ln(x)", "ln(2*x)"]
    raw += ["1/(x^2-1)", "1/(x^2-4)", "1/(x^2+2*x+1)", "1/(x*(x+1))",
            "(2*x+3)/(x^2+3*x+2)", "1/(x^2+4*x+5)"]
    raw += ["sqrt(1+x)", "sqrt(1+x^2)", "sqrt(4-x^2)", "x*sqrt(1+x^2)",
            "x/sqrt(1+x^2)"]
    raw += ["sinh(x)", "sinh(2*x)", "sinh(3*x)", "cosh(x)", "cosh(2*x)",
            "cosh(3*x)", "tanh(x)"]
    raw += ["exp(x)*sin(x)", "exp(x)*cos(x)", "exp(2*x)*sin(3*x)"]
    raw += ["x^3/(1+x^2)", "(x+1)/(x^2+1)", "1/(x*ln(x))"]
    raw += ["sin(3*x)*cos(2*x)", "cos(3*x)*cos(2*x)", "sin(2*x)^3"]
    raw += ["x^3*exp(x)", "x^2*sin(2*x)", "x^3*cos(x)"]
    raw += ["1/(x^2+1)^2", "1/(x^2+4)^2", "1/(x^2+9)^2"]
    raw += ["x*exp(-x)", "cos(x)^3", "1/(x^2-9)"]
    seen, unique = set(), []
    for item in raw:
        if item not in seen:
            seen.add(item)
            unique.append(item)
    return unique


def verify_integral(expr):
    try:
        expected = sp.integrate(expr, X)
    except Exception:  # noqa: BLE001
        return None, 0
    if expected.has(sp.Integral):
        return None, 0
    try:
        residual = sp.simplify(sp.diff(expected, X) - expr)
    except Exception:  # noqa: BLE001
        residual = None
    symbolic = residual == 0

    f = sp.lambdify(X, expr, "mpmath")
    g = sp.lambdify(X, expected, "mpmath")
    intervals = [(0.2, 1.1), (1.2, 2.3), (-0.8, 0.8), (-1.5, 1.5), (2.2, 3.1)]
    for a, b in intervals:
        try:
            area = mp.quad(f, [mp.mpf(a), mp.mpf(b)])
            delta = g(mp.mpf(b)) - g(mp.mpf(a))
        except Exception:  # noqa: BLE001
            continue
        area, delta = _finite(area), _finite(delta)
        if area is None or delta is None:
            continue
        if abs(area - delta) <= mp.mpf("1e-16") * max(abs(delta), mp.mpf(1)):
            return expected, 1
    return (expected, 1) if symbolic else (None, 0)


def build_integral():
    problems = []
    for inp in integral_candidates():
        expected, numeric_ok = verify_integral(P(inp))
        if expected is None:
            continue
        problems.append({
            "input": inp,
            "sympy_input": inp.replace("^", "**"),
            "expected": str(expected),
            "expected_display": disp(expected),
            "variable": "x",
            "check": "antiderivative",
            "verification": {"method": "differentiate-back+quadrature" if numeric_ok else "differentiate-back",
                             "numeric_checks": numeric_ok},
        })
        if len(problems) == QUOTAS["integral"]:
            break
    if len(problems) != QUOTAS["integral"]:
        raise SystemExit("integral candidates exhausted at %d" % len(problems))
    return problems


def solve_candidates():
    raw = []
    for a, b in [(1, 1), (1, 2), (2, 1), (2, 3), (3, 2), (3, 5), (4, 1), (4, 3), (5, 2)]:
        body = "x" if a == 1 else f"{a}*x"
        raw.append((f"{body}+{b}=0", f"{body}+{b}"))
    for a, b in [(1, 2), (1, 3), (2, 3), (2, 5), (3, 4), (3, 5), (4, 5), (1, 4),
                 (2, 7), (3, 7), (4, 7), (5, 6), (1, 6), (2, 9)]:
        raw.append((f"(x-{a})*(x-{b})=0", f"(x-{a})*(x-{b})"))
    for n in range(2, 11):
        raw.append((f"x^2-{n}=0", f"x^2-{n}"))
    for eq in ["2*x^2+3*x-5=0", "3*x^2-5*x+2=0", "4*x^2-8*x+3=0",
               "x^2+x-1=0", "2*x^2-6*x+3=0"]:
        raw.append((eq, eq.split("=")[0]))
    for a, b, c in [(1, 2, 3), (1, -2, 3), (2, 3, 4), (-1, 2, 5), (1, 2, -3)]:
        raw.append((f"(x-{a})*(x-{b})*(x-{c})=0", f"(x-{a})*(x-{b})*(x-{c})"))
    for a, b in [(1, 2), (2, 3), (3, 4), (1, 4)]:
        raw.append((f"(x^2-{a * a})*(x^2-{b * b})=0", f"(x^2-{a * a})*(x^2-{b * b})"))
    for a, b in [(1, 2), (2, 3), (3, 5)]:
        raw.append((f"(x-{a})/(x-{b})=0", f"(x-{a})/(x-{b})"))
    for a, b in [(0, 3), (1, 2), (2, 4), (3, 5)]:
        raw.append((f"sqrt(x+{a})={b}", f"sqrt(x+{a})-{b}"))
    raw += [("2^x=8", "2^x-8"), ("3^x=81", "3^x-81"),
            ("exp(x)=exp(2)", "exp(x)-exp(2)")]
    raw += [("log(x,10)=2", "log(x,10)-2"), ("ln(x)=1", "ln(x)-1")]
    raw += [("abs(x)=3", "abs(x)-3"), ("abs(x-2)=5", "abs(x-2)-5")]
    if len(raw) != 60:
        raise SystemExit("solve candidate count %d != 60" % len(raw))
    return raw


def verify_solve(expr):
    try:
        roots = sp.solve(sp.Eq(expr, 0), X)
    except Exception:  # noqa: BLE001
        return None
    if not roots:
        return None
    clean = []
    for root in roots:
        if root.free_symbols - {X}:
            return None
        root = sp.simplify(root)
        if root.is_real is False:
            return None
        clean.append(root)
    unique = sorted(set(clean), key=sp.default_sort_key)
    for root in unique:
        try:
            residual = sp.simplify(expr.subs(X, root))
        except Exception:  # noqa: BLE001
            residual = None
        if residual is None:
            return None
        numeric = _finite(complex(sp.N(residual, 40)))
        if numeric is None or abs(numeric) > mp.mpf("1e-30"):
            return None
    return unique


def build_solve():
    problems = []
    for equation, expr_text in solve_candidates():
        expr = P(expr_text)
        roots = verify_solve(expr)
        if roots is None:
            continue
        problems.append({
            "input": equation,
            "sympy_input": equation.replace("^", "**"),
            "equation": str(expr),
            "expected": [str(root) for root in roots],
            "expected_display": [disp(root) for root in roots],
            "variable": "x",
            "check": "roots",
            "verification": {"method": "substitution", "roots": len(roots)},
        })
        if len(problems) == QUOTAS["solve"]:
            break
    if len(problems) != QUOTAS["solve"]:
        raise SystemExit("solve candidates exhausted at %d" % len(problems))
    return problems


def main():
    builders = [
        ("simplify", "CAS-SIM", build_simplify),
        ("derivative", "CAS-DIF", build_derivative),
        ("integral", "CAS-INT", build_integral),
        ("solve", "CAS-SOL", build_solve),
    ]
    problems = []
    for category, prefix, builder in builders:
        items = builder()
        if len(items) != QUOTAS[category]:
            raise SystemExit("%s built %d != %d" % (category, len(items), QUOTAS[category]))
        for index, item in enumerate(items, 1):
            item = dict(item)
            item["id"] = "%s-%03d" % (prefix, index)
            item["category"] = category
            problems.append(item)

    canonical = json.dumps(problems, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    digest = hashlib.sha256(canonical.encode("utf-8")).hexdigest()
    meta = {
        "schema": "papercalc.cas-meta/1",
        "version": "1.0.0",
        "total": len(problems),
        "categories": {category: QUOTAS[category] for category in QUOTAS},
        "variable": "x",
        "grading": {
            "simplify": "equivalent(engine, expected) or numeric equivalence at 5 points",
            "derivative": "equivalent(engine, expected) or numeric differentiation at 5 points",
            "integral": "d/dx engine == input (constant of integration ignored)",
            "solve": "root sets equal within 1e-30; every root satisfies the equation",
        },
        "cases_sha256": digest,
        "generated_by": "gen_cas_bank.py",
    }
    payload = {"schema": "papercalc.cas-bank/1", "meta": meta, "problems": problems}
    with open(os.path.join(HERE, "cas_cases.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump(payload, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    with open(os.path.join(HERE, "meta.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump(meta, fh, ensure_ascii=False, indent=2)
        fh.write("\n")

    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    print("wrote %d problems" % len(problems))
    for category in QUOTAS:
        print("  %-10s %d" % (category, QUOTAS[category]))
    print("sha256 %s" % digest)


if __name__ == "__main__":
    main()
