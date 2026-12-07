#!/usr/bin/env python3
"""Generate independent exact linear-equation references using Fraction."""
import json
from fractions import Fraction
from pathlib import Path


def format_fraction(value):
    return str(value.numerator) if value.denominator == 1 else f"{value.numerator}/{value.denominator}"


cases = []
for i in range(200):
    a = (i * 17 % 19) - 9
    d = a if i % 4 == 0 else (i * 7 + 3) % 19 - 9
    b = (i * 11 % 19) - 9
    c = b if i % 8 == 0 else (i * 13 + 1) % 19 - 9
    if a == d:
        result = "all" if b == c else "none"
    else:
        solution = Fraction(c - b, a - d)
        assert a * solution + b == d * solution + c
        result = format_fraction(solution)
    cases.append({"a": a, "b": b, "d": d, "c": c, "expected": result})

Path(__file__).with_name("linear-equation-reference.json").write_text(
    json.dumps({"schema": "papercalc.linear-equation-reference/1", "cases": cases}, indent=2) + "\n"
)
