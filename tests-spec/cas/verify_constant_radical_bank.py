#!/usr/bin/env python3
"""Check selected constant radicals with independent high-precision arithmetic."""
import argparse
import ast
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
    'CAS-SIM-060': ('sqrt(8)', '2*sqrt(2)'),
    'CAS-SIM-061': ('sqrt(12)+sqrt(27)', '5*sqrt(3)'),
    'CAS-SIM-062': ('sqrt(50)/sqrt(2)', '5'),
    'CAS-SIM-065': ('cbrt(54)', '3*2**(1/3)'),
}
requests = []
for case in cases:
    if case['id'] not in selected: continue
    if (case['input'], case['expected']) != selected[case['id']]: raise SystemExit(f"Unexpected bank case {case['id']}")
    requests.append({'id': case['id']})
if len(requests) != len(selected) or {row['id'] for row in requests} != set(selected):
    raise SystemExit('Expected four distinct constant radical cases')
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {row['id'] for row in responses} != set(selected):
    raise SystemExit('Runner response identifiers do not match selected cases')
mp.mp.dps = 80

def evaluate(node):
    if isinstance(node, ast.Expression): return evaluate(node.body)
    if isinstance(node, ast.Constant) and type(node.value) is int: return mp.mpf(node.value)
    if isinstance(node, ast.BinOp):
        left, right = evaluate(node.left), evaluate(node.right)
        if isinstance(node.op, ast.Add): return left + right
        if isinstance(node.op, ast.Sub): return left - right
        if isinstance(node.op, ast.Mult): return left * right
        if isinstance(node.op, ast.Div): return left / right
    if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and len(node.args) == 1 and not node.keywords:
        value = evaluate(node.args[0])
        if node.func.id == 'sqrt' and value >= 0: return mp.sqrt(value)
        if node.func.id == 'cbrt' and value >= 0: return mp.root(value, 3)
    raise ValueError('unsupported output expression')

expected_values = {
    'CAS-SIM-060': lambda: mp.sqrt(8),
    'CAS-SIM-061': lambda: mp.sqrt(12) + mp.sqrt(27),
    'CAS-SIM-062': lambda: mp.sqrt(50) / mp.sqrt(2),
    'CAS-SIM-065': lambda: mp.root(54, 3),
}
by_id = {row['id']: row for row in responses}
results = []
for case in cases:
    if case['id'] not in by_id:
        results.append({'id': case['id'], 'outcome': 'skipped', 'reason': 'outside bounded constant radical subset'})
        continue
    row = by_id[case['id']]
    failure = row.get('error')
    try:
        if not failure:
            actual = evaluate(ast.parse(row['result'].replace('×', '*'), mode='eval'))
            if abs(actual - expected_values[case['id']]()) > mp.mpf('1e-65'): failure = 'numerical mismatch'
    except (KeyError, TypeError, ValueError, SyntaxError, ZeroDivisionError) as error:
        failure = f'comparison failed: {type(error).__name__}'
    results.append({'id': case['id'], 'outcome': 'failed' if failure else 'passed', 'reason': failure, 'actual': row.get('result')})
counts = {key: sum(row['outcome'] == key for row in results) for key in ('passed', 'failed', 'skipped')}
report = {'schema': 'papercalc.constant-radical-bank/1', 'cases_sha256': hashlib.sha256(source).hexdigest(),
          'mpmath_version': mp.__version__, 'total': len(results), **counts, 'results': results}
if args.output: Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"Constant radicals: {counts['passed']} passed, {counts['failed']} failed, {counts['skipped']} skipped")
for row in results:
    if row['outcome'] == 'failed': print(f"{row['id']}: {row['reason']}")
raise SystemExit(1 if counts['failed'] else 0)
