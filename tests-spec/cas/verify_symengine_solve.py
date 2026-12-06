#!/usr/bin/env python3
"""Compare real polynomial bridge results with the independent CAS solve bank."""
import argparse
import ctypes
import hashlib
import json
import time
from pathlib import Path

import sympy

HERE = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--bridge', required=True)
parser.add_argument('--symengine-revision', required=True, help='Reported build revision; not verified from binary')
parser.add_argument('--output')
args = parser.parse_args()
source = (HERE / 'cas_cases.json').read_bytes()
cases = [item for item in json.loads(source)['problems'] if item['category'] == 'solve']
if len(cases) != 60:
    raise SystemExit('Expected 60 solve cases')
library = ctypes.CDLL(args.bridge)
solve = library.papercalc_solve_real_polynomial
solve.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_char_p, ctypes.c_size_t]
solve.restype = ctypes.c_int
results = []
for case in cases:
    symbol = sympy.Symbol(case['variable'])
    try:
        expression = sympy.sympify(case['equation'], locals={case['variable']: symbol})
        polynomial = sympy.Poly(expression, symbol)
    except (sympy.PolynomialError, TypeError, ValueError):
        results.append({'id': case['id'], 'outcome': 'skipped', 'reason': 'not a polynomial'})
        continue
    output = ctypes.create_string_buffer(65536)
    started = time.perf_counter_ns()
    status = solve(case['equation'].encode(), case['variable'].encode(), output, len(output))
    elapsed = (time.perf_counter_ns() - started) / 1_000_000
    actual = output.value.decode('utf-8').splitlines()
    failure = None
    if status:
        failure = f'bridge status {status}'
    else:
        try:
            expected = [sympy.sympify(item, locals={case['variable']: symbol}) for item in case['expected']]
            unmatched = [sympy.sympify(item, locals={case['variable']: symbol}) for item in actual]
            for reference in expected:
                match = next((i for i, candidate in enumerate(unmatched)
                              if sympy.simplify(candidate - reference) == 0), None)
                if match is None:
                    failure = 'missing expected root'
                    break
                unmatched.pop(match)
            if failure is None and unmatched:
                failure = 'unexpected or duplicate root'
            if failure is None and any(sympy.simplify(polynomial.as_expr().subs(symbol, root)) != 0 for root in expected):
                failure = 'reference root does not satisfy polynomial'
        except (TypeError, ValueError, sympy.SympifyError) as error:
            failure = f'comparison failed: {type(error).__name__}'
    results.append({'id': case['id'], 'degree': int(polynomial.degree()), 'status': status,
                    'actual': actual, 'outcome': 'failed' if failure else 'passed',
                    'reason': failure, 'elapsed_ms': elapsed})
counts = {name: sum(item['outcome'] == name for item in results) for name in ('passed', 'failed', 'skipped')}
report = {'schema': 'papercalc.symengine-solve-check/1', 'symengine_revision_reported': args.symengine_revision,
          'cases_sha256': hashlib.sha256(source).hexdigest(), 'sympy_version': sympy.__version__,
          'total': len(results), **counts, 'results': results}
if args.output:
    Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"SymEngine solve: {counts['passed']} passed, {counts['failed']} failed, {counts['skipped']} skipped")
for item in results:
    if item['outcome'] == 'failed':
        print(f"{item['id']}: {item['reason']}")
raise SystemExit(1 if counts['failed'] else 0)
