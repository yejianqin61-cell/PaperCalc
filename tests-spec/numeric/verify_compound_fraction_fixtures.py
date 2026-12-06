#!/usr/bin/env python3
"""Regenerate reference results independently with Python Fraction."""
from fractions import Fraction
import json
import math
from pathlib import Path

cases = []
for n in [21, 25, 30, 50, 100]:
    for d in [2, 3, 7, 11, 17]:
        for c in [-5, -1, 1, 5]:
            for e in [2, 3, 7]:
                for op in ['+', '-', '*', '/']:
                    left, right = Fraction(math.factorial(n) + 1, d), Fraction(c, e)
                    value = {'+': lambda: left + right, '-': lambda: left - right,
                             '*': lambda: left * right, '/': lambda: left / right}[op]()
                    operand = f'#{abs(c)}' + (',N' if c < 0 else '')
                    cases.append({'program': f'#{n},F,#1,+,#{d},/,{operand},#{e},/,{op}', 'expected': str(value)})
fixture = Path(__file__).resolve().parents[2] / 'Tests/MathSolverCoreTests/Fixtures/compound-fractions.json'
if fixture.read_text() != json.dumps(cases, separators=(',', ':')):
    raise SystemExit('compound fraction fixtures do not match Python Fraction')
print(f'{len(cases)} compound fraction fixtures verified with Python Fraction')
