#!/usr/bin/env python3
"""Check higher-degree reduction with independent exact rational samples."""
import argparse
import ast
import json
import subprocess
from fractions import Fraction

parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True)
args = parser.parse_args()

def multiply(a, b):
    result = [Fraction(0)] * (len(a) + len(b) - 1)
    for i, left in enumerate(a):
        for j, right in enumerate(b): result[i + j] += Fraction(left) * Fraction(right)
    return result

def evaluate(node, x):
    if isinstance(node, ast.Expression): return evaluate(node.body, x)
    if isinstance(node, ast.Constant) and type(node.value) is int: return Fraction(node.value)
    if isinstance(node, ast.Name) and node.id == 'x': return x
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

def polynomial(coefficients, x):
    return sum((Fraction(value) * x**i for i, value in enumerate(coefficients)), Fraction(0))

def parse(text):
    return ast.parse(text.replace('×', '*').replace('^', '**'), mode='eval')

requests, expected = [], {}
quotients = [[0], [1], [-2, 1], [Fraction(1, 2), 0, 1]]
for a in [-2, -1, 0, 1, 2]:
    for b in [-2, -1, 0, 1, 2]:
        common, other = [-a, 1], [-b, 1]
        denominator = multiply(common, other)
        for quotient in quotients + [None]:
            numerator = [Fraction(1)] if quotient is None else multiply(common, quotient)
            identifier = str(len(requests))
            requests.append({'id': identifier, 'numerator': list(map(str, numerator)), 'denominator': list(map(str, denominator))})
            expected[identifier] = (numerator, denominator, quotient is not None)

points = [Fraction(-3), Fraction(-1), Fraction(0), Fraction(1), Fraction(2), Fraction(3), Fraction(1, 2), Fraction(2, 3)]
def check(row):
    numerator, denominator, reducible = expected[row['id']]
    if not reducible:
        if not row.get('error'): raise ValueError('coprime input was accepted')
        return
    if row.get('error'): raise ValueError('reducible input was rejected')
    expression, condition = parse(row['expression']), parse(row['originalDenominator'])
    checked = 0
    for x in points:
        original_denominator = polynomial(denominator, x)
        if evaluate(condition, x) != original_denominator: raise ValueError('original denominator changed')
        if original_denominator != 0:
            if evaluate(expression, x) != polynomial(numerator, x) / original_denominator:
                raise ValueError('reduced expression changed')
            checked += 1
    if checked < 2: raise ValueError('insufficient valid sample points')

process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(expected) or {row['id'] for row in responses} != set(expected):
    raise SystemExit('Runner response identifiers do not match requests')
for row in responses:
    try: check(row)
    except (ValueError, KeyError, TypeError, SyntaxError, ZeroDivisionError) as error:
        raise SystemExit(f"Case {row['id']}: {error}") from error
sample = next(row for row in responses if expected[row['id']][2] and row['expression'] != '0')
for key, value in [('expression', '0'), ('originalDenominator', '1')]:
    altered = dict(sample, **{key: value})
    try: check(altered)
    except (ValueError, KeyError, TypeError, SyntaxError, ZeroDivisionError): pass
    else: raise SystemExit(f'Mutated {key} was not rejected')
print(f'Exact rational samples: {len(expected)} cases passed (100 reducible, 25 rejected); 2 mutations rejected')
