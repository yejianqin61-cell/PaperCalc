#!/usr/bin/env python3
"""Verify x/(x²+c) and x³/(x²+c) for bounded positive integer c."""
import argparse
import json
import subprocess

import sympy

parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True, help='Compiled PolynomialAntiderivativeBankRunner executable')
args = parser.parse_args()
x = sympy.Symbol('x', real=True)
requests = [{'id': f'{kind}-{constant}', 'kind': kind, 'value': constant}
            for kind in ('quadraticLog', 'quadraticCubic') for constant in range(1, 82)]
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != {row['id'] for row in requests}:
    raise SystemExit('Runner response identifiers do not match selected constants')
for row in responses:
    kind, constant_text = row['id'].split('-')
    constant = int(constant_text)
    result = row.get('result')
    if not isinstance(result, str) or not result.endswith(' + C'):
        raise SystemExit(f"constant {constant}: missing result or integration constant")
    primitive = sympy.sympify(result[:-4].replace('×', '*').replace('^', '**'), locals={'x': x})
    derivative = sympy.diff(primitive, x)
    reference = (x if kind == 'quadraticLog' else x**3) / (x**2 + constant)
    if sympy.simplify(derivative - reference) != 0:
        raise SystemExit(f"constant {constant}: derivative mismatch")
    for point in [-2, 0, 2]:
        if sympy.simplify(derivative.subs(x, point) - reference.subs(x, point)) != 0:
            raise SystemExit(f"constant {constant}: mismatch at {point}")
print('Quadratic logarithmic antiderivatives: 162 forms verified symbolically and at real sample points')
