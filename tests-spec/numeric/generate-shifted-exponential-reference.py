#!/usr/bin/env python3
"""Generate shifted exponential series references with exact rational arithmetic."""
import json
import math
from fractions import Fraction
from pathlib import Path

cases = []
for scale in [Fraction(-2), Fraction(-1, 2), Fraction(0), Fraction(2)]:
    for offset in [Fraction(-1), Fraction(-1, 2), Fraction(1, 2), Fraction(2)]:
        for order in [0, 1, 2, 5, 16]:
            terms = []
            factor = f"e^({offset})"
            for n in range(order + 1):
                coefficient = scale**n / math.factorial(n)
                if not coefficient:
                    continue
                magnitude = str(abs(coefficient))
                magnitude = factor if magnitude == "1" else f"{magnitude}×{factor}"
                variable = "x" if n == 1 else f"x^{n}"
                body = magnitude if n == 0 else f"({magnitude})×{variable}"
                terms.append(("-" if coefficient < 0 else "") + body if not terms else (" - " if coefficient < 0 else " + ") + body)
            expected = ("".join(terms) or "0") + f" + O(x^{order + 1})"
            cases.append({"scaleNumerator": scale.numerator, "scaleDenominator": scale.denominator,
                          "offsetNumerator": offset.numerator, "offsetDenominator": offset.denominator,
                          "order": order, "expected": expected})
path = Path(__file__).with_name("shifted-exponential-reference.json")
path.write_text(json.dumps({"schema": "papercalc.shifted-exponential-reference/1", "cases": cases}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"Wrote {len(cases)} exact references to {path}")
