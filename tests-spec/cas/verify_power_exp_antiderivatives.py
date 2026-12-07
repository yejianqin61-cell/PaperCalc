#!/usr/bin/env python3
"""Verify bounded polynomial-times-exponential antiderivatives over the reals."""
import argparse
import json
import subprocess

import sympy

parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True, help='Compiled PolynomialAntiderivativeBankRunner executable')
args = parser.parse_args()
x = sympy.Symbol('x', real=True)
requests = [{'id': f'{degree}:{coefficient}', 'kind': 'powerTimesExp', 'value': degree * 100 + coefficient + 10}
            for degree in range(1, 4) for coefficient in list(range(-5, 0)) + list(range(1, 6))]
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != {row['id'] for row in requests}:
    raise SystemExit('Runner response identifiers do not match selected forms')
for row in responses:
    degree, coefficient = map(int, row['id'].split(':'))
    result = row.get('result')
    if not isinstance(result, str) or not result.endswith(' + C'):
        raise SystemExit(f"{row['id']}: missing result or integration constant")
    primitive = sympy.sympify(result[:-4].replace('×', '*').replace('^', '**'), locals={'x': x, 'e': sympy.E})
    derivative = sympy.diff(primitive, x)
    reference = x**degree * sympy.exp(coefficient * x)
    if sympy.simplify(derivative - reference) != 0:
        raise SystemExit(f"{row['id']}: derivative mismatch")
    for point in [-2, 0, 3]:
        if sympy.simplify(derivative.subs(x, point) - reference.subs(x, point)) != 0:
            raise SystemExit(f"{row['id']}: mismatch at {point}")
print('Power-times-exponential antiderivatives: 30 forms verified symbolically and at real sample points')
