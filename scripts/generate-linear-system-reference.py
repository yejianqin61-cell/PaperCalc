#!/usr/bin/env python3
"""Generate the deterministic three-variable reference fixture on stdout."""
import json
import random
from fractions import Fraction

rng = random.Random(141)


def determinant(a):
    return (a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1])
            - a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0])
            + a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0]))


cases = []
for _ in range(100):
    while True:
        rows = [[rng.randint(-3, 3) for _ in range(4)] for _ in range(3)]
        d = determinant([r[:3] for r in rows])
        if d:
            break
    values = []
    for column in range(3):
        replaced = [[r[3] if j == column else r[j] for j in range(3)] for r in rows]
        values.append(str(Fraction(determinant(replaced), d)))
    cases.append({'rows': rows, 'kind': 'unique', 'values': values})

for kind in ['infinite', 'inconsistent']:
    for _ in range(100):
        while True:
            a = [rng.randint(-3, 3) for _ in range(4)]
            b = [rng.randint(-3, 3) for _ in range(4)]
            if any(a[i] * b[j] - a[j] * b[i] for i in range(3) for j in range(i + 1, 3)):
                break
        u, v = rng.choice([-2, -1, 1, 2]), rng.choice([-2, -1, 1, 2])
        c = [u * a[i] + v * b[i] for i in range(4)]
        if kind == 'inconsistent':
            c[3] += 1
        cases.append({'rows': [a, b, c], 'kind': kind, 'values': []})

print('{"seed":141,"method":"Cramer and independent row construction","cases":[')
print(',\n'.join(json.dumps(case, ensure_ascii=False, separators=(',', ':')) for case in cases))
print(']}')
