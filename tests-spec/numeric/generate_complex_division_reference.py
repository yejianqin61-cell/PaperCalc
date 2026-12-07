#!/usr/bin/env python3
"""Generate exact complex division references from independent fractions."""
import json
from fractions import Fraction
from pathlib import Path

cases = []
for scale in [1_000_000_000, 1_000_000_001, 1_234_567_891, 3_000_000_000]:
    for a, b in [(1, 7), (6, 8), (-2, 5), (0, -3)]:
        for c, d in [(3, 4), (-3, 4), (5, 12), (3, -4)]:
            denominator = c * c + d * d
            real = Fraction(a * c + b * d, denominator)
            imaginary = Fraction(b * c - a * d, denominator)
            assert real * c - imaginary * d == a
            assert real * d + imaginary * c == b
            for scale_denominator in [1, 7, 21, 35]:
                values = [Fraction(component * scale, scale_denominator) for component in (a, b, c, d)]
                assert real * values[2] - imaginary * values[3] == values[0]
                assert real * values[3] + imaginary * values[2] == values[1]
                cases.append({"a": str(values[0]), "b": str(values[1]), "c": str(values[2]),
                              "d": str(values[3]), "real": str(real), "imaginary": str(imaginary)})

Path(__file__).with_name("complex-division-reference.json").write_text(
    json.dumps({"schema": "papercalc.complex-division-reference/1", "cases": cases}, indent=2) + "\n",
    encoding="utf-8",
)
