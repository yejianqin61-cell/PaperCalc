#!/usr/bin/env python3
"""Check selected real radical identities and domains on independent samples."""
import argparse
import hashlib
import json
import subprocess
from pathlib import Path
import mpmath as mp

HERE = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True)
parser.add_argument('--output')
args = parser.parse_args()
source = (HERE / 'cas_cases.json').read_bytes()
cases = [row for row in json.loads(source)['problems'] if row['category'] == 'simplify']
if len(cases) != 80: raise SystemExit('Expected 80 simplification cases')
selected = {
    'CAS-SIM-063': ('sqrt(x^2)', 'Abs(x)', '|x|'),
    'CAS-SIM-064': ('(sqrt(x))^2', 'x', 'x；x ≥ 0'),
    'CAS-SIM-066': ('sqrt(16*x^4)', '4*x**2', '4×x^2'),
    'CAS-SIM-067': ('abs(x)^2', 'x**2', 'x^2'),
    'CAS-SIM-068': ('abs(-x)', 'Abs(x)', '|x|'),
    'CAS-SIM-069': ('abs(x^2)', 'x**2', 'x^2'),
    'CAS-SIM-079': ('sqrt(4*x^2)', '2*Abs(x)', '2×|x|'),
}
requests = []
for case in cases:
    if case['id'] not in selected: continue
    text, expected, _ = selected[case['id']]
    if case['input'] != text or case['expected'] != expected: raise SystemExit(f"Unexpected bank case {case['id']}")
    requests.append({'id': case['id']})
if len(requests) != len(selected) or {row['id'] for row in requests} != set(selected):
    raise SystemExit('Expected seven distinct radical cases')
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != set(selected):
    raise SystemExit('Runner response identifiers do not match selected cases')
mp.mp.dps = 80
points = [mp.mpf(value) for value in ['-3', '-1', '0', '0.5', '1', '2']]
tolerance = mp.mpf('1e-65')
def check(row):
    identifier = row['id']
    if row.get('error') or row.get('result') != selected[identifier][2]: return 'result or domain condition mismatch'
    for x in points:
        if identifier == 'CAS-SIM-064':
            if x < 0: continue
            original, reduced = mp.sqrt(x)**2, x
        elif identifier == 'CAS-SIM-063': original, reduced = mp.sqrt(x*x), abs(x)
        elif identifier == 'CAS-SIM-066': original, reduced = mp.sqrt(16*x**4), 4*x*x
        elif identifier == 'CAS-SIM-067': original, reduced = abs(x)**2, x*x
        elif identifier == 'CAS-SIM-068': original, reduced = abs(-x), abs(x)
        elif identifier == 'CAS-SIM-069': original, reduced = abs(x*x), x*x
        else: original, reduced = mp.sqrt(4*x*x), 2*abs(x)
        if abs(original - reduced) > tolerance: return 'numerical mismatch'
    return None
by_id = {row['id']: row for row in responses}
results = []
for case in cases:
    if case['id'] not in by_id:
        results.append({'id': case['id'], 'outcome': 'skipped', 'reason': 'outside bounded radical subset'})
        continue
    row = by_id[case['id']]
    failure = check(row)
    results.append({'id': case['id'], 'outcome': 'failed' if failure else 'passed', 'reason': failure, 'actual': row.get('result')})
counts = {key: sum(row['outcome'] == key for row in results) for key in ('passed', 'failed', 'skipped')}
report = {'schema': 'papercalc.radical-identity-bank/1', 'cases_sha256': hashlib.sha256(source).hexdigest(),
          'mpmath_version': mp.__version__, 'total': len(results), **counts, 'results': results}
if args.output: Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"Radical identities: {counts['passed']} passed, {counts['failed']} failed, {counts['skipped']} skipped")
for row in results:
    if row['outcome'] == 'failed': print(f"{row['id']}: {row['reason']}")
raise SystemExit(1 if counts['failed'] else 0)
