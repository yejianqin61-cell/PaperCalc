#!/usr/bin/env python3
"""Generate exact first-success geometric references using Fraction."""
import argparse
import json
from fractions import Fraction
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument('--check', type=Path)
args = parser.parse_args()
cases = []
for probability in map(Fraction, ('1/2', '1/3', '1/4', '1/5', '3/4', '1')):
    for trial in (1, 2, 3, 5, 8, 12):
        failure = 1 - probability
        term = probability
        cumulative = Fraction(0)
        before = Fraction(0)
        for _ in range(trial):
            before = cumulative
            cumulative += term
            point = term
            term *= failure
        cases.append({'probability': str(probability), 'trials': trial, 'point': str(point),
                      'cumulative': str(cumulative), 'at_least': str(1 - before),
                      'mean': str(1 / probability), 'variance': str(failure / probability**2)})
result = {'schema': 'papercalc.geometric-reference/1', 'cases': cases}
if args.check:
    if json.loads(args.check.read_text()) != result: raise SystemExit('geometric reference is stale')
    print(f'Geometric reference: {len(cases)} cases verified')
else:
    print(json.dumps(result, indent=2))
