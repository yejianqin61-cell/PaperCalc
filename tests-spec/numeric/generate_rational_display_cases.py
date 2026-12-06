#!/usr/bin/env python3
"""Generate deterministic rational display cases using Decimal ROUND_HALF_UP."""
from decimal import Decimal, ROUND_HALF_UP, localcontext
from pathlib import Path
import json
import random

rng = random.Random(992026)
pairs = [(1, 3), (-1, 3), (1, 30000000000), (19999999999, 20000000000),
         (99999999999, 1), (12345678905, 1), (-12345678905, 1), (0, 1)]
pairs += [(rng.randrange(-10**18, 10**18), rng.randrange(1, 10**18)) for _ in range(200)]
rows = []
for numerator, denominator in pairs:
    for digits in (10, 20, 30):
        with localcontext() as context:
            context.prec = digits
            context.rounding = ROUND_HALF_UP
            result = Decimal(numerator) / Decimal(denominator)
        text = format(result, "f")
        if "." in text:
            text = text.rstrip("0").rstrip(".")
        rows.append({"numerator": str(numerator), "denominator": str(denominator),
                     "digits": digits, "expected": text})
output = Path(__file__).with_name("rational-display-reference.json")
output.write_text(json.dumps(rows, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
print(f"wrote {len(rows)} cases to {output}")
