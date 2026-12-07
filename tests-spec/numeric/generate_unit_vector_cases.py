#!/usr/bin/env python3
"""Derive exact unit-vector coordinates from independently checked norms."""
import argparse
import hashlib
import json
from fractions import Fraction
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument('--check', type=Path)
args = parser.parse_args()
source = Path(__file__).with_name('vector-norm-reference.json').read_bytes()
reference = json.loads(source)
if reference['schema'] != 'papercalc.vector-norm-reference/1' or len(reference['cases']) != 128:
    raise SystemExit('unexpected vector norm reference')
cases = []
for row in reference['cases']:
    components = list(map(Fraction, row['components']))
    length = Fraction(row['norm'])
    if length <= 0 or sum(value * value for value in components) != length * length:
        raise SystemExit('invalid norm reference')
    cases.append({'components': row['components'], 'normalized': [str(value / length) for value in components]})
result = {'schema': 'papercalc.unit-vector-reference/1', 'source_sha256': hashlib.sha256(source).hexdigest(), 'cases': cases}
if args.check:
    if json.loads(args.check.read_text()) != result: raise SystemExit('unit vector reference is stale')
    print(f'Unit vector references: {len(cases)} cases verified')
else:
    print(json.dumps(result, indent=2))
