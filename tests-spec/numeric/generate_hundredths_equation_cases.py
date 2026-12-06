#!/usr/bin/env python3
"""Generate reproducible exact hundredths-equation references independently."""
import json
import random
from fractions import Fraction
from pathlib import Path

def generate(seed, limit, filename):
    randomizer = random.Random(seed)
    cases = []
    for i in range(500):
        a = 0 if i >= 400 else randomizer.randint(-limit, limit)
        d = a if i % 4 == 0 else randomizer.randint(-limit, limit)
        b = randomizer.randint(-limit, limit)
        c = b if a == d and i % 8 == 0 else randomizer.randint(-limit, limit)
        if a == d:
            expected = "all" if b == c else "none"
        else:
            solution = Fraction(c - b, a - d)
            assert Fraction(a, 100) * solution + Fraction(b, 100) == Fraction(d, 100) * solution + Fraction(c, 100)
            expected = str(solution)
        cases.append({"a": a, "b": b, "d": d, "c": c, "scalar_left": i >= 400, "expected": expected})

    Path(__file__).with_name(filename).write_text(
        json.dumps({"schema": "papercalc.hundredths-equation-reference/1", "cases": cases}, indent=2) + "\n"
    )

generate(4701, 999, "hundredths-equation-reference.json")
generate(5301, 9999, "wide-hundredths-equation-reference.json")
generate(10501, 999999, "four-digit-hundredths-equation-reference.json")
