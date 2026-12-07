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

for i in range(120):
    a = ((i * 613) % 19001) - 9500
    b = a + ((i * 41) % 401) - 200
    k = i % 33 - 16
    phase_tenths = ((i * 31) % 1999) - 999
    phase = mp.mpf(phase_tenths) / 10
    degrees = i % 2 == 0
    name = "sin" if (i // 2) % 2 == 0 else "cos"
    unit = mp.pi / 180 if degrees else mp.mpf(1)
    factor, offset = k * unit, phase * unit
    if k == 0:
        value = (b - a) * (mp.sin(offset) if name == "sin" else mp.cos(offset))
    elif name == "sin":
        value = (mp.cos(a * factor + offset) - mp.cos(b * factor + offset)) / factor
    else:
        value = (mp.sin(b * factor + offset) - mp.sin(a * factor + offset)) / factor
    phase_text = ("-" if phase_tenths < 0 else "") + f"{abs(phase_tenths) // 10}.{abs(phase_tenths) % 10}"
    cases.append({"name": name, "lower": str(a), "upper": str(b), "degrees": degrees,
                  "coefficient": k, "phase": phase_text, "expected": mp.nstr(value, 50)})

Path(__file__).with_name("trig-integral-reference.json").write_text(
    json.dumps({"schema": "papercalc.trig-integral-reference/1", "cases": cases}, indent=2) + "\n"
)
