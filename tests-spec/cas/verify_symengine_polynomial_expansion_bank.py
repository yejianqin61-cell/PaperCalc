#!/usr/bin/env python3
"""Check polynomial-expansion cases in the 80-case simplification bank.

Only expressions whose original syntax is a rational polynomial of degree at
most 16 are selected. This does not test general simplification or app input.
"""
import argparse
import ctypes
import hashlib
import json
import time
from pathlib import Path

import sympy
from sympy.parsing.sympy_parser import parse_expr
from sympy.polys.polyerrors import CoercionFailed

HERE = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--bridge', required=True)
parser.add_argument('--symengine-revision', required=True, help='Reported revision; not verified from binary')
parser.add_argument('--output')
args = parser.parse_args()
source = (HERE / 'cas_cases.json').read_bytes()
cases = [item for item in json.loads(source)['problems'] if item['category'] == 'simplify']
if len(cases) != 80:
    raise SystemExit('Expected 80 simplification cases')
library = ctypes.CDLL(args.bridge)
expand = library.papercalc_expand
expand.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_size_t]
expand.restype = ctypes.c_int
results = []
for case in cases:
    x = sympy.Symbol(case['variable'])
    try:
        original = parse_expr(case['sympy_input'], local_dict={case['variable']: x}, evaluate=False)
        for node in sympy.preorder_traversal(original):
            if node.is_Function or (isinstance(node, sympy.Pow)
                                    and (not node.exp.is_Integer or (node.base.has(x) and node.exp < 0))):
                raise ValueError('not syntactically polynomial')
        polynomial = sympy.Poly(original, x, domain=sympy.QQ)
        if polynomial.degree() > 16:
            raise ValueError('degree exceeds 16')
        reference_expression = sympy.sympify(case['expected'], locals={case['variable']: x})
        if reference_expression != sympy.expand(reference_expression):
            raise ValueError('reference requests a factored form')
        reference = sympy.Poly(reference_expression, x, domain=sympy.QQ)
    except (CoercionFailed, sympy.PolynomialError, sympy.SympifyError, TypeError, ValueError):
        results.append({'id': case['id'], 'outcome': 'skipped', 'reason': 'outside bounded rational polynomial input'})
        continue
    output = ctypes.create_string_buffer(65536)
    started = time.perf_counter_ns()
    status = expand(case['input'].encode(), output, len(output))
    elapsed = (time.perf_counter_ns() - started) / 1_000_000
    actual = output.value.decode('utf-8')
    failure = None
    if status:
        failure = f'bridge status {status}'
    else:
        try:
            result = sympy.sympify(actual, locals={case['variable']: x})
            result_poly = sympy.Poly(result, x, domain=sympy.QQ)
            if result_poly != polynomial or result_poly != reference:
                failure = 'polynomial coefficients differ from input or reference'
            elif result != sympy.expand(result):
                failure = 'output is not expanded'
        except (CoercionFailed, sympy.PolynomialError, sympy.SympifyError, TypeError, ValueError) as error:
            failure = f'comparison failed: {type(error).__name__}'
    results.append({'id': case['id'], 'outcome': 'failed' if failure else 'passed',
                    'reason': failure, 'status': status, 'actual': actual, 'elapsed_ms': elapsed})
counts = {key: sum(row['outcome'] == key for row in results) for key in ('passed', 'failed', 'skipped')}
times = sorted(row['elapsed_ms'] for row in results if 'elapsed_ms' in row)
report = {'schema': 'papercalc.symengine-polynomial-expansion-bank/1',
          'symengine_revision_reported': args.symengine_revision,
          'cases_sha256': hashlib.sha256(source).hexdigest(), 'sympy_version': sympy.__version__,
          'total': len(results), **counts,
          'p95_bridge_ms': times[int((len(times) - 1) * .95)] if times else None, 'results': results}
if args.output:
    Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"Polynomial expansion bank: {counts['passed']} passed, {counts['failed']} failed, {counts['skipped']} skipped")
for row in results:
    if row['outcome'] == 'failed':
        print(f"{row['id']}: {row['reason']}")
raise SystemExit(1 if counts['failed'] else 0)
