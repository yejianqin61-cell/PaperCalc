#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Shared reference-value machinery for the numeric bank.

One expression string, three consumers:
  - mpmath at 80 dps  -> the 50-significant-digit reference (per the plan)
  - sympy  at 60 dps  -> an independent cross-check
  - exact classification (0 / integer / finite decimal) where sympy proves it

Decimal and scientific literals are parsed as exact rationals, never binary
floats, so `1-cos(1e-10)` keeps its 5e-21 scale instead of cancelling to 0.
"""
from __future__ import annotations

import re
from fractions import Fraction

import mpmath as mp
import sympy as sp

MP_DPS = 80
SYM_DPS = 60
REF_SIG = 50
DISPLAY_SIG = 30
CROSSCHECK_TOL = "1e-45"

# A number literal: either a decimal/scientific form, or a plain integer.
_NUM_ALL = re.compile(r"(?<![\w.])(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?(?![\w.])")
_NUM_NONINT = re.compile(r"(?<![\w.])(?:(?:\d+\.\d*|\.\d+)(?:[eE][+-]?\d+)?|\d+[eE][+-]?\d+)(?![\w.])")


def _mp_literal(text: str) -> str:
    frac = Fraction(text)
    return "(mpf(%d)/mpf(%d))" % (frac.numerator, frac.denominator)


def _rational_literal(text: str) -> str:
    frac = Fraction(text)
    return "Rational(%d,%d)" % (frac.numerator, frac.denominator)



def _expand_percent(expr: str) -> str:
    """Expand each postfix percentage while preserving the preceding operand."""
    while "%" in expr:
        end = expr.index("%")
        if end == 0:
            raise ValueError("percentage has no operand")
        if expr[end - 1] == ")":
            depth = 1
            start = end - 2
            while start >= 0 and depth:
                if expr[start] == ")":
                    depth += 1
                elif expr[start] == "(":
                    depth -= 1
                start -= 1
            if depth:
                raise ValueError("unbalanced percentage operand")
            start += 1
            name = re.search(r"[A-Za-z_][A-Za-z_0-9]*$", expr[:start])
            if name:
                start = name.start()
        else:
            operand = re.search(
                r"(?:[A-Za-z_][A-Za-z_0-9]*|(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?)$",
                expr[:end],
            )
            if operand is None:
                raise ValueError("percentage has no operand")
            start = operand.start()
        expr = expr[:start] + "(" + expr[start:end] + "/100)" + expr[end + 1:]
    return expr


def to_python(expr: str) -> str:
    """Expression -> Python source evaluable with the mpmath namespace."""
    text = _expand_percent(expr).replace("^", "**")
    text = re.sub(r"(\d+)!", r"factorial(\1)", text)
    text = text.replace("nPr(", "perm(").replace("nCr(", "comb(")
    return _NUM_ALL.sub(lambda m: _mp_literal(m.group(0)), text)


def to_sympy(expr: str) -> str:
    """Expression -> sympy source; decimals become exact Rationals."""
    text = _expand_percent(expr).replace("^", "**")
    text = re.sub(r"(\d+)!", r"factorial(\1)", text)
    text = text.replace("nPr(", "perm(").replace("nCr(", "comb(")
    return _NUM_NONINT.sub(lambda m: _rational_literal(m.group(0)), text)


def _perm(n, r):
    return sp.binomial(n, r) * sp.factorial(r)


def _comb(n, r):
    return sp.binomial(n, r)


SYM_LOCALS = {
    "perm": _perm,
    "comb": _comb,
    "nthroot": lambda n, x: sp.root(x, n),
    "log10": lambda x: sp.log(x, 10),
    "ln": lambda x: sp.log(x),
    "cbrt": sp.cbrt,
    "abs": sp.Abs,
    "pi": sp.pi,
    "e": sp.E,
}


def sym_expr(expr: str):
    return sp.simplify(sp.sympify(to_sympy(expr), locals=SYM_LOCALS))


def mp_value(expr: str):
    mp.mp.dps = MP_DPS
    namespace = {
        "mpf": mp.mpf,
        "sqrt": mp.sqrt,
        "cbrt": mp.cbrt,
        "nthroot": lambda n, x: mp.root(x, int(mp.nint(n))),
        "log": mp.log,
        "ln": mp.log,
        "log10": mp.log10,
        "exp": mp.exp,
        "sin": mp.sin,
        "cos": mp.cos,
        "tan": mp.tan,
        "asin": mp.asin,
        "acos": mp.acos,
        "atan": mp.atan,
        "sinh": mp.sinh,
        "cosh": mp.cosh,
        "tanh": mp.tanh,
        "asinh": mp.asinh,
        "acosh": mp.acosh,
        "atanh": mp.atanh,
        "abs": abs,
        "factorial": mp.factorial,
        "perm": lambda n, r: mp.mpf(_perm_int(n, r)),
        "comb": lambda n, r: mp.mpf(_comb_int(n, r)),
        "pi": mp.pi,
        "e": mp.e,
    }
    return mp.mpf(eval(to_python(expr), {"__builtins__": {}}, namespace))


def _perm_int(n, r) -> int:
    import math
    return math.perm(int(mp.nint(n)), int(mp.nint(r)))


def _comb_int(n, r) -> int:
    import math
    return math.comb(int(mp.nint(n)), int(mp.nint(r)))


def fmt(value, sig: int, strip_zeros: bool = False) -> str:
    value = mp.mpf(value)
    if value == 0:
        return "0"
    return mp.nstr(value, sig, strip_zeros=strip_zeros)


def _finite_decimal(value: sp.Rational):
    """Exact decimal string for a rational whose denominator is 2^a*5^b."""
    num, den = int(value.p), int(value.q)
    sign = "-" if num < 0 else ""
    num = abs(num)
    rest = den
    twos = fives = 0
    while rest % 2 == 0:
        rest //= 2
        twos += 1
    while rest % 5 == 0:
        rest //= 5
        fives += 1
    if rest != 1:
        return None
    places = max(twos, fives)
    scaled = num * (10 ** places) // den
    digits = str(scaled).rjust(places + 1, "0")
    if places:
        digits = digits[:-places] + "." + digits[-places:]
        digits = digits.rstrip("0").rstrip(".")
    return sign + digits


def classify(value):
    """Return (kind, exact_string_or_None, exact_form_or_None)."""
    if value == 0:
        return "exact_zero", "0", None
    if value.is_Integer:
        return "exact_integer", str(int(value)), None
    if value.is_Rational:
        decimal = _finite_decimal(value)
        if decimal is not None:
            return "exact_decimal", decimal, None
    exact_form = None
    try:
        if value.is_number and not value.is_Float and value.free_symbols == set():
            atoms = value.atoms(sp.pi, sp.E)
            if value.is_algebraic or atoms:
                exact_form = str(value)
    except (AttributeError, TypeError):
        exact_form = None
    return "approx", None, exact_form


def close(a, b, tol: str = CROSSCHECK_TOL) -> bool:
    a, b = mp.mpf(a), mp.mpf(b)
    if a == b:
        return True
    scale = max(abs(a), abs(b), mp.mpf(1))
    return abs(a - b) / scale <= mp.mpf(tol)


def reference(expr: str) -> dict:
    """Build one reference record; raises on non-real / undefined results."""
    value = sym_expr(expr)
    if value.is_real is False:
        raise ValueError("non-real result: %s -> %s" % (expr, value))
    if value.has(sp.zoo, sp.nan, sp.oo, -sp.oo):
        raise ValueError("undefined result: %s -> %s" % (expr, value))
    kind, exact, exact_form = classify(value)
    mval = mp_value(expr)

    if kind == "exact_zero":
        expected = "0"
    elif exact is not None:
        expected = exact
    else:
        expected = fmt(mval, REF_SIG)

    if kind == "exact_zero":
        display30 = "0"
    elif kind == "exact_integer" and len(expected.lstrip("-")) <= DISPLAY_SIG:
        display30 = expected
    else:
        display30 = fmt(mval, DISPLAY_SIG, strip_zeros=True)

    sym_numeric = sp.N(value, SYM_DPS)
    sym_float = mp.mpf(str(sym_numeric))
    if not close(mval, sym_float):
        raise ValueError("mpmath/sympy disagree: %s mp=%s sym=%s"
                         % (expr, fmt(mval, REF_SIG), sym_float))

    if kind == "exact_zero":
        compare = {"mode": "absolute", "tolerance": "1e-38"}
    else:
        compare = {"mode": "relative", "tolerance": "1e-38"}

    return {
        "expected": expected,
        "expected_kind": kind,
        "expected_sig_digits": REF_SIG,
        "expected_display_30": display30,
        "expected_exact_form": exact_form,
        "compare": compare,
        "_mp_value": mval,
        "_sym_value": value,
    }
