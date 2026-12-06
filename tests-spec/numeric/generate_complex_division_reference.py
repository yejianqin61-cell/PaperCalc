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
            cases.append({"a": str(a * scale), "b": str(b * scale), "c": str(c * scale),
                          "d": str(d * scale), "real": str(real), "imaginary": str(imaginary)})

Path(__file__).with_name("complex-division-reference.json").write_text(
    json.dumps({"schema": "papercalc.complex-division-reference/1", "cases": cases}, indent=2) + "\n",
    encoding="utf-8",
)
