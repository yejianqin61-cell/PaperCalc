#!/usr/bin/env python3
"""Check factor equivalence and distinguish complete from partial factorizations."""
import argparse
import hashlib
import json
import subprocess
from pathlib import Path
import sympy

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True)
parser.add_argument('--output')
args = parser.parse_args()
source = (here / 'cas_cases.json').read_bytes()
cases = [case for case in json.loads(source)['problems'] if case['category'] == 'simplify']
selected = {f'CAS-SIM-{i:03}' for i in range(34, 39)}
if len(cases) != 80:
    raise SystemExit('Expected 80 simplification cases')
x = sympy.Symbol('x')
requests, inputs = [], {}
for case in cases:
    if case['id'] not in selected:
        continue
    original = sympy.Poly(sympy.sympify(case['sympy_input'], locals={'x': x}), x, domain=sympy.QQ)
    expected = sympy.sympify(case['expected'], locals={'x': x})
    if sympy.expand(original.as_expr() - expected) != 0:
        raise SystemExit(f"Reference mismatch: {case['id']}")
    requests.append({'id': case['id'], 'coefficients': [str(original.nth(i)) for i in range(original.degree() + 1)]})
    inputs[case['id']] = original.as_expr()
if len(requests) != len(selected) or set(inputs) != selected:
    raise SystemExit('Expected five selected cases')
responses = json.loads(subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True).stdout)
if len(responses) != len(selected) or {row['id'] for row in responses} != selected:
    raise SystemExit('Runner identifiers do not match')
by_id = {row['id']: row for row in responses}
results = []
for case in cases:
    if case['id'] not in by_id:
        results.append({'id': case['id'], 'outcome': 'skipped', 'reason': 'outside selected factorization subset'})
        continue
    row = by_id[case['id']]
    outcome, reason = 'passed', None
    try:
        if row.get('error'):
            raise ValueError(row['error'])
        actual = sympy.sympify(row['expression'].replace('×', '*').replace('^', '**'), locals={'x': x}, evaluate=False, rational=True)
        if sympy.expand(actual - inputs[case['id']]) != 0:
            raise ValueError('expression differs from original')
        factors = sympy.Mul.make_args(actual)
        polynomial_factors = [sympy.Poly(f, x, domain=sympy.QQ) for f in factors if f.has(x)]
        if len(polynomial_factors) < 2:
            raise ValueError('result is not presented as a product')
        if any(not factor.is_irreducible for factor in polynomial_factors):
            outcome, reason = 'partial', 'remaining factor is reducible over rationals'
        if outcome == 'partial' and case['id'] in {'CAS-SIM-035', 'CAS-SIM-036', 'CAS-SIM-037'}:
            outcome, reason = 'failed', 'previously complete factorization became partial'
    except (KeyError, TypeError, ValueError, sympy.SympifyError, sympy.polys.polyerrors.PolynomialError) as error:
        outcome, reason = 'failed', str(error)
    results.append({'id': case['id'], 'outcome': outcome, 'reason': reason, 'actual': row.get('expression')})
counts = {key: sum(row['outcome'] == key for row in results) for key in ('passed', 'partial', 'failed', 'skipped')}
report = {'schema': 'papercalc.polynomial-factor-bank/1', 'cases_sha256': hashlib.sha256(source).hexdigest(),
          'sympy_version': sympy.__version__, 'total': len(results), **counts, 'results': results}
if args.output:
    Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print('Polynomial factorization: ' + ', '.join(f'{counts[key]} {key}' for key in counts))
for row in results:
    if row['outcome'] in ('failed', 'partial'): print(f"{row['id']}: {row['outcome']}: {row['reason']}")
raise SystemExit(1 if counts['failed'] else 0)
