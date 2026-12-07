#!/usr/bin/env python3
"""Ensure numerical verification rejects known bad reports."""
import argparse
import copy
import json
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--report', required=True)
args = parser.parse_args()
original = json.loads(Path(args.report).read_text(encoding='utf-8'))

with tempfile.TemporaryDirectory(prefix='papercalc-quadrature-mutations-') as directory:
    for identifier, actual in [('CAS-INT-090', 'ln(ln(x)) + C'),
                               ('CAS-INT-067', '(1/2)×(ln(x - 1) - ln(x + 1)) + C')]:
        report = copy.deepcopy(original)
        rows = [row for row in report['results'] if row['id'] == identifier]
        if len(rows) != 1:
            raise SystemExit(f'Expected exactly one {identifier}')
        rows[0]['actual'] = actual
        path = Path(directory) / f'{identifier}.json'
        path.write_text(json.dumps(report), encoding='utf-8')
        result = subprocess.run([sys.executable, '-I', str(HERE / 'verify_antiderivative_quadrature.py'),
                                 '--report', str(path)], text=True, capture_output=True)
        if result.returncode == 0 or f'{identifier}: comparison failed: ValueError: non-real result' not in result.stdout:
            raise SystemExit(f'Expected numerical checker to reject non-real {identifier}')
    report = copy.deepcopy(original)
    report['cases_sha256'] = 'wrong'
    path = Path(directory) / 'wrong-hash.json'
    path.write_text(json.dumps(report), encoding='utf-8')
    result = subprocess.run([sys.executable, '-I', str(HERE / 'verify_antiderivative_quadrature.py'),
                             '--report', str(path)], text=True, capture_output=True)
    if result.returncode == 0 or 'Expected a complete passing model report' not in result.stderr:
        raise SystemExit('Expected numerical checker to reject a stale report')
print('Numerical checker rejected 3/3 mutated reports')
