#!/usr/bin/env python3
"""Check bounded polynomial expansion against exact rational point values."""
import argparse
import ctypes
from fractions import Fraction
from itertools import product

import sympy

parser = argparse.ArgumentParser()
parser.add_argument("--bridge", required=True, help="Compiled PaperCalc SymEngine bridge")
args = parser.parse_args()
bridge = ctypes.CDLL(args.bridge)
expand = bridge.papercalc_expand
expand.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_size_t]
expand.restype = ctypes.c_int
x = sympy.Symbol("x")
# Seventeen distinct points establish equality of polynomials of degree <= 16;
# the extra fractional point exercises rational evaluation explicitly.
points = [Fraction(value) for value in range(-8, 9)] + [Fraction(5, 2)]
count = 0
for offset, denominator, power, shift in product([-2, -1, 0, 2], [1, 2, 3], [1, 2, 5, 15], [-2, 0, 3]):
    expression = f"((x+({offset}))/{denominator})^{power}*(x+({shift}))"
    output = ctypes.create_string_buffer(65536)
    status = expand(expression.encode(), output, len(output))
    if status != 0:
        raise RuntimeError(f"{expression}: bridge status {status}")
    expanded = sympy.Poly(sympy.sympify(output.value.decode(), locals={"x": x}), x, domain="QQ")
    if expanded.degree() > 16:
        raise AssertionError(f"{expression}: unexpected degree {expanded.degree()}")
    for point in points:
        expected = ((point + offset) / denominator) ** power * (point + shift)
        actual = expanded.eval(sympy.Rational(point.numerator, point.denominator))
        if Fraction(int(actual.p), int(actual.q)) != expected:
            raise AssertionError(f"{expression} at {point}: {actual} != {expected}")
    count += 1
print(f"SymEngine expansion: {count} cases, {count * len(points)} exact rational evaluations passed")
