#!/usr/bin/env python3
"""Build exact two-dimensional unit vector references with SymPy."""
import argparse
import json
from pathlib import Path
import sympy as sp

parser = argparse.ArgumentParser()
parser.add_argument('--check', type=Path)
args = parser.parse_args()
cases = []
for x in range(-3, 4):
    for y in range(-3, 4):
        if x == y == 0: continue
        for scale in (sp.Rational(1), sp.Rational(1, 2), sp.Rational(3, 7)):
            coordinates = [scale*x, scale*y]
            length = sp.sqrt(sum(value*value for value in coordinates))
            normalized = [sp.simplify(value/length) for value in coordinates]
            if sp.simplify(sum(value*value for value in normalized) - 1) != 0:
                raise SystemExit('invalid unit length')
            if sp.simplify(normalized[0]*y - normalized[1]*x) != 0:
                raise SystemExit('invalid direction')
            def formatted(value):
                coefficient, radical = value.as_coeff_Mul()
                if radical == 1: return str(coefficient)
                if coefficient == 1: return str(radical)
                if coefficient == -1: return '-' + str(radical)
                return str(coefficient) + '*' + str(radical)
            cases.append({'components': list(map(str, coordinates)), 'normalized': list(map(formatted, normalized))})
result = {'schema': 'papercalc.radical-unit-vector-reference/1', 'cases': cases}
if args.check:
    if json.loads(args.check.read_text()) != result: raise SystemExit('radical unit vector reference is stale')
    print(f'Radical unit vector references: {len(cases)} cases verified')
else:
    print(json.dumps(result, indent=2))
