#!/usr/bin/env python3
"""Generate exact references for (a*x+b)/n=(d*x+c)/q."""
import json
import random
from fractions import Fraction
from pathlib import Path

rng = random.Random(11301)
cases = []
for index in range(240):
    a, b = rng.randint(-9, 9), rng.randint(-9, 9)
    n, q = rng.randint(1, 9), rng.randint(1, 9)
    if index % 4 == 0:
        q, d = n, a
        c = b if index % 8 == 0 else b + 1
    else:
        d, c = rng.randint(-9, 9), rng.randint(-9, 9)
        if a * q == d * n:
            d += 1
    coefficient = Fraction(a, n) - Fraction(d, q)
    constant = Fraction(c, q) - Fraction(b, n)
    if coefficient == 0:
        expected = "all" if constant == 0 else "none"
    else:
        root = constant / coefficient
        assert (a * root + b) / n == (d * root + c) / q
        expected = str(root)
    cases.append({"a": a, "b": b, "n": n, "d": d, "c": c, "q": q, "expected": expected})
Path(__file__).with_name("fraction-linear-equation-reference.json").write_text(
    json.dumps({"schema": "papercalc.fraction-linear-reference/1", "cases": cases}, indent=2) + "\n"
)
