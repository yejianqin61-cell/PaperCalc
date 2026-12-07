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
default_interval = ('0.2', '0.3')
# Intervals are chosen for this fixed bank; none crosses a listed singularity.
extra_intervals = {
    '1/x': [('-0.3', '-0.2')],
    '1/x^2': [('-0.3', '-0.2')],
    '1/x^3': [('-0.3', '-0.2')],
    '1/(x^2-1)': [('-2', '-1.5'), ('-0.8', '-0.6'), ('1.5', '2')],
    '1/(x^2-4)': [('-3', '-2.5'), ('-1', '-0.5'), ('2.5', '3')],
    '1/(x*(x+1))': [('-2', '-1.5'), ('-0.8', '-0.5')],
    '(2*x+3)/(x^2+3*x+2)': [('-3', '-2.5'), ('-1.8', '-1.4'), ('-0.8', '-0.4')],
    '1/(x*ln(x))': [('2', '3')],
    '1/sqrt(1-x^2)': [('-0.9', '-0.8'), ('0.8', '0.9')],
    '1/sqrt(4-x^2)': [('-1.9', '-1.8'), ('1.8', '1.9')],
    '1/sqrt(9-x^2)': [('-2.9', '-2.8'), ('2.8', '2.9')],
    'sqrt(4-x^2)': [('-1.9', '-1.8'), ('1.8', '1.9')],
}
if not set(extra_intervals).issubset({case['input'] for case in cases}):
    raise SystemExit('Numerical interval configuration does not match the integral bank')
rows = []
for case in cases:
    actual = by_id[case['id']].get('actual')
    failure = None
    intervals = [default_interval, *extra_intervals.get(case['input'], [])]
    try:
        if not isinstance(actual, str) or not actual.endswith(' + C'):
            raise ValueError('missing integration constant')
        primitive_text = re.sub(r'ln\(\|([^|]+)\|\)', r'log(Abs(\1))', actual[:-4])
        primitive_text = primitive_text.replace('ln(', 'log(').replace('×', '*').replace('^', '**')
        primitive = sympy.sympify(primitive_text, locals={'x': x, 'e': sympy.E})
        integrand = sympy.sympify(case['sympy_input'], locals={'x': x})
        function = sympy.lambdify(x, integrand, modules='mpmath')
        antiderivative = sympy.lambdify(x, primitive, modules='mpmath')
        for left, right in intervals:
            lower, upper = mpmath.mpf(left), mpmath.mpf(right)
            numeric = mpmath.quad(function, [lower, upper])
            start, end = antiderivative(lower), antiderivative(upper)
            if any(not mpmath.isfinite(value) for value in (numeric, start, end)):
                raise ValueError('non-finite result')
            if any(mpmath.im(value) != 0 for value in (numeric, start, end)):
                raise ValueError('non-real result')
            if abs(numeric - (end - start)) > mpmath.mpf('1e-40') * max(1, abs(numeric)):
                failure = f'quadrature differs from primitive increment on [{left}, {right}]'
                break
    except (ValueError, TypeError, ZeroDivisionError, OverflowError, sympy.SympifyError) as error:
        failure = f'comparison failed: {type(error).__name__}: {error}'
    rows.append({'id': case['id'], 'outcome': 'failed' if failure else 'passed', 'reason': failure,
                 'intervals': intervals})

failed = sum(row['outcome'] == 'failed' for row in rows)
summary = {'schema': 'papercalc.antiderivative-quadrature/2',
           'cases_sha256': hashlib.sha256(source).hexdigest(),
           'mpmath_version': mpmath.__version__, 'sympy_version': sympy.__version__,
           'default_interval': list(default_interval), 'precision_digits': mpmath.mp.dps,
           'total': len(rows), 'passed': len(rows) - failed, 'failed': failed, 'results': rows}
if args.output:
    Path(args.output).write_text(json.dumps(summary, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f'Numerical quadrature: {len(rows) - failed} passed, {failed} failed')
for row in rows:
    if row['reason']:
        print(f"{row['id']}: {row['reason']}")
raise SystemExit(1 if failed else 0)
