#!/usr/bin/env python3
"""Check bounded rational sums against original cases and denominator conditions."""
import argparse
import ast
import hashlib
import json
import subprocess
from pathlib import Path

import sympy
from sympy.polys.polyerrors import CoercionFailed, PolynomialError

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True)
parser.add_argument('--output')
args = parser.parse_args()
source = (here / 'cas_cases.json').read_bytes()
cases = [row for row in json.loads(source)['problems'] if row['category'] == 'simplify']
if len(cases) != 80:
    raise SystemExit('Expected 80 simplification cases')
x = sympy.Symbol('x')
requests, inputs = [], {}
for case in cases:
    tree = ast.parse(case['sympy_input'], mode='eval').body
    if not isinstance(tree, ast.BinOp) or not isinstance(tree.op, (ast.Add, ast.Sub)):
        continue
    if not all(isinstance(part, ast.BinOp) and isinstance(part.op, ast.Div) for part in (tree.left, tree.right)):
        continue
    try:
        parts = [sympy.Poly(sympy.sympify(ast.unparse(node), locals={'x': x}), x, domain=sympy.QQ)
                 for node in (tree.left.left, tree.left.right, tree.right.left, tree.right.right)]
        if parts[0].degree() > 1 or parts[2].degree() > 1 or parts[1].degree() != 1 or parts[3].degree() != 1:
            continue
    except (PolynomialError, CoercionFailed, TypeError, ValueError):
        continue
    operation = '+' if isinstance(tree.op, ast.Add) else '-'
    coefficients = lambda poly: [str(poly.nth(i)) for i in range(max(0, poly.degree()) + 1)]
    requests.append(dict(id=case['id'], operation=operation, **dict(zip(('a','b','c','d'), map(coefficients, parts)))))
    inputs[case['id']] = (parts, operation)
expected = {'CAS-SIM-039', 'CAS-SIM-040', 'CAS-SIM-041'}
if len(requests) != len(expected) or set(inputs) != expected:
    raise SystemExit('Unexpected selected rational sum cases')
responses = json.loads(subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True).stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != expected:
    raise SystemExit('Runner response identifiers do not match')
by_id = {row['id']: row for row in responses}
results = []
for case in cases:
    if case['id'] not in by_id:
        results.append({'id': case['id'], 'outcome': 'skipped', 'reason': 'outside bounded rational sum subset'})
        continue
    row = by_id[case['id']]
    failure = row.get('error')
    try:
        if not failure:
            expression, condition = row['display'].split('；')
            if not condition.endswith(' ≠ 0'):
                raise ValueError('missing nonzero condition')
            parse = lambda s: sympy.sympify(s.replace('×', '*').replace('^', '**'), locals={'x': x})
            actual, original = parse(expression), parse(condition[:-4])
            (a, b, c, d), operation = inputs[case['id']]
            numerator = a.as_expr() * d.as_expr() + (1 if operation == '+' else -1) * c.as_expr() * b.as_expr()
            denominator = b.as_expr() * d.as_expr()
            if sympy.expand(original - denominator) != 0:
                failure = 'original denominator product was not preserved'
            elif sympy.cancel(actual * denominator - numerator) != 0:
                failure = 'result differs from original'
            elif sympy.simplify(actual - parse(case['expected'])) != 0:
                failure = 'result differs from reference'
    except (KeyError, TypeError, ValueError, sympy.SympifyError) as error:
        failure = f'comparison failed: {type(error).__name__}'
    results.append({'id': case['id'], 'outcome': 'failed' if failure else 'passed', 'reason': failure, 'actual': row.get('display')})
counts = {key: sum(row['outcome'] == key for row in results) for key in ('passed', 'failed', 'skipped')}
report = {'schema': 'papercalc.rational-sum-bank/1', 'cases_sha256': hashlib.sha256(source).hexdigest(),
          'sympy_version': sympy.__version__, 'total': len(results), **counts, 'results': results}
if args.output:
    Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"Rational sum: {counts['passed']} passed, {counts['failed']} failed, {counts['skipped']} skipped")
for row in results:
    if row['outcome'] == 'failed': print(f"{row['id']}: {row['reason']}")
raise SystemExit(1 if counts['failed'] else 0)
