#!/usr/bin/env python3
"""Generate degree-mode references from the derivative cycle at quadrant angles."""
import json
import math
from fractions import Fraction
from pathlib import Path

cases = []
for name in ["sin", "cos"]:
    cycle = [0, 1, 0, -1] if name == "sin" else [1, 0, -1, 0]
    for offset in [-270, -180, -90, 90, 180, 270]:
        for scale in [Fraction(-2), Fraction(-1, 2), Fraction(0), Fraction(2)]:
            for order in [0, 1, 2, 5, 16]:
                terms = []
                for n in range(order + 1):
                    coefficient = scale**n * cycle[(offset // 90 + n) % 4] / math.factorial(n)
                    if not coefficient:
                        continue
                    magnitude = str(abs(coefficient))
                    if n:
                        angle = "π/180" if n == 1 else f"(π/180)^{n}"
                        if magnitude == "1":
                            magnitude = angle
                        elif magnitude.startswith("1/"):
                            magnitude = f"{angle}/{magnitude[2:]}"
                        else:
                            magnitude = f"{magnitude}×{angle}"
                    variable = "x" if n == 1 else f"x^{n}"
                    body = magnitude if n == 0 else f"({magnitude})×{variable}"
                    terms.append(("-" if coefficient < 0 else "") + body if not terms else (" - " if coefficient < 0 else " + ") + body)
                expected = ("".join(terms) or "0") + f" + O(x^{order + 1})"
                cases.append({"kind": name, "offset": offset, "numerator": scale.numerator,
                              "denominator": scale.denominator, "order": order, "expected": expected})
path = Path(__file__).with_name("quadrant-series-reference.json")
path.write_text(json.dumps({"schema": "papercalc.quadrant-series-reference/1", "cases": cases}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"Wrote {len(cases)} exact references to {path}")
