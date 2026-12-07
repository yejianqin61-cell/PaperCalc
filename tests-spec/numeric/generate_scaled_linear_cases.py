#!/usr/bin/env python3
"""Generate exact references for m*(a*x+b)=d*x+c."""
import json
import random
from fractions import Fraction
from pathlib import Path

rng = random.Random(10901)
cases = []
for index in range(240):
    m = rng.choice([i for i in range(-9, 10) if i])
    a, b = rng.randint(-9, 9), rng.randint(-9, 9)
    coefficient = m * a
    if index % 4 == 0:
        d = coefficient
        c = m * b if index % 8 == 0 else m * b + 1
    else:
        d = rng.randint(-81, 81)
        if d == coefficient:
            d += 1
        c = rng.randint(-81, 81)
    if coefficient == d:
        expected = "all" if m * b == c else "none"
    else:
        root = Fraction(c - m * b, coefficient - d)
        assert m * (a * root + b) == d * root + c
        expected = str(root)
    cases.append({"m": m, "a": a, "b": b, "d": d, "c": c, "expected": expected})
Path(__file__).with_name("scaled-linear-equation-reference.json").write_text(
    json.dumps({"schema": "papercalc.scaled-linear-reference/1", "cases": cases}, indent=2) + "\n"
)
