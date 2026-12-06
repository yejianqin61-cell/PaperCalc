#!/usr/bin/env python3
"""Generate scaled Pythagorean vector references using independent fractions."""
import json
from fractions import Fraction
from pathlib import Path

cases = []
for a, b, hypotenuse in [(3, 4, 5), (5, 12, 13), (8, 15, 17), (7, 24, 25)]:
    assert a * a + b * b == hypotenuse * hypotenuse
    for numerator in [1_000_000_000, 1_000_000_001, 1_234_567_891, 3_000_000_000]:
        for denominator in [1, 7, 21, 35]:
            scale = Fraction(numerator, denominator)
            for sign in [-1, 1]:
                x, y, norm = sign * a * scale, b * scale, hypotenuse * scale
                assert x * x + y * y == norm * norm
                cases.append({"components": [str(x), str(y)], "norm": str(norm)})

Path(__file__).with_name("vector-norm-reference.json").write_text(
    json.dumps({"schema": "papercalc.vector-norm-reference/1", "cases": cases}, indent=2) + "\n",
    encoding="utf-8",
)
