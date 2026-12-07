#!/usr/bin/env python3
"""Generate exact references independently using powers and factorials."""
import json
import math
from fractions import Fraction
from pathlib import Path

scales = [Fraction(-2), Fraction(-1), Fraction(-1, 2), Fraction(0), Fraction(1, 2), Fraction(1), Fraction(2)]
orders = [0, 1, 2, 3, 5, 8, 12, 13, 14, 15, 16]
cases = []
for kind, degrees in [("exp", False), ("sin", False), ("cos", False), ("sin", True), ("cos", True)]:
    for scale in scales:
        for order in orders:
            terms = []
            for n in range(order + 1):
                if kind == "sin" and n % 2 == 0 or kind == "cos" and n % 2 == 1:
                    continue
                coefficient = scale**n / math.factorial(n)
                if kind != "exp" and n // 2 % 2:
                    coefficient = -coefficient
                if not coefficient:
                    continue
                negative = coefficient < 0
                magnitude = str(abs(coefficient))
                if degrees and n:
                    angle = "π/180" if n == 1 else f"(π/180)^{n}"
                    if magnitude == "1":
                        magnitude = angle
                    elif magnitude.startswith("1/"):
                        magnitude = f"{angle}/{magnitude[2:]}"
                    else:
                        magnitude = f"{magnitude}×{angle}"
                variable = "x" if n == 1 else f"x^{n}"
                body = magnitude if n == 0 else variable if magnitude == "1" else f"({magnitude})×{variable}"
                terms.append(("-" if negative else "") + body if not terms else (" - " if negative else " + ") + body)
            expected = ("".join(terms) or "0") + f" + O(x^{order + 1})"
            cases.append({"kind": kind, "degrees": degrees, "numerator": scale.numerator,
                          "denominator": scale.denominator, "order": order, "expected": expected})
path = Path(__file__).with_name("maclaurin-reference.json")
path.write_text(json.dumps({"schema": "papercalc.maclaurin-reference/1", "cases": cases}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"Wrote {len(cases)} exact references to {path}")
