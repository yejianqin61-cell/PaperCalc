#!/usr/bin/env python3
"""Generate exact tenths-equation references using Fraction."""
import json
from fractions import Fraction
from pathlib import Path

cases = []
for i in range(250):
    a = 0 if i >= 200 else (i * 17 % 21) - 10
    d = a if i < 200 and i % 5 == 0 else (i * 7 + 3) % 21 - 10
    b = (i * 11 % 19) - 9
    c = b if a == d and i % 2 == 0 else (i * 13 + 1) % 19 - 9
    if a == d:
        expected = "all" if b == c else "none"
    else:
        solution = Fraction(c - b, a - d)
        assert Fraction(a, 10) * solution + Fraction(b, 10) == Fraction(d, 10) * solution + Fraction(c, 10)
        expected = str(solution.numerator) if solution.denominator == 1 else f"{solution.numerator}/{solution.denominator}"
    cases.append({"a": a, "b": b, "d": d, "c": c, "scalar_left": i >= 200, "expected": expected})

Path(__file__).with_name("decimal-equation-reference.json").write_text(
    json.dumps({"schema": "papercalc.decimal-equation-reference/1", "cases": cases}, indent=2) + "\n"
)
