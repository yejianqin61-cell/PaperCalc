#!/usr/bin/env python3
"""Check constructed real cubic roots against the actual SymEngine bridge."""
import argparse
import ctypes

import sympy

parser = argparse.ArgumentParser()
parser.add_argument('--bridge', required=True)
args = parser.parse_args()
library = ctypes.CDLL(args.bridge)
solve = library.papercalc_solve_real_polynomial
solve.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_char_p, ctypes.c_size_t]
solve.restype = ctypes.c_int
cases = [('x**2+1', []), ('x**2-2', [-sympy.sqrt(2), sympy.sqrt(2)]),
         ('x**2-1', [-1, 1]), ('x**2+2*x+1', [-1])]
failures = []
total = 0
for integer_root in range(-10, 11):
    for quadratic, quadratic_roots in cases:
        expression = f'(x-({integer_root}))*({quadratic})'
        output = ctypes.create_string_buffer(65536)
        status = solve(expression.encode(), b'x', output, len(output))
        total += 1
        expected = set(map(sympy.sympify, quadratic_roots + [integer_root]))
        try:
            actual = [] if status else [sympy.sympify(text) for text in output.value.decode().splitlines()]
            equivalent = len(actual) == len(expected) and all(
                any(sympy.simplify(candidate - root) == 0 for candidate in actual) for root in expected
            )
        except (sympy.SympifyError, ValueError, TypeError):
            equivalent = False
        if status or not equivalent:
            failures.append((expression, status, output.value.decode()))
print(f'Constructed cubic references: {total - len(failures)}/{total}')
for expression, status, output in failures:
    print(f'{expression}: status {status}, output {output!r}')
raise SystemExit(1 if failures else 0)
