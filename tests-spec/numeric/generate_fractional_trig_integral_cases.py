#!/usr/bin/env python3
"""Create reproducible fractional-frequency references with two mpmath methods."""
import argparse
import json
from pathlib import Path
import mpmath as mp

parser = argparse.ArgumentParser()
parser.add_argument('--check', type=Path, help='compare generated cases with this fixture')
args = parser.parse_args()
mp.mp.dps = 70
cases = []
for name in ('sin', 'cos'):
    for degrees in (False, True):
        for numerator in (-3, 2):
            for denominator in (2, 3, 5, 8, 16):
                for phase_numerator in (-1, 1):
                    unit = mp.pi / 180 if degrees else mp.mpf(1)
                    slope = mp.mpf(numerator) / denominator * unit
                    phase = mp.mpf(phase_numerator) / 2 * unit
                    a, b = mp.mpf(-2), mp.mpf(3)
                    if name == 'sin':
                        answer = (mp.cos(slope*a + phase) - mp.cos(slope*b + phase)) / slope
                        function = mp.sin
                    else:
                        answer = (mp.sin(slope*b + phase) - mp.sin(slope*a + phase)) / slope
                        function = mp.cos
                    quadrature = mp.quad(lambda x: function(slope*x + phase), [a, b])
                    if abs(answer - quadrature) > mp.mpf('1e-60'):
                        raise SystemExit('reference methods disagree')
                    cases.append({'name': name, 'degrees': degrees, 'numerator': numerator,
                                  'denominator': denominator, 'phase_numerator': phase_numerator,
                                  'lower': '-2', 'upper': '3', 'expected': mp.nstr(answer, 50)})
result = {'schema': 'papercalc.fractional-trig-integral-reference/1', 'cases': cases}
if args.check:
    if json.loads(args.check.read_text()) != result:
        raise SystemExit('fractional trigonometric integral fixture is stale')
    print(f'Fractional trigonometric integral reference: {len(cases)} cases verified')
else:
    print(json.dumps(result, indent=2))
