#!/usr/bin/env python3
"""Check bounded trigonometric identity model against the CAS bank."""
import argparse
import hashlib
import json
import subprocess
from pathlib import Path
import sympy
from sympy.polys.polyerrors import PolynomialError

HERE = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True)
parser.add_argument('--output')
args = parser.parse_args()
source = (HERE / 'cas_cases.json').read_bytes()
cases = [row for row in json.loads(source)['problems'] if row['category'] == 'simplify']
if len(cases) != 80: raise SystemExit('Expected 80 simplification cases')
x = sympy.Symbol('x')
requests = []
for case in cases:
    try:
        expr = sympy.sympify(case['sympy_input'], locals={'x': x})
        sines, cosines = list(expr.atoms(sympy.sin)), list(expr.atoms(sympy.cos))
        if len(sines) != 1 or len(cosines) != 1: continue
        sine, cosine = sines[0], cosines[0]
        sa, ca = sympy.Poly(sine.args[0], x), sympy.Poly(cosine.args[0], x)
        if sa.degree() != 1 or ca.degree() != 1 or sa.nth(0) != 0 or ca.nth(0) != 0: continue
        if not sa.nth(1).is_Integer or not ca.nth(1).is_Integer or sa.nth(1) <= 0 or ca.nth(1) <= 0: continue
        if sympy.expand(expr - (sine**2 + cosine**2)) == 0:
            kind = 'pythagorean'
            if sa.nth(1) != ca.nth(1): continue
        elif sympy.expand(expr - (cosine + 2*sine**2)) == 0:
            kind = 'double-angle'
            if ca.nth(1) != 2 * sa.nth(1): continue
        elif sympy.expand(expr - sine*cosine) == 0:
            kind = 'product'
            if sa.nth(1) != ca.nth(1): continue
        elif sympy.expand(expr - (cosine**2 - sine**2)) == 0:
            kind = 'square-difference'
            if sa.nth(1) != ca.nth(1): continue
        else: continue
        if sympy.trigsimp(expr - sympy.sympify(case['expected'])) != 0: raise ValueError('reference mismatch')
    except (PolynomialError, TypeError, ValueError, sympy.SympifyError):
        continue
    requests.append({'id': case['id'], 'kind': kind, 'sine': str(sa.nth(1)), 'cosine': str(ca.nth(1))})
expected_ids = {f'CAS-SIM-{number:03d}' for number in list(range(18, 27)) + [50, 51, 76]}
if len(requests) != len(expected_ids) or {row['id'] for row in requests} != expected_ids:
    raise SystemExit('Expected twelve distinct bounded identity cases')
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != expected_ids:
    raise SystemExit('Runner response identifiers do not match selected cases')
by_id = {row['id']: row for row in responses}
results = []
for case in cases:
    row = by_id.get(case['id'])
    if row is None:
        results.append({'id': case['id'], 'outcome': 'skipped', 'reason': 'outside bounded identity subset'})
        continue
    failure = row.get('error')
    if not failure:
        try:
            actual = sympy.sympify(row['result'].replace('×', '*').replace('^', '**'), locals={'x': x}, rational=True)
            original = sympy.sympify(case['sympy_input'], locals={'x': x})
            reference = sympy.sympify(case['expected'], locals={'x': x})
            if sympy.trigsimp(actual - original) != 0 or sympy.trigsimp(actual - reference) != 0:
                failure = 'model result differs from original or reference'
        except (KeyError, TypeError, ValueError, sympy.SympifyError) as error:
            failure = f'comparison failed: {type(error).__name__}'
    results.append({'id': case['id'], 'outcome': 'failed' if failure else 'passed', 'reason': failure, 'actual': row.get('result')})
counts = {key: sum(row['outcome'] == key for row in results) for key in ('passed', 'failed', 'skipped')}
report = {'schema': 'papercalc.trigonometric-identity-bank/1', 'cases_sha256': hashlib.sha256(source).hexdigest(),
          'sympy_version': sympy.__version__, 'total': len(results), **counts, 'results': results}
if args.output: Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"Trigonometric identities: {counts['passed']} passed, {counts['failed']} failed, {counts['skipped']} skipped")
for row in results:
    if row['outcome'] == 'failed': print(f"{row['id']}: {row['reason']}")
raise SystemExit(1 if counts['failed'] else 0)
