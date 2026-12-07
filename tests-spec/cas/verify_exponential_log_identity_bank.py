#!/usr/bin/env python3
"""Check selected real exponential/log identities and their domains numerically."""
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
    'CAS-SIM-027': ('exp(ln(x^2))', 'x**2', 'exp-ln', 2),
    'CAS-SIM-028': ('exp(ln(x^3))', 'x**3', 'exp-ln', 3),
    'CAS-SIM-029': ('exp(ln(x^4))', 'x**4', 'exp-ln', 4),
    'CAS-SIM-030': ('exp(ln(x^5))', 'x**5', 'exp-ln', 5),
    'CAS-SIM-054': ('ln(x)+ln(1/x)', '0', 'ln-reciprocal', 0),
    'CAS-SIM-057': ('log(x^2)-2*log(x)', '0', 'ln-square-difference', 0),
    'CAS-SIM-058': ('exp(2*ln(x))', 'x**2', 'exp-double-ln', 0),
    'CAS-SIM-059': ('log(x)+log(x)', '2*log(x)', 'ln-duplicate', 0),
    'CAS-SIM-055': ('exp(ln(x))', 'x', 'exp-ln', 1),
    'CAS-SIM-056': ('ln(exp(x))', 'x', 'ln-exp', 0),
    'CAS-SIM-077': ('exp(x)*exp(-x)', '1', 'exp-product', 0),
    'CAS-SIM-078': ('ln(exp(x))+ln(exp(-x))', '0', 'ln-sum', 0),
}
requests = []
for case in cases:
    if case['id'] not in selected: continue
    text, expected, kind, degree = selected[case['id']]
    if case['input'] != text or case['expected'] != expected:
        raise SystemExit(f"Unexpected bank case {case['id']}")
    requests.append({'id': case['id'], 'kind': kind, 'degree': degree})
if len(requests) != len(selected) or {row['id'] for row in requests} != set(selected):
    raise SystemExit('Expected twelve distinct exponential/log cases')
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != set(selected):
    raise SystemExit('Runner response identifiers do not match selected cases')
mp.mp.dps = 80
points = [mp.mpf(value) for value in ['-3', '-1', '0', '0.5', '1', '2']]
tolerance = mp.mpf('1e-65')
def check(row):
    _, _, kind, degree = selected[row['id']]
    if row.get('error') or row.get('result') is None: return 'model did not return a result'
    if kind == 'exp-ln':
        expression = 'x' if degree == 1 else f'x^{degree}'
        expected_result = expression + ('；x ≠ 0' if degree % 2 == 0 else '；x > 0')
    else: expected_result = {'ln-exp': 'x', 'exp-product': '1', 'ln-sum': '0',
                             'ln-reciprocal': '0；x > 0', 'ln-square-difference': '0；x > 0',
                             'exp-double-ln': 'x^2；x > 0', 'ln-duplicate': '(2)×ln(x)；x > 0'}[kind]
    if row['result'] != expected_result: return 'result or domain condition mismatch'
    for value in points:
        if kind == 'exp-ln':
            allowed = value != 0 if degree % 2 == 0 else value > 0
            original_allowed = value**degree > 0
            if allowed != original_allowed: return 'domain mismatch'
            if not allowed: continue
            original, reduced = mp.exp(mp.log(value**degree)), value**degree
        elif kind in ('ln-reciprocal', 'ln-square-difference', 'exp-double-ln', 'ln-duplicate'):
            if value <= 0: continue
            if kind == 'ln-reciprocal': original, reduced = mp.log(value) + mp.log(1/value), mp.mpf(0)
            elif kind == 'ln-square-difference': original, reduced = mp.log(value**2) - 2*mp.log(value), mp.mpf(0)
            elif kind == 'exp-double-ln': original, reduced = mp.exp(2*mp.log(value)), value**2
            else: original, reduced = mp.log(value) + mp.log(value), 2*mp.log(value)
        elif kind == 'ln-exp': original, reduced = mp.log(mp.exp(value)), value
        elif kind == 'exp-product': original, reduced = mp.exp(value) * mp.exp(-value), mp.mpf(1)
        else: original, reduced = mp.log(mp.exp(value)) + mp.log(mp.exp(-value)), mp.mpf(0)
        if abs(original - reduced) > tolerance: return 'numerical mismatch'
    return None
by_id = {row['id']: row for row in responses}
results = []
for case in cases:
    if case['id'] not in by_id:
        results.append({'id': case['id'], 'outcome': 'skipped', 'reason': 'outside bounded identity subset'})
        continue
    row = by_id[case['id']]
    failure = check(row)
    results.append({'id': case['id'], 'outcome': 'failed' if failure else 'passed', 'reason': failure, 'actual': row.get('result')})
counts = {key: sum(row['outcome'] == key for row in results) for key in ('passed', 'failed', 'skipped')}
report = {'schema': 'papercalc.exponential-log-identity-bank/1', 'cases_sha256': hashlib.sha256(source).hexdigest(),
          'mpmath_version': mp.__version__, 'total': len(results), **counts, 'results': results}
if args.output: Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"Exponential/log identities: {counts['passed']} passed, {counts['failed']} failed, {counts['skipped']} skipped")
for row in results:
    if row['outcome'] == 'failed': print(f"{row['id']}: {row['reason']}")
raise SystemExit(1 if counts['failed'] else 0)
