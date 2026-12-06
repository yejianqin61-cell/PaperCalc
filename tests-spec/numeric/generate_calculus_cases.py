#!/usr/bin/env python3
"""Generate deterministic reference answers using Python's exact Fraction arithmetic."""
import json
from fractions import Fraction
from pathlib import Path


def fmt(value):
    return str(value.numerator) if value.denominator == 1 else f"{value.numerator}/{value.denominator}"


cases = []
for i in range(100):
    a, b, c = i % 7 - 3, (i // 7) % 7 - 3, (i // 13) % 7 - 3
    lower, upper = i % 5 - 2, (i // 5) % 7 - 3
    exact = Fraction(a, 3) * (upper**3 - lower**3) + Fraction(b, 2) * (upper**2 - lower**2) + c * (upper - lower)
    cases.append(dict(kind="integral", a=a, b=b, c=c, lower=lower, upper=upper, expected=fmt(exact)))

for i in range(100):
    lower, upper = i % 6 + 1, (i // 6) % 9 + 1
    a, b = i % 5 - 2, (i // 5) % 5 - 2
    kind = "sum_reciprocal" if i % 2 else "sum_linear"
    exact = sum((Fraction(a * k + b) if kind == "sum_linear" else Fraction(1, k) for k in range(lower, upper + 1)), Fraction())
    cases.append(dict(kind=kind, a=a, b=b, lower=lower, upper=upper, expected=fmt(exact)))

output = Path(__file__).with_name("calculus-reference.json")
output.write_text(json.dumps({"schema": "papercalc.calculus-reference/1", "cases": cases}, indent=2, ensure_ascii=False) + "\n")
