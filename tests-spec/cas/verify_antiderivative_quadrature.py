#!/usr/bin/env python3
"""Numerically check reported model primitives on a common safe interval."""
import argparse
import hashlib
import json
import re
from pathlib import Path

import mpmath
import sympy

HERE = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--report', required=True, help='Model report from verify_polynomial_antiderivative_bank.py')
parser.add_argument('--output', help='Optional numerical verification report')
args = parser.parse_args()

source = (HERE / 'cas_cases.json').read_bytes()
cases = [item for item in json.loads(source)['problems'] if item['category'] == 'integral']
report = json.loads(Path(args.report).read_text(encoding='utf-8'))
results = report['results']
ids = [item['id'] for item in results]
if (len(cases) != 100 or len(results) != 100 or len(set(ids)) != 100
        or set(ids) != {item['id'] for item in cases}
        or report.get('cases_sha256') != hashlib.sha256(source).hexdigest()
        or any(item['outcome'] != 'passed' for item in results)):
    raise SystemExit('Expected a complete passing model report for this exact integral bank')

by_id = {item['id']: item for item in results}
x = sympy.Symbol('x', real=True)
mpmath.mp.dps = 60
lower, upper = mpmath.mpf('0.2'), mpmath.mpf('0.3')
rows = []
for case in cases:
    actual = by_id[case['id']].get('actual')
    failure = None
    try:
        if not isinstance(actual, str) or not actual.endswith(' + C'):
            raise ValueError('missing integration constant')
        primitive_text = re.sub(r'ln\(\|([^|]+)\|\)', r'log(Abs(\1))', actual[:-4])
        primitive_text = primitive_text.replace('ln(', 'log(').replace('×', '*').replace('^', '**')
        primitive = sympy.sympify(primitive_text, locals={'x': x, 'e': sympy.E})
        integrand = sympy.sympify(case['sympy_input'], locals={'x': x})
        function = sympy.lambdify(x, integrand, modules='mpmath')
        antiderivative = sympy.lambdify(x, primitive, modules='mpmath')
        numeric = mpmath.quad(function, [lower, upper])
        difference = antiderivative(upper) - antiderivative(lower)
        if not mpmath.isfinite(numeric) or not mpmath.isfinite(difference):
            raise ValueError('non-finite result')
        if mpmath.im(numeric) != 0 or mpmath.im(difference) != 0:
            raise ValueError('non-real result')
        if abs(numeric - difference) > mpmath.mpf('1e-40') * max(1, abs(numeric)):
            failure = 'quadrature differs from primitive increment'
    except (ValueError, TypeError, ZeroDivisionError, OverflowError, sympy.SympifyError) as error:
        failure = f'comparison failed: {type(error).__name__}'
    rows.append({'id': case['id'], 'outcome': 'failed' if failure else 'passed', 'reason': failure})

failed = sum(row['outcome'] == 'failed' for row in rows)
summary = {'schema': 'papercalc.antiderivative-quadrature/1',
           'cases_sha256': hashlib.sha256(source).hexdigest(),
           'mpmath_version': mpmath.__version__, 'sympy_version': sympy.__version__,
           'interval': ['0.2', '0.3'], 'precision_digits': mpmath.mp.dps,
           'total': len(rows), 'passed': len(rows) - failed, 'failed': failed, 'results': rows}
if args.output:
    Path(args.output).write_text(json.dumps(summary, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f'Numerical quadrature: {len(rows) - failed} passed, {failed} failed')
for row in rows:
    if row['reason']:
        print(f"{row['id']}: {row['reason']}")
raise SystemExit(1 if failed else 0)
