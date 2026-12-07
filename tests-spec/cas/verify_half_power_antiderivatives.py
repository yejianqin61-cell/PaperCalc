#!/usr/bin/env python3
"""Verify supported positive half-integer powers on the nonnegative real domain."""
import argparse
import json
import subprocess

import sympy

parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True, help='Compiled PolynomialAntiderivativeBankRunner executable')
args = parser.parse_args()
x = sympy.Symbol('x', positive=True)
requests = [{'id': str(n), 'kind': 'halfPower', 'value': n} for n in range(1, 16, 2)]
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != {row['id'] for row in requests}:
    raise SystemExit('Runner response identifiers do not match selected powers')
for row in responses:
    numerator = int(row['id'])
    result = row.get('result')
    if not isinstance(result, str) or not result.endswith(' + C'):
        raise SystemExit(f"power {numerator}/2: missing result or integration constant")
    primitive = sympy.sympify(result[:-4].replace('×', '*').replace('^', '**'), locals={'x': x})
    derivative = sympy.diff(primitive, x)
    reference = x ** sympy.Rational(numerator, 2)
    if sympy.simplify(derivative - reference) != 0:
        raise SystemExit(f"power {numerator}/2: derivative mismatch")
    if primitive.subs(x, 0) != 0:
        raise SystemExit(f"power {numerator}/2: unexpected endpoint value")
    for point in [sympy.Rational(1, 4), 1, 4, 9]:
        if sympy.simplify(derivative.subs(x, point) - reference.subs(x, point)) != 0:
            raise SystemExit(f"power {numerator}/2: mismatch at {point}")
print('Half-power antiderivatives: 8 powers verified symbolically, at zero, and at positive points')
