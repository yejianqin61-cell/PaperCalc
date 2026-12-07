#!/usr/bin/env python3
"""Generate exact paired-statistics references using Python Fraction."""
import argparse
import json
import math
import random
from fractions import Fraction
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument('--check', type=Path)
args = parser.parse_args()
rng = random.Random(20261207)
cases = []
for index in range(48):
    count = 2 + index % 6
    x = [Fraction(rng.randint(-8, 8), rng.randint(1, 4)) for _ in range(count)]
    y = [Fraction(rng.randint(-8, 8), rng.randint(1, 4)) for _ in range(count)]
    if index % 16 == 0: x = [x[0]] * count
    if index % 16 == 1: y = [y[0]] * count
    mx, my = sum(x) / count, sum(y) / count
    xx = sum((a-mx)**2 for a in x)
    yy = sum((b-my)**2 for b in y)
    xy = sum((a-mx)*(b-my) for a, b in zip(x, y))
    slope = xy/xx if xx else None
    intercept = my - slope*mx if slope is not None else None
    determination = xy*xy/(xx*yy) if xx and yy else None
    correlation = None
    correlation_is_rational = determination is None
    if determination is not None:
        a, b = math.isqrt(determination.numerator), math.isqrt(determination.denominator)
        if a*a == determination.numerator and b*b == determination.denominator:
            correlation = Fraction(-a if xy < 0 else a, b)
            correlation_is_rational = True
    stringify = lambda v: None if v is None else str(v)
    cases.append({'x': list(map(str, x)), 'y': list(map(str, y)), 'mean_x': str(mx), 'mean_y': str(my),
                  'population_covariance': str(xy/count), 'sample_covariance': str(xy/(count-1)),
                  'slope': stringify(slope), 'intercept': stringify(intercept),
                  'determination': stringify(determination), 'correlation': stringify(correlation),
                  'correlation_is_rational': correlation_is_rational})
result = {'schema': 'papercalc.paired-statistics-reference/1', 'cases': cases}
if args.check:
    if json.loads(args.check.read_text()) != result: raise SystemExit('paired statistics fixture is stale')
    print(f'Paired statistics reference: {len(cases)} cases verified')
else:
    print(json.dumps(result, indent=2))
