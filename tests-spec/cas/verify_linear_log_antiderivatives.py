#!/usr/bin/env python3
"""Verify natural-log and power-times-log antiderivatives on the positive real domain."""
import argparse
import json
import subprocess

import sympy

parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True, help='Compiled PolynomialAntiderivativeBankRunner executable')
args = parser.parse_args()
x = sympy.Symbol('x', positive=True)
requests = ([{'id': f'log-{coefficient}', 'kind': 'naturalLog', 'value': coefficient} for coefficient in range(1, 10)] +
            [{'id': f'power-{degree}-{coefficient}', 'kind': 'powerTimesLog', 'value': degree * 100 + coefficient}
             for degree in range(1, 10) for coefficient in range(1, 10)])
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != {row['id'] for row in requests}:
    raise SystemExit('Runner response identifiers do not match selected coefficients')
for row in responses:
    parts = row['id'].split('-')
    degree = 0 if parts[0] == 'log' else int(parts[1])
    coefficient = int(parts[-1])
    result = row.get('result')
    if not isinstance(result, str) or not result.endswith(' + C'):
        raise SystemExit(f"coefficient {coefficient}: missing result or integration constant")
    primitive = sympy.sympify(result[:-4].replace('×', '*').replace('^', '**'), locals={'x': x})
    derivative = sympy.diff(primitive, x)
    reference = x**degree * sympy.log(coefficient * x)
    if sympy.simplify(derivative - reference) != 0:
        raise SystemExit(f"coefficient {coefficient}: derivative mismatch")
    for point in [sympy.Rational(1, 4), 1, 3]:
        if sympy.simplify(derivative.subs(x, point) - reference.subs(x, point)) != 0:
            raise SystemExit(f"coefficient {coefficient}: mismatch at {point}")
print('Natural-log antiderivatives: 90 forms verified symbolically and at positive real points')
