#!/usr/bin/env python3
"""Verify integer-valued ratio operation examples using Python integers."""
from fractions import Fraction
import json
import math
from pathlib import Path

cases = []
for n in range(0, 11):
    for k in [2, 3, 5]:
        integer = f'#{n * k},#{k},/'
        results = [('F', math.factorial(n)), ('K', math.comb(n, n // 2)),
                   ('Q', math.perm(n, n // 2))]
        for op, value in results:
            second = f',#{(n // 2) * k},#{k},/' if op != 'F' else ''
            cases.append({'program': f'#1,#2,/,{integer}{second},{op},+', 'expected': str(Fraction(value) + Fraction(1, 2))})
        for modulus in [1, 2, 3, 7]:
            cases.append({'program': f'#1,#2,/,{integer},#{modulus * k},#{k},/,M,+', 'expected': str(Fraction(n % modulus) + Fraction(1, 2))})
        cases.append({'program': f'#1,#2,/,{integer},P', 'expected': str(Fraction(1, 2) ** n)})
fixture = Path(__file__).resolve().parents[2] / 'Tests/MathSolverCoreTests/Fixtures/integer-ratio-ops.json'
encoded = json.dumps(cases, separators=(',', ':'))
if __name__ == '__main__':
    if not fixture.exists() or fixture.read_text() != encoded:
        raise SystemExit('integer ratio operation fixtures do not match Python references')
    print(f'{len(cases)} integer-valued ratio fixtures verified with Python')
