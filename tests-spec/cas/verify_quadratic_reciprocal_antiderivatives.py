#!/usr/bin/env python3
"""Verify reciprocal positive quadratics using radian arctangents."""
import argparse
import json
import subprocess

import sympy

parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True, help='Compiled PolynomialAntiderivativeBankRunner executable')
args = parser.parse_args()
x = sympy.Symbol('x', real=True)
requests = [{'id': str(root), 'kind': 'quadraticReciprocal', 'value': root} for root in range(1, 10)]
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != {row['id'] for row in requests}:
    raise SystemExit('Runner response identifiers do not match selected roots')
for row in responses:
    root = int(row['id'])
    result = row.get('result')
    if not isinstance(result, str) or not result.endswith(' + C'):
        raise SystemExit(f"root {root}: missing result or integration constant")
    primitive = sympy.sympify(result[:-4].replace('×', '*').replace('^', '**'), locals={'x': x})
    derivative = sympy.diff(primitive, x)
    reference = 1 / (x**2 + root**2)
    if sympy.simplify(derivative - reference) != 0:
        raise SystemExit(f"root {root}: derivative mismatch")
    for point in [-3, -1, 0, 1, 3]:
        if sympy.simplify(derivative.subs(x, point) - reference.subs(x, point)) != 0:
            raise SystemExit(f"root {root}: mismatch at {point}")
print('Positive quadratic reciprocals: 9 roots verified symbolically and at real sample points')
