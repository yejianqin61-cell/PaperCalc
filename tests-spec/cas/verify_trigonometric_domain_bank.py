#!/usr/bin/env python3
"""Verify selected trigonometric results and their periodic domain constraints."""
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
cases = [row for row in json.loads(source)['problems'] if row['category'] == 'simplify']
selected = {
    'CAS-SIM-048': ('tan(x)*cos(x)', 'tan(x)*cos(x)', 'sin(x)', 'cos(x)'),
    'CAS-SIM-049': ('sin(2*x)/(2*sin(x))', 'sin(2*x)/(2*sin(x))', 'cos(x)', 'sin(x)'),
    'CAS-SIM-052': ('1+tan(x)^2', '1+tan(x)**2', 'cos(x)**(-2)', 'cos(x)'),
    'CAS-SIM-053': ('sin(x)^4-cos(x)^4', 'sin(x)**4-cos(x)**4', '-cos(2*x)', None),
}
if len(cases) != 80:
    raise SystemExit('Expected 80 simplification cases')
requests = []
for case in cases:
    if case['id'] in selected:
        if (case['input'], case['sympy_input'], case['expected']) != selected[case['id']][:3]:
            raise SystemExit(f"Unexpected case {case['id']}")
        requests.append({'id': case['id']})
if len(requests) != len(selected) or {row['id'] for row in requests} != set(selected):
    raise SystemExit('Expected four selected cases')
responses = json.loads(subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True).stdout)
if len(responses) != len(selected) or {row['id'] for row in responses} != set(selected):
    raise SystemExit('Runner response identifiers do not match')
by_id = {row['id']: row for row in responses}
x = sympy.Symbol('x', real=True)
results = []
for case in cases:
    if case['id'] not in by_id:
        results.append({'id': case['id'], 'outcome': 'skipped', 'reason': 'outside selected trigonometric domain subset'})
        continue
    row = by_id[case['id']]
    failure = row.get('error')
    try:
        if not failure:
            parse = lambda text: sympy.sympify(text.replace('×', '*').replace('^', '**'), locals={'x': x}, rational=True)
            expected_condition = selected[case['id']][3]
            parts = row['result'].split('；')
            if expected_condition is None:
                if len(parts) != 1:
                    raise ValueError('unexpected domain restriction')
            else:
                if len(parts) != 2 or not parts[1].endswith(' ≠ 0'):
                    raise ValueError('missing nonzero condition')
                if parse(parts[1][:-4]) != parse(expected_condition):
                    failure = 'original periodic domain condition was not preserved'
            actual = parse(parts[0])
            if not failure and (sympy.trigsimp(actual - parse(case['sympy_input'])) != 0 or sympy.trigsimp(actual - parse(case['expected'])) != 0):
                failure = 'model result differs from original or reference'
    except (KeyError, TypeError, ValueError, sympy.SympifyError) as error:
        failure = f'comparison failed: {type(error).__name__}'
    results.append({'id': case['id'], 'outcome': 'failed' if failure else 'passed', 'reason': failure, 'actual': row.get('result')})
counts = {key: sum(row['outcome'] == key for row in results) for key in ('passed', 'failed', 'skipped')}
report = {'schema': 'papercalc.trigonometric-domain-bank/1', 'cases_sha256': hashlib.sha256(source).hexdigest(),
          'sympy_version': sympy.__version__, 'total': len(results), **counts, 'results': results}
if args.output:
    Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"Trigonometric domains: {counts['passed']} passed, {counts['failed']} failed, {counts['skipped']} skipped")
for row in results:
    if row['outcome'] == 'failed': print(f"{row['id']}: {row['reason']}")
raise SystemExit(1 if counts['failed'] else 0)
