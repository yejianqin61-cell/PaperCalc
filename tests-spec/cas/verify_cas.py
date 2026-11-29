#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Independently re-verify the 300-problem CAS bank and the M2 reference cases.

CAS bank (unchanged contract):
  simplify    input - expected == 0 (symbolic or at 5 numeric points)
  derivative  expected == d/dx input (symbolic or numerical differentiation)
  integral    d/dx expected == input (symbolic or quadrature)
  solve       every expected root satisfies the equation, and the root set
              matches a fresh sympy solve

M2 reference cases (tests-spec/cas/m2_cases.json):
  equation    exact roots: substitution, multiplicity and fresh real roots;
              numeric roots: residual at 50 dps and fresh real-root count;
              no-real-root: empty real root set, negative discriminant and
              the stored complex roots satisfy the equation.
  graph       roots, extrema, discontinuities and intersections are checked
              against fresh derivatives, limits, singularities and solves in
              the stored view. A set of deliberately wrong mutations must be
              rejected, so the checker itself is proven able to fail.

Writes verification_report.json and m2_verification_report.json, and exits 1
on any failure.
"""
from __future__ import annotations

import copy
import hashlib
import json
import os
import sys

import mpmath as mp
import sympy as sp

HERE = os.path.dirname(os.path.abspath(__file__))
CAS_FILE = os.path.join(HERE, "cas_cases.json")
CAS_REPORT = os.path.join(HERE, "verification_report.json")
M2_FILE = os.path.join(HERE, "m2_cases.json")
M2_REPORT = os.path.join(HERE, "m2_verification_report.json")
M2_SCHEMA = "papercalc.m2-reference-cases/1"
mp.mp.dps = 50
X = sp.Symbol("x", real=True)
QUOTAS = {"simplify": 80, "derivative": 60, "integral": 100, "solve": 60}
POINTS = [-3.7, -1.3, 0.6, 2.4, 5.3, 7.1, 9.4]


def P(text):
    return sp.sympify(str(text).replace("^", "**"), locals={"x": X})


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


def same_value(left, right):
    try:
        return sp.simplify(left - right) == 0
    except Exception:  # noqa: BLE001
        return False


def real_finite_roots(expression):
    """All real roots as a list, or None when sympy cannot return a finite set."""
    try:
        solution = sp.solveset(sp.Eq(expression, 0), X, domain=sp.S.Reals)
    except Exception:  # noqa: BLE001
        return None
    if solution == sp.S.EmptySet:
        return []
    if isinstance(solution, sp.FiniteSet):
        return list(solution)
    return None


def view_bounds(problem):
    view = problem.get("view")
    if not view:
        return None
    return (P(view["xmin"]), P(view["xmax"]), P(view["ymin"]), P(view["ymax"]))


def in_view_x(value, view):
    return view is None or bool(view[0] <= value <= view[1])


def in_view_point(x_value, y_value, view):
    return view is None or (
        bool(view[0] <= x_value <= view[1]) and bool(view[2] <= y_value <= view[3])
    )


def check_equation(problem, failures):
    pid = problem.get("id", "M2-EQ-?")
    kind = problem.get("solution_kind")
    if kind not in ("exact", "numeric", "no-real-root"):
        failures.append("%s invalid solution_kind %r" % (pid, kind))
        return
    try:
        expression = P(problem["equation"])
        expected = [P(text) for text in problem.get("expected", [])]
    except Exception as exc:  # noqa: BLE001
        failures.append("%s unparsable equation or root: %s" % (pid, exc))
        return

    fresh = real_finite_roots(expression)

    if kind == "no-real-root":
        if expected:
            failures.append("%s no-real-root case stores real roots" % pid)
        if fresh != []:
            failures.append("%s fresh real roots are not empty: %s" % (pid, fresh))
        if expression.is_polynomial(X):
            discriminant = sp.discriminant(expression, X)
            if discriminant.is_real is False or discriminant >= 0:
                failures.append("%s discriminant %s is not negative" % (pid, discriminant))
        for text in problem.get("complex_roots", []):
            try:
                residual = sp.simplify(expression.subs(X, P(text)))
            except Exception:  # noqa: BLE001
                residual = None
            if residual != 0:
                failures.append("%s complex root %s does not satisfy" % (pid, text))
        return

    if not expected:
        failures.append("%s %s case has no expected roots" % (pid, kind))
        return

    if kind == "exact":
        for root in expected:
            try:
                residual = sp.simplify(expression.subs(X, root))
            except Exception:  # noqa: BLE001
                residual = None
            if residual != 0:
                failures.append("%s root %s does not satisfy the equation" % (pid, root))

        multiplicities = problem.get("root_multiplicity", [])
        if len(multiplicities) != len(expected):
            failures.append("%s root_multiplicity length %d != %d" % (pid, len(multiplicities), len(expected)))
        else:
            for root, order in zip(expected, multiplicities):
                if not isinstance(order, int) or order < 1:
                    failures.append("%s invalid multiplicity %r at %s" % (pid, order, root))
                    continue
                for derivative_order in range(order):
                    if sp.simplify(sp.diff(expression, X, derivative_order).subs(X, root)) != 0:
                        failures.append("%s root %s is not multiplicity %d" % (pid, root, order))
                        break
                if sp.simplify(sp.diff(expression, X, order).subs(X, root)) == 0:
                    failures.append("%s root %s has multiplicity above %d" % (pid, root, order))
            if expression.is_polynomial(X) and sum(multiplicities) != sp.degree(expression, X):
                failures.append("%s multiplicities sum %d != degree %d" % (pid, sum(multiplicities), sp.degree(expression, X)))

        if fresh is None:
            failures.append("%s exact roots could not be recomputed" % pid)
        elif len(fresh) != len(expected):
            failures.append("%s fresh root count %d != %d" % (pid, len(fresh), len(expected)))
        else:
            for root in expected:
                if not any(same_value(root, other) for other in fresh):
                    failures.append("%s root %s missing from fresh solve" % (pid, root))
    elif kind == "numeric":
        if len(expected) != 1:
            failures.append("%s numeric case must store exactly one root" % pid)
            return
        tolerance = mp.mpf(problem.get("verification", {}).get("tolerance", "1e-45"))
        function = sp.lambdify(X, expression, "mpmath")
        try:
            residual = abs(function(mp.mpf(str(expected[0]))))
        except Exception as exc:  # noqa: BLE001
            failures.append("%s numeric residual failed: %s" % (pid, exc))
            return
        if not residual <= tolerance:
            failures.append("%s numeric root residual %s > %s" % (pid, residual, tolerance))
        if not expression.is_polynomial(X):
            failures.append("%s numeric case is not a polynomial" % pid)
            return
        try:
            approximate = [complex(root) for root in sp.nroots(expression, n=60, maxsteps=200)]
        except Exception as exc:  # noqa: BLE001
            failures.append("%s nroots failed: %s" % (pid, exc))
            return
        real_roots = [root for root in approximate if abs(root.imag) < 1e-30]
        expected_count = problem.get("verification", {}).get("real_root_count")
        if expected_count is not None and len(real_roots) != expected_count:
            failures.append("%s real root count %d != %d" % (pid, len(real_roots), expected_count))
        if len(real_roots) != 1:
            failures.append("%s numeric case has %d real roots" % (pid, len(real_roots)))
            return
        if abs(real_roots[0] - complex(expected[0])) > 1e-9:
            failures.append("%s numeric root differs from the fresh root" % pid)


def check_graph(problem, failures):
    pid = problem.get("id", "M2-GR-?")
    try:
        expression = P(problem["sympy_input"])
    except Exception as exc:  # noqa: BLE001
        failures.append("%s unparsable expression: %s" % (pid, exc))
        return
    view = view_bounds(problem)

    roots = problem.get("roots", [])
    fresh_roots = real_finite_roots(expression)
    if fresh_roots is None:
        failures.append("%s fresh roots are not a finite set" % pid)
    else:
        fresh_roots = [root for root in fresh_roots if in_view_x(root, view)]
        if len(fresh_roots) != len(roots):
            failures.append("%s root count %d != %d" % (pid, len(roots), len(fresh_roots)))
        for point in roots:
            try:
                root_x, root_y = P(point["x"]), P(point["y"])
            except Exception as exc:  # noqa: BLE001
                failures.append("%s unparsable root: %s" % (pid, exc))
                continue
            if root_y != 0:
                failures.append("%s root %s stores y=%s" % (pid, root_x, root_y))
            if not in_view_point(root_x, root_y, view):
                failures.append("%s root %s is outside the view" % (pid, root_x))
            if not same_value(expression.subs(X, root_x), 0):
                failures.append("%s root %s is not a root" % (pid, root_x))
            if not any(same_value(root_x, other) for other in fresh_roots):
                failures.append("%s root %s missing from fresh solve" % (pid, root_x))
        for other in fresh_roots:
            if not any(same_value(other, P(point["x"])) for point in roots):
                failures.append("%s fresh root %s is not stored" % (pid, other))

    derivative = sp.diff(expression, X)
    second_derivative = sp.diff(expression, X, 2)
    extrema = problem.get("extrema", [])
    fresh_critical = real_finite_roots(derivative)
    if fresh_critical is None:
        failures.append("%s critical points are not a finite set" % pid)
    else:
        fresh_critical = [point for point in fresh_critical if in_view_x(point, view)]
        if len(fresh_critical) != len(extrema):
            failures.append("%s extremum count %d != %d" % (pid, len(extrema), len(fresh_critical)))
    for point in extrema:
        try:
            point_x, point_y = P(point["x"]), P(point["y"])
        except Exception as exc:  # noqa: BLE001
            failures.append("%s unparsable extremum: %s" % (pid, exc))
            continue
        kind = point.get("kind")
        if kind not in ("minimum", "maximum"):
            failures.append("%s invalid extremum kind %r" % (pid, kind))
            continue
        if not in_view_point(point_x, point_y, view):
            failures.append("%s extremum %s is outside the view" % (pid, point_x))
        if not same_value(derivative.subs(X, point_x), 0):
            failures.append("%s extremum %s is not a critical point" % (pid, point_x))
        if not same_value(expression.subs(X, point_x), point_y):
            failures.append("%s extremum %s stores the wrong y" % (pid, point_x))
        curvature = sp.simplify(second_derivative.subs(X, point_x))
        if curvature.is_real is False:
            failures.append("%s extremum %s has complex curvature" % (pid, point_x))
        elif kind == "minimum" and not curvature > 0:
            failures.append("%s %s is not a minimum" % (pid, point_x))
        elif kind == "maximum" and not curvature < 0:
            failures.append("%s %s is not a maximum" % (pid, point_x))
        if fresh_critical is not None and not any(same_value(point_x, other) for other in fresh_critical):
            failures.append("%s extremum %s missing from fresh critical points" % (pid, point_x))

    discontinuities = problem.get("discontinuities", [])
    try:
        singular = sp.singularities(expression, X)
    except Exception:  # noqa: BLE001
        singular = set()
    fresh_singular = [point for point in singular if in_view_x(point, view)]
    if len(fresh_singular) != len(discontinuities):
        failures.append("%s discontinuity count %d != %d" % (pid, len(discontinuities), len(fresh_singular)))
    for point in discontinuities:
        try:
            point_x = P(point["x"])
        except Exception as exc:  # noqa: BLE001
            failures.append("%s unparsable discontinuity: %s" % (pid, exc))
            continue
        kind = point.get("kind")
        if kind not in ("pole", "removable"):
            failures.append("%s invalid discontinuity kind %r" % (pid, kind))
            continue
        if not in_view_x(point_x, view):
            failures.append("%s discontinuity %s is outside the view" % (pid, point_x))
        if point.get("defined") is not False:
            failures.append("%s discontinuity %s must be undefined" % (pid, point_x))
        value = expression.subs(X, point_x)
        if value.is_finite:
            failures.append("%s is defined at %s" % (pid, point_x))
        try:
            left = sp.limit(expression, X, point_x, "-")
            right = sp.limit(expression, X, point_x, "+")
        except Exception as exc:  # noqa: BLE001
            failures.append("%s limit at %s failed: %s" % (pid, point_x, exc))
            continue
        for side, actual in (("left_limit", left), ("right_limit", right)):
            expected_text = point.get(side)
            if expected_text is None:
                continue
            if expected_text == "-infinity":
                matches = actual == -sp.oo
            elif expected_text == "+infinity":
                matches = actual == sp.oo
            else:
                matches = same_value(actual, P(expected_text))
            if not matches:
                failures.append("%s %s at %s is %s, expected %s" % (pid, side, point_x, actual, expected_text))
        if kind == "pole":
            if not (left.is_infinite or right.is_infinite):
                failures.append("%s %s is not a pole" % (pid, point_x))
        elif not (left.is_finite and right.is_finite and same_value(left, right)):
            failures.append("%s %s is not removable" % (pid, point_x))

    intersections = problem.get("intersections", [])
    if "second_sympy_input" in problem:
        try:
            second = P(problem["second_sympy_input"])
        except Exception as exc:  # noqa: BLE001
            failures.append("%s unparsable second expression: %s" % (pid, exc))
            return
        fresh_intersections = real_finite_roots(sp.simplify(expression - second))
        if fresh_intersections is None:
            failures.append("%s intersection roots are not a finite set" % pid)
        else:
            fresh_intersections = [point for point in fresh_intersections if in_view_x(point, view)]
            if len(fresh_intersections) != len(intersections):
                failures.append("%s intersection count %d != %d" % (pid, len(intersections), len(fresh_intersections)))
            for point in intersections:
                try:
                    point_x, point_y = P(point["x"]), P(point["y"])
                except Exception as exc:  # noqa: BLE001
                    failures.append("%s unparsable intersection: %s" % (pid, exc))
                    continue
                if not in_view_point(point_x, point_y, view):
                    failures.append("%s intersection %s is outside the view" % (pid, point_x))
                if not same_value(expression.subs(X, point_x), point_y):
                    failures.append("%s intersection %s misses the first curve" % (pid, point_x))
                if not same_value(second.subs(X, point_x), point_y):
                    failures.append("%s intersection %s misses the second curve" % (pid, point_x))
                if not any(same_value(point_x, other) for other in fresh_intersections):
                    failures.append("%s intersection %s missing from fresh solve" % (pid, point_x))
    elif intersections:
        failures.append("%s stores intersections without a second expression" % pid)


def check_m2_problem(problem, failures):
    category = problem.get("category")
    if category == "equation":
        check_equation(problem, failures)
    elif category == "graph":
        check_graph(problem, failures)
    else:
        failures.append("%s invalid category %r" % (problem.get("id", "M2-?"), category))


def m2_mutations(problems):
    by_id = {problem["id"]: problem for problem in problems}
    checks = []

    def reject(name, case_id, mutate):
        case = copy.deepcopy(by_id.get(case_id))
        if case is None:
            checks.append({"name": name, "case": case_id, "rejected": False, "first_failure": "case missing"})
            return
        mutate(case)
        failures = []
        check_m2_problem(case, failures)
        checks.append(
            {
                "name": name,
                "case": case_id,
                "rejected": bool(failures),
                "first_failure": failures[0] if failures else None,
            }
        )

    reject("wrong-exact-root", "M2-EQ-001", lambda case: case["expected"].__setitem__(1, "4"))
    reject("lost-double-root-multiplicity", "M2-EQ-002", lambda case: case.__setitem__("root_multiplicity", [1]))
    reject(
        "invent-real-root-for-no-real",
        "M2-EQ-003",
        lambda case: (case.__setitem__("solution_kind", "exact"), case.__setitem__("expected", ["0"]), case.__setitem__("root_multiplicity", [1])),
    )
    reject("numeric-labelled-exact", "M2-EQ-004", lambda case: case.__setitem__("solution_kind", "exact"))
    reject("wrong-minimum-y", "M2-GR-001", lambda case: case["extrema"][0].__setitem__("y", "0"))
    reject("missing-pole", "M2-GR-002", lambda case: case.__setitem__("discontinuities", []))
    reject(
        "wrong-intersection-y",
        "M2-GR-004",
        lambda case: case["intersections"][0].__setitem__("y", "1"),
    )
    reject("wrong-cubic-root", "M2-GR-003", lambda case: case["roots"][0].__setitem__("x", "-2"))
    reject(
        "pole-labelled-removable",
        "M2-GR-002",
        lambda case: (case["discontinuities"][0].__setitem__("kind", "removable"), case["discontinuities"][0].__setitem__("left_limit", "2"), case["discontinuities"][0].__setitem__("right_limit", "2")),
    )
    return checks


def verify_cas_bank():
    with open(CAS_FILE, encoding="utf-8") as fh:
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
            elif category == "integral":
                integrand = P(problem["sympy_input"])
                antiderivative = P(problem["expected"])
                residual = sp.simplify(sp.diff(antiderivative, X) - integrand)
                if residual != 0:
                    symbolic = sp.simplify(residual) == 0
                    numeric, _ = numeric_equal(sp.diff(antiderivative, X), integrand)
                    if not (symbolic or numeric):
                        failures.append("%s integral does not differentiate back" % pid)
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
        except Exception as exc:  # noqa: BLE001
            failures.append("%s exception: %s" % (pid, exc))

    report = {
        "schema": "papercalc.cas-verification/1",
        "checked": len(problems),
        "failures": failures,
        "categories": {name: counts.get(name, 0) for name in QUOTAS},
        "cases_sha256": digest,
    }
    with open(CAS_REPORT, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(report, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    return report, failures


def verify_m2_cases():
    if not os.path.exists(M2_FILE):
        return None, ["M2 reference cases missing: %s" % M2_FILE]
    with open(M2_FILE, encoding="utf-8") as fh:
        payload = json.load(fh)
    problems = payload.get("problems", [])
    meta = payload.get("meta", {})
    failures = []

    if payload.get("schema") != M2_SCHEMA:
        failures.append("M2 schema %r != %r" % (payload.get("schema"), M2_SCHEMA))
    counts = {}
    for problem in problems:
        counts[problem.get("category")] = counts.get(problem.get("category"), 0) + 1
    if len(problems) != meta.get("total"):
        failures.append("M2 total %d != %s" % (len(problems), meta.get("total")))
    if counts != meta.get("categories"):
        failures.append("M2 categories %s != %s" % (counts, meta.get("categories")))
    identifiers = [problem.get("id") for problem in problems]
    if len(identifiers) != len(set(identifiers)):
        failures.append("M2 duplicate ids")

    for problem in problems:
        check_m2_problem(problem, failures)

    mutations = m2_mutations(problems)
    for mutation in mutations:
        if not mutation["rejected"]:
            failures.append("M2 mutation %s was not rejected" % mutation["name"])

    canonical = json.dumps(problems, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    digest = hashlib.sha256(canonical.encode("utf-8")).hexdigest()
    report = {
        "schema": "papercalc.m2-verification/1",
        "checked": len(problems),
        "categories": counts,
        "failures": failures,
        "mutations": mutations,
        "cases_sha256": digest,
    }
    with open(M2_REPORT, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(report, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    return report, failures


def main():
    cas_report, cas_failures = verify_cas_bank()
    m2_report, m2_failures = verify_m2_cases()
    failures = cas_failures + m2_failures

    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    if failures:
        print("FAIL: %d problem(s)" % len(failures))
        for message in failures[:40]:
            print("  " + message)
        return 1
    print("OK: 300/300 verified; %s" % json.dumps(cas_report["categories"], sort_keys=True))
    rejected = sum(1 for mutation in m2_report["mutations"] if mutation["rejected"])
    print(
        "OK: %d/%d M2 reference cases verified; %s; mutations %d/%d rejected"
        % (
            m2_report["checked"],
            m2_report["checked"],
            json.dumps(m2_report["categories"], sort_keys=True),
            rejected,
            len(m2_report["mutations"]),
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
