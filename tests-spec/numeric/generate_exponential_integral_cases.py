#!/usr/bin/env python3
"""Generate high-precision linear-exponential integral references."""
import argparse
import json
from pathlib import Path
import mpmath as mp

parser = argparse.ArgumentParser()
parser.add_argument('--check', type=Path)
args = parser.parse_args()
mp.mp.dps = 70
cases = []
for coefficient in ('-3', '-1', '0', '1/2', '1', '3'):
    parts = coefficient.split('/')
    slope = mp.mpf(parts[0]) / (mp.mpf(parts[1]) if len(parts) == 2 else 1)
    for offset in ('-2', '0', '1'):
        for lower, upper in (('0', '1'), ('-1', '2'), ('2', '-1'), ('-2', '-1')):
            shift, a, b = mp.mpf(offset), mp.mpf(lower), mp.mpf(upper)
            expected = (mp.exp(slope*b + shift) - mp.exp(slope*a + shift)) / slope if slope else (b-a)*mp.exp(shift)
            quadrature = mp.quad(lambda x: mp.exp(slope*x + shift), [a, b])
            if abs(expected-quadrature) > mp.mpf('1e-60') * max(1, abs(expected)):
                raise SystemExit('reference methods disagree')
            cases.append({'coefficient': coefficient, 'offset': offset, 'lower': lower, 'upper': upper,
                          'expected': mp.nstr(expected, 50)})
result = {'schema': 'papercalc.exponential-integral-reference/1', 'cases': cases}
if args.check:
    if json.loads(args.check.read_text()) != result: raise SystemExit('exponential integral reference is stale')
    print(f'Exponential integral references: {len(cases)} cases verified')
else:
    print(json.dumps(result, indent=2))
