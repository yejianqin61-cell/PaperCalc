#!/usr/bin/env python3
"""Compare the actual PaperCalc SymEngine bridge against the CAS derivative references."""
import argparse
import ctypes
import hashlib
import json
import time
from pathlib import Path

import sympy

HERE = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--bridge', required=True, help='Path to the compiled PaperCalc SymEngine bridge shared library')
parser.add_argument('--symengine-revision', required=True, help='Revision reported by the builder; not verified from the binary')
parser.add_argument('--output', help='Optional JSON report output path')
args = parser.parse_args()
source = (HERE / 'cas_cases.json').read_bytes()
cases = [item for item in json.loads(source)['problems'] if item['category'] == 'derivative']
assert len(cases) == 60
library = ctypes.CDLL(args.bridge)
differentiate = library.papercalc_differentiate
differentiate.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint, ctypes.c_char_p, ctypes.c_size_t]
differentiate.restype = ctypes.c_int
results = []
for case in cases:
    output = ctypes.create_string_buffer(65536)
    started = time.perf_counter_ns()
    status = differentiate(case['input'].encode(), case['variable'].encode(), case['order'], output, len(output))
    elapsed = (time.perf_counter_ns() - started) / 1_000_000
    actual = output.value.decode('utf-8')
    failure = None
    if status:
        failure = f'bridge status {status}'
    else:
        try:
            x = sympy.Symbol(case['variable'])
            actual_expr = sympy.sympify(actual, locals={case['variable']: x})
            expected_expr = sympy.sympify(case['expected'], locals={case['variable']: x})
            if sympy.simplify(actual_expr - expected_expr) != 0:
                failure = 'symbolic equivalence not established'
        except Exception as error:
            failure = f'comparison failed: {type(error).__name__}: {error}'
    results.append({'id': case['id'], 'status': status, 'actual': actual, 'failure': failure, 'elapsed_ms': elapsed})
values = sorted(item['elapsed_ms'] for item in results)
failures = [item for item in results if item['failure']]
report = {'schema': 'papercalc.symengine-derivative-check/1',
          'symengine_revision_reported': args.symengine_revision,
          'cases_sha256': hashlib.sha256(source).hexdigest(),
          'sympy_version': sympy.__version__, 'total': len(results),
          'passed': len(results) - len(failures), 'failed': len(failures),
          'p95_bridge_ms': values[int((len(values) - 1) * 0.95)], 'results': results}
if args.output:
    Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"SymEngine derivative: {report['passed']}/{report['total']} equivalent; p95 bridge {report['p95_bridge_ms']:.6f} ms")
for failure in failures:
    print(f"{failure['id']}: {failure['failure']} (output: {failure['actual']})")
raise SystemExit(1 if failures else 0)
