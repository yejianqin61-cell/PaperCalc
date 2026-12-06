#!/usr/bin/env python3
"""Generate exact binomial references independently with Python integers/Fraction."""

import json
from fractions import Fraction
from math import comb
from pathlib import Path


def main() -> None:
    cases = []
    for n in range(31):
        probabilities = [Fraction(1, 2)]
        if n <= 12:
            probabilities = [Fraction(1, 4), Fraction(1, 3), Fraction(1, 2), Fraction(2, 3), Fraction(3, 4)]
        for p in probabilities:
            points = [comb(n, k) * p**k * (1 - p) ** (n - k) for k in range(n + 1)]
            assert sum(points) == 1 and all(0 <= value <= 1 for value in points)
            for k, point in enumerate(points):
                lower, upper = sum(points[: k + 1]), sum(points[k:])
                assert lower + upper - point == 1
                cases.append({"n": n, "k": k, "p": str(p), "point": str(point), "lower": str(lower), "upper": str(upper)})
    output = {"schema": "papercalc.binomial-reference/1", "cases": cases}
    Path(__file__).with_name("binomial-reference.json").write_text(json.dumps(output, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
