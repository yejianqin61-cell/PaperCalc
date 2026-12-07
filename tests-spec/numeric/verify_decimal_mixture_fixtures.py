#!/usr/bin/env python3
"""Generate exact decimal mixture references independently with Fraction."""
from fractions import Fraction
import json
import math
from pathlib import Path

cases = []
for n in [21, 25, 30, 50, 100]:
    for decimal in ['0.1', '0.125', '1.25', '3.141592653589793238462643383279', '0.' + '0' * 100 + '1']:
        integer, fraction = decimal.split('.')
        fraction = fraction.rstrip('0')
        numerator, denominator = integer + fraction, '1' + '0' * len(fraction)
        for sign in [-1, 1]:
            for operation in ['+', '-', '*', '/']:
                left, right = Fraction(math.factorial(n)), sign * Fraction(decimal)
                expected = {'+': lambda: left + right, '-': lambda: left - right,
                            '*': lambda: left * right, '/': lambda: left / right}[operation]()
                sign_op = ',N' if sign < 0 else ''
                cases.append({'program': f'#{n},F,#{numerator},#{denominator},/{sign_op},{operation}', 'expected': str(expected)})
fixture = Path(__file__).resolve().parents[2] / 'Tests/MathSolverCoreTests/Fixtures/decimal-mixtures.json'
encoded = json.dumps(cases, separators=(',', ':'))
if __name__ == '__main__':
    if not fixture.exists() or fixture.read_text() != encoded:
        raise SystemExit('decimal mixture fixtures do not match Python Fraction')
    print(f'{len(cases)} decimal mixture fixtures verified with Python Fraction')
