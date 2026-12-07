#!/usr/bin/env python3
"""Verify bounded reciprocal-power antiderivatives on the nonzero real domain."""
import argparse
import json
import subprocess

import sympy

parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True, help='Compiled PolynomialAntiderivativeBankRunner executable')
args = parser.parse_args()
x = sympy.Symbol('x', real=True, nonzero=True)
requests = [{'id': str(power), 'kind': 'reciprocalPower', 'value': power} for power in range(1, 17)]
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != {row['id'] for row in requests}:
    raise SystemExit('Runner response identifiers do not match selected powers')
for row in responses:
    power = int(row['id'])
    result = row.get('result')
    if not isinstance(result, str) or not result.endswith(' + C'):
        raise SystemExit(f"power {power}: missing result or integration constant")
    primitive = sympy.sympify(result[:-4].replace('ln(|x|)', 'log(Abs(x))').replace('×', '*').replace('^', '**'), locals={'x': x})
    derivative = sympy.diff(primitive, x)
    if sympy.simplify(derivative - 1 / x**power) != 0:
        raise SystemExit(f"power {power}: derivative mismatch")
    for point in [-3, -1, 1, 3]:
        if sympy.simplify(derivative.subs(x, point) - sympy.Rational(1, point**power)) != 0:
            raise SystemExit(f"power {power}: mismatch at {point}")
print('Reciprocal antiderivatives: 16 powers verified symbolically and at positive/negative points')
