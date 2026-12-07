#!/usr/bin/env python3
"""Check a bounded set of cancellations with independent exact rational arithmetic."""
import argparse
import ast
import json
import subprocess
from fractions import Fraction

parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True)
args = parser.parse_args()

# Coefficients are ascending; include signed and fractional leading coefficients.
denominators = [[-2, 1], [1, 2], [0, 1], [3, -2], [Fraction(1, 2), Fraction(3, 2)]]
quotients = [[0], [1], [-2], [1, 1], [-2, Fraction(1, 2), 1], [1, -1, 0, 1]]
requests, expected = [], {}
for d in denominators:
    for q in quotients:
        top = [Fraction(0)] * (len(q) + 1)
        for i, coefficient in enumerate(q):
            for j, factor in enumerate(d):
                top[i+j] += coefficient * factor
        for divisible in (True, False):
            numerator = top.copy()
            if not divisible:
                numerator[0] += 1
            identifier = str(len(requests))
            requests.append({'id': identifier, 'numerator': list(map(str, numerator)),
                             'denominator': list(map(str, d))})
            expected[identifier] = (d, q, divisible)


def evaluate(node, x):
    if isinstance(node, ast.Expression):
        return evaluate(node.body, x)
    if isinstance(node, ast.Constant) and type(node.value) is int:
        return Fraction(node.value)
    if isinstance(node, ast.Name) and node.id == 'x':
        return x
    if isinstance(node, ast.UnaryOp) and isinstance(node.op, (ast.USub, ast.UAdd)):
        value = evaluate(node.operand, x)
        return -value if isinstance(node.op, ast.USub) else value
    if isinstance(node, ast.BinOp):
        a, b = evaluate(node.left, x), evaluate(node.right, x)
        if isinstance(node.op, ast.Add): return a + b
        if isinstance(node.op, ast.Sub): return a - b
        if isinstance(node.op, ast.Mult): return a * b
        if isinstance(node.op, ast.Div): return a / b
        if isinstance(node.op, ast.Pow) and b.denominator == 1 and 0 <= b <= 16: return a ** int(b)
    raise ValueError('unsupported expression')


process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(expected) or {row['id'] for row in responses} != set(expected):
    raise SystemExit('Runner response identifiers do not match requests')
points = list(map(Fraction, [-3, -1, 0, 1, 2, 3])) + [Fraction(1, 2)]
for row in responses:
    d, q, divisible = expected[row['id']]
    if not divisible:
        if not row.get('error'):
            raise SystemExit(f"Non-divisible case {row['id']} was accepted")
        continue
    if row.get('error'):
        raise SystemExit(f"Case {row['id']} failed: {row['error']}")
    root = -Fraction(d[0]) / Fraction(d[1])
    if Fraction(row['excluded']) != root:
        raise SystemExit(f"Case {row['id']} has the wrong excluded point")
    tree = ast.parse(row['expression'].replace('×', '*').replace('^', '**'), mode='eval')
    for x in points:
        if x != root:
            wanted = sum((Fraction(coefficient) * x**i for i, coefficient in enumerate(q)), Fraction(0))
            if evaluate(tree, x) != wanted:
                raise SystemExit(f"Case {row['id']} has the wrong result at {x}")
print(f'Exact rational samples: {len(expected)} cases passed (30 divisible, 30 rejected)')
