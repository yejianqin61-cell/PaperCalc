#!/usr/bin/env python3
"""Generate trigonometric integral references from 60-digit antiderivatives."""
import json
from pathlib import Path
import mpmath as mp

mp.mp.dps = 60
cases = []
for i in range(80):
    a = ((i * 997) % 19001) - 9500
    width = ((i * 67) % 401) - 200
    b = a + width
    degrees = i % 2 == 0
    name = "sin" if (i // 2) % 2 == 0 else "cos"
    factor = mp.pi / 180 if degrees else mp.mpf(1)
    if name == "sin":
        value = (mp.cos(a * factor) - mp.cos(b * factor)) / factor
    else:
        value = (mp.sin(b * factor) - mp.sin(a * factor)) / factor
    cases.append({"name": name, "lower": str(a), "upper": str(b), "degrees": degrees, "expected": mp.nstr(value, 50)})

Path(__file__).with_name("trig-integral-reference.json").write_text(
    json.dumps({"schema": "papercalc.trig-integral-reference/1", "cases": cases}, indent=2) + "\n"
)
