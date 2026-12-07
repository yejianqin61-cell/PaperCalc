#!/usr/bin/env python3
"""Generate exact quadratic references from rational roots or negative discriminants."""
import json
import random
from fractions import Fraction
from pathlib import Path

rng = random.Random(12101)
cases = []
for index in range(300):
    sign = -1 if index % 2 else 1
    if index < 250:
        first = Fraction(rng.randint(-9, 9), rng.randint(1, 6))
        second = first if index >= 200 else Fraction(rng.randint(-9, 9), rng.randint(1, 6))
        while index < 200 and second == first:
            second = Fraction(rng.randint(-9, 9), rng.randint(1, 6))
        a = sign * first.denominator * second.denominator
        b = -sign * (first.numerator * second.denominator + second.numerator * first.denominator)
        c = sign * first.numerator * second.numerator
        roots = sorted({first, second})
        assert all(a * root * root + b * root + c == 0 for root in roots)
        expected = [str(root) for root in roots]
    else:
        a, b, c = sign * rng.randint(1, 9), 0, sign * rng.randint(1, 9)
        assert b * b - 4 * a * c < 0
        expected = []
    cases.append({"a": a, "b": b, "c": c, "roots": expected})
Path(__file__).with_name("quadratic-rational-reference.json").write_text(
    json.dumps({"schema": "papercalc.quadratic-rational-reference/1", "cases": cases}, indent=2) + "\n"
)
