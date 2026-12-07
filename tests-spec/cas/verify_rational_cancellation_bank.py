#!/usr/bin/env python3
"""Check exact linear-denominator cancellations and their original exclusions."""
import argparse
import ast
import hashlib
import json
import subprocess
from pathlib import Path

import sympy
from sympy.polys.polyerrors import CoercionFailed, PolynomialError

HERE = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True)
parser.add_argument('--output')
args = parser.parse_args()
source = (HERE / 'cas_cases.json').read_bytes()
cases = [row for row in json.loads(source)['problems'] if row['category'] == 'simplify']
if len(cases) != 80:
    raise SystemExit('Expected 80 simplification cases')
x = sympy.Symbol('x')
requests, inputs = [], {}
for case in cases:
    tree = ast.parse(case['sympy_input'], mode='eval').body
    if not isinstance(tree, ast.BinOp) or not isinstance(tree.op, ast.Div):
        continue
    try:
        numerator = sympy.Poly(sympy.sympify(ast.unparse(tree.left), locals={'x': x}), x, domain=sympy.QQ)
        denominator = sympy.Poly(sympy.sympify(ast.unparse(tree.right), locals={'x': x}), x, domain=sympy.QQ)
        if denominator.degree() != 1 or not 1 <= numerator.degree() <= 16 or not numerator.rem(denominator).is_zero:
            continue
    except (PolynomialError, CoercionFailed, TypeError, ValueError):
        continue
    requests.append({'id': case['id'], 'numerator': [str(numerator.nth(i)) for i in range(numerator.degree() + 1)],
                     'denominator': [str(denominator.nth(i)) for i in range(2)]})
    inputs[case['id']] = numerator, denominator
if len(requests) != 19 or len({item['id'] for item in requests}) != 19:
    raise SystemExit('Expected 19 distinct exactly divisible linear-denominator cases')
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {item['id'] for item in responses} != set(inputs):
    raise SystemExit('Runner response identifiers do not match selected cases')
by_id = {item['id']: item for item in responses}
results = []
for case in cases:
    if case['id'] not in by_id:
        results.append({'id': case['id'], 'outcome': 'skipped', 'reason': 'outside exact linear-denominator subset'})
        continue
    row = by_id[case['id']]
    failure = row.get('error')
    try:
        if not failure:
            actual = sympy.sympify(row['expression'].replace('×', '*').replace('^', '**'), locals={'x': x})
            excluded = sympy.sympify(row['excluded'])
            numerator, denominator = inputs[case['id']]
            reference = sympy.sympify(case['expected'], locals={'x': x})
            if excluded.free_symbols or denominator.eval(excluded) != 0:
                failure = 'original denominator zero was not preserved'
            elif sympy.cancel(actual * denominator.as_expr() - numerator.as_expr()) != 0:
                failure = 'cancelled expression differs from original'
            elif sympy.simplify(actual - reference) != 0:
                failure = 'cancelled expression differs from reference'
    except (KeyError, TypeError, ValueError, sympy.SympifyError) as error:
        failure = f'comparison failed: {type(error).__name__}'
    results.append({'id': case['id'], 'outcome': 'failed' if failure else 'passed', 'reason': failure,
                    'actual': row.get('expression'), 'excluded': row.get('excluded')})
counts = {key: sum(row['outcome'] == key for row in results) for key in ('passed', 'failed', 'skipped')}
report = {'schema': 'papercalc.rational-cancellation-bank/1', 'cases_sha256': hashlib.sha256(source).hexdigest(),
          'sympy_version': sympy.__version__, 'total': len(results), **counts, 'results': results}
if args.output:
    Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"Rational cancellation: {counts['passed']} passed, {counts['failed']} failed, {counts['skipped']} skipped")
for row in results:
    if row['outcome'] == 'failed': print(f"{row['id']}: {row['reason']}")
raise SystemExit(1 if counts['failed'] else 0)
