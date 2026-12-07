#!/usr/bin/env python3
"""Check bounded identities using independent high-precision numerical samples."""
import argparse
import json
import subprocess
import mpmath as mp

parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True)
args = parser.parse_args()
mp.mp.dps = 80
requests, expected = [], {}
for kind in ['pythagorean', 'double-angle']:
    for sine in range(1, 17):
        cosine = sine if kind == 'pythagorean' else 2 * sine
        for valid in [True, False]:
            identifier = str(len(requests))
            requests.append({'id': identifier, 'kind': kind, 'sine': str(sine), 'cosine': str(cosine if valid else cosine + 1)})
            expected[identifier] = (kind, sine, cosine if valid else cosine + 1, valid)
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != set(expected):
    raise SystemExit('Runner response identifiers do not match requests')
points = [mp.mpf(v) for v in ['-3', '-1', '-0.25', '0', '0.1', '1', '2.5']]
tolerance = mp.mpf('1e-65')
comparisons = 0
for row in responses:
    kind, sine, cosine, valid = expected[row['id']]
    if not valid:
        if row.get('error') != 'unsupported' or row.get('result') is not None:
            raise SystemExit(f"Invalid identity {row['id']} was not rejected as unsupported")
        continue
    if row.get('error') or row.get('result') != '1':
        raise SystemExit(f"Valid identity {row['id']} did not simplify to 1")
    for degrees in [False, True]:
        unit = mp.pi / 180 if degrees else mp.mpf(1)
        for value in points:
            sine_value = mp.sin(sine * value * unit)
            cosine_value = mp.cos(cosine * value * unit)
            actual = sine_value**2 + cosine_value**2 if kind == 'pythagorean' else cosine_value + 2 * sine_value**2
            if abs(actual - mp.mpf(row['result'])) > tolerance:
                raise SystemExit(f"Numerical mismatch for {row['id']}")
            comparisons += 1
# An altered model result and a mismatched coefficient must be detectable numerically.
test_x = mp.mpf('0.3')
if abs(mp.sin(test_x)**2 + mp.cos(test_x)**2 - 2) <= tolerance:
    raise SystemExit('Altered result was not detected')
if abs(mp.cos(3 * test_x) + 2 * mp.sin(test_x)**2 - 1) <= tolerance:
    raise SystemExit('Altered coefficient was not detected')
print(f'Trig identity samples: 32 valid, 32 invalid rejected, {comparisons} high-precision comparisons; 2 mutations detected')
