#!/usr/bin/env python3
"""Merge separately executed simplification checks without concealing failures."""
import argparse
import hashlib
import json
from pathlib import Path

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--report-dir', type=Path, required=True)
parser.add_argument('--revision', required=True, help='Caller-reported candidate revision')
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
source = (here / 'cas_cases.json').read_bytes()
cases = [case for case in json.loads(source)['problems'] if case['category'] == 'simplify']
ids = {case['id'] for case in cases}
if len(cases) != 80 or len(ids) != 80:
    raise SystemExit('Expected 80 distinct simplification cases')
names = ('expansion', 'cancellation', 'reduction', 'sum', 'factor', 'trig', 'trig_domain', 'exp_log', 'radical', 'constant_radical')
rows = {case['id']: [] for case in cases}
inputs = []
for name in names:
    data = (args.report_dir / f'{name}.json').read_bytes()
    report = json.loads(data)
    if report.get('cases_sha256') != hashlib.sha256(source).hexdigest():
        raise SystemExit(f'{name}: case bank hash mismatch')
    results = report.get('results', [])
    if len(results) != 80 or {row['id'] for row in results} != ids:
        raise SystemExit(f'{name}: results do not match bank')
    inputs.append({'name': name, 'sha256': hashlib.sha256(data).hexdigest(), 'schema': report.get('schema')})
    for row in results:
        outcome = row.get('outcome')
        if outcome not in ('passed', 'failed', 'partial', 'skipped'):
            raise SystemExit(f'{name}: unknown outcome {outcome!r}')
        if outcome != 'skipped':
            rows[row['id']].append({'source': name, 'outcome': outcome, 'reason': row.get('reason')})
results = []
for case in cases:
    checks = rows[case['id']]
    outcomes = {check['outcome'] for check in checks}
    # An overlapping success never hides an unsuccessful or incomplete check.
    outcome = ('failed' if 'failed' in outcomes else 'partial' if 'partial' in outcomes else
               'passed' if 'passed' in outcomes else 'skipped')
    results.append({'id': case['id'], 'outcome': outcome, 'checks': checks})
counts = {key: sum(row['outcome'] == key for row in results) for key in ('passed', 'partial', 'failed', 'skipped')}
report = {'schema': 'papercalc.simplification-multi-entry-batch/1',
          'candidate_revision_reported': args.revision, 'cases_sha256': hashlib.sha256(source).hexdigest(),
          'scope': 'separate model and SymEngine bridge entries; not a unified app entry',
          'total': len(results), **counts, 'inputs': inputs, 'results': results}
args.output.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print('Simplification multi-entry batch: ' + ', '.join(f'{counts[key]} {key}' for key in counts))
for row in results:
    if row['outcome'] != 'passed': print(f"{row['id']}: {row['outcome']}")
raise SystemExit(1 if counts['partial'] or counts['failed'] or counts['skipped'] else 0)
