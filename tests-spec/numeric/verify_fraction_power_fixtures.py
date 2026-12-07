#!/usr/bin/env python3
"""Check exact rational integer-power fixtures with Python Fraction."""
from fractions import Fraction
import json
import math
from pathlib import Path

cases = []
for n in [21, 30, 50]:
    for denominator in [2, 3, 7]:
        for sign in [-1, 1]:
            for exponent in range(-5, 6):
                value = Fraction(sign * (math.factorial(n) + 1), denominator) ** exponent
                negative = ',N' if sign < 0 else ''
                exp_sign = ',N' if exponent < 0 else ''
                program = f'#{n},F,#1,+{negative},#{denominator},/,#{abs(exponent)}{exp_sign},P'
                cases.append({'program': program, 'expected': str(value)})
fixture = Path(__file__).resolve().parents[2] / 'Tests/MathSolverCoreTests/Fixtures/fraction-powers.json'
encoded = json.dumps(cases, separators=(',', ':'))
if __name__ == '__main__':
    if not fixture.exists() or fixture.read_text() != encoded:
        raise SystemExit('fraction power fixtures do not match Python Fraction')
    print(f'{len(cases)} fraction power fixtures verified with Python Fraction')
