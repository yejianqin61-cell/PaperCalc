#!/usr/bin/env python3
"""Check higher-degree rational reduction and its original denominator."""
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
        if not 2 <= denominator.degree() <= 16 or numerator.degree() > 16 or sympy.gcd(numerator, denominator).degree() < 1:
            continue
    except (PolynomialError, CoercionFailed, TypeError, ValueError):
        continue
    requests.append({'id': case['id'], 'numerator': [str(numerator.nth(i)) for i in range(numerator.degree() + 1)],
                     'denominator': [str(denominator.nth(i)) for i in range(denominator.degree() + 1)]})
    inputs[case['id']] = numerator, denominator
expected_ids = {'CAS-SIM-042', 'CAS-SIM-045', 'CAS-SIM-073'}
if len(requests) != len(expected_ids) or set(inputs) != expected_ids:
    raise SystemExit('Expected the three distinct higher-degree denominator cases')
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != set(inputs):
    raise SystemExit('Runner response identifiers do not match selected cases')
by_id = {row['id']: row for row in responses}
results = []
for case in cases:
    if case['id'] not in by_id:
        results.append({'id': case['id'], 'outcome': 'skipped', 'reason': 'outside higher-degree reducible polynomial subset'})
        continue
    row = by_id[case['id']]
    failure = row.get('error')
    try:
        if not failure:
            actual = sympy.sympify(row['expression'].replace('×', '*').replace('^', '**'), locals={'x': x})
            original = sympy.sympify(row['originalDenominator'].replace('×', '*').replace('^', '**'), locals={'x': x})
            numerator, denominator = inputs[case['id']]
            reference = sympy.sympify(case['expected'], locals={'x': x})
            if sympy.expand(original - denominator.as_expr()) != 0:
                failure = 'original denominator condition was not preserved'
            elif sympy.cancel(actual * denominator.as_expr() - numerator.as_expr()) != 0:
                failure = 'reduced expression differs from original'
            elif sympy.simplify(actual - reference) != 0:
                failure = 'reduced expression differs from reference'
    except (KeyError, TypeError, ValueError, sympy.SympifyError) as error:
        failure = f'comparison failed: {type(error).__name__}'
    results.append({'id': case['id'], 'outcome': 'failed' if failure else 'passed', 'reason': failure,
                    'actual': row.get('expression'), 'original_denominator': row.get('originalDenominator')})
counts = {key: sum(row['outcome'] == key for row in results) for key in ('passed', 'failed', 'skipped')}
report = {'schema': 'papercalc.rational-reduction-bank/1', 'cases_sha256': hashlib.sha256(source).hexdigest(),
          'sympy_version': sympy.__version__, 'total': len(results), **counts, 'results': results}
if args.output:
    Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"Rational reduction: {counts['passed']} passed, {counts['failed']} failed, {counts['skipped']} skipped")
for row in results:
    if row['outcome'] == 'failed': print(f"{row['id']}: {row['reason']}")
raise SystemExit(1 if counts['failed'] else 0)
