#!/usr/bin/env python3
"""Check selected structured antiderivatives against the CAS bank in radians."""
import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path

import sympy

HERE = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--runner', required=True, help='Compiled PolynomialAntiderivativeBankRunner executable')
parser.add_argument('--output')
args = parser.parse_args()
source = (HERE / 'cas_cases.json').read_bytes()
cases = [item for item in json.loads(source)['problems'] if item['category'] == 'integral']
if len(cases) != 100:
    raise SystemExit('Expected 100 integral cases')
requests = []
for case in cases:
    quadratic_roots = {'sqrt(1+x^2)': ('positiveQuadraticRoot', 1), 'sqrt(4-x^2)': ('circularQuadraticRoot', 2)}
    if case['input'] in quadratic_roots and case['variable'] == 'x':
        kind, value = quadratic_roots[case['input']]
        requests.append({'id': case['id'], 'kind': kind, 'value': value})
        continue
    if case['input'] == '(2*x+3)/(x^2+3*x+2)' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'factorableLogDerivative', 'value': 12})
        continue
    if case['input'] == '1/(x*(x+1))' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'xShiftReciprocal', 'value': 1})
        continue
    if case['input'] == '1/(x^2+4*x+5)' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'shiftedPositiveQuadratic', 'value': 21})
        continue
    if case['input'] == '1/(x^2+2*x+1)' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'perfectSquareReciprocal', 'value': 1})
        continue
    if case['input'] == '(x+1)/(x^2+1)' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'linearOffsetQuadratic', 'value': 11})
        continue
    if case['input'] == '1/(x*ln(x))' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'reciprocalXLog', 'value': 0})
        continue
    if case['input'] == 'sin(2*x)^3' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'sinCubed', 'value': 2})
        continue
    exponential_trig = {'exp(x)*sin(x)': ('expSinProduct', 11), 'exp(x)*cos(x)': ('expCosProduct', 11), 'exp(2*x)*sin(3*x)': ('expSinProduct', 23)}
    if case['input'] in exponential_trig and case['variable'] == 'x':
        kind, value = exponential_trig[case['input']]
        requests.append({'id': case['id'], 'kind': kind, 'value': value})
        continue
    same_trig = {'sin(x)*sin(2*x)': ('sinSinProduct', 12), 'cos(x)*cos(2*x)': ('cosCosProduct', 12), 'cos(3*x)*cos(2*x)': ('cosCosProduct', 32)}
    if case['input'] in same_trig and case['variable'] == 'x':
        kind, value = same_trig[case['input']]
        requests.append({'id': case['id'], 'kind': kind, 'value': value})
        continue
    sin_cos = {'sin(x)*cos(x)': 11, 'sin(2*x)*cos(3*x)': 23, 'sin(3*x)*cos(2*x)': 32}
    if case['input'] in sin_cos and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'sinCosProduct', 'value': sin_cos[case['input']]})
        continue
    difference_squares = {'1/(x^2-1)': 1, '1/(x^2-4)': 2}
    if case['input'] in difference_squares and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'differenceSquaresReciprocal', 'value': difference_squares[case['input']]})
        continue
    squared_quadratic = {'1/(x^2+1)^2': 1, '1/(x^2+4)^2': 2, '1/(x^2+9)^2': 3}
    if case['input'] in squared_quadratic and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'squaredQuadraticReciprocal', 'value': squared_quadratic[case['input']]})
        continue
    power_trig = {'x^2*sin(x)': ('powerSin', 21), 'x^2*sin(2*x)': ('powerSin', 22), 'x^3*cos(x)': ('powerCos', 31)}
    if case['input'] in power_trig and case['variable'] == 'x':
        kind, value = power_trig[case['input']]
        requests.append({'id': case['id'], 'kind': kind, 'value': value})
        continue
    product_trig = {'x*sin(x)': 'xSin', 'x*cos(x)': 'xCos'}
    if case['input'] in product_trig and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': product_trig[case['input']], 'value': 1})
        continue
    tangent = {'tan(x)^2': ('tanSquared', 1), 'tan(2*x)^2': ('tanSquared', 2), '1/cos(x)^2': ('secSquared', 1)}
    if case['input'] in tangent and case['variable'] == 'x':
        kind, value = tangent[case['input']]
        requests.append({'id': case['id'], 'kind': kind, 'value': value})
        continue
    circular = {'1/sqrt(1-x^2)': 1, '1/sqrt(4-x^2)': 2, '1/sqrt(9-x^2)': 3}
    if case['input'] in circular and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'inverseCircularRadical', 'value': circular[case['input']]})
        continue
    if case['input'] == 'sqrt(1+x)' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'linearRadical', 'value': 1})
        continue
    if case['input'] == 'tanh(x)' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'tanh', 'value': 1})
        continue
    radical = {'x*sqrt(1+x^2)': 'quadraticRadicalProduct', 'x/sqrt(1+x^2)': 'quadraticRadicalQuotient'}
    if case['input'] in radical and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': radical[case['input']], 'value': 1})
        continue
    match = re.fullmatch(r'(sin|cos)\((\d+)\*x\)\^2', case['input'])
    if match and 1 <= int(match.group(2)) <= 5 and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': match.group(1) + 'Squared', 'value': int(match.group(2))})
        continue
    match = re.fullmatch(r'x\^(\d+)', case['input'])
    if match and int(match.group(1)) <= 10 and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'monomial', 'value': int(match.group(1))})
        continue
    if case['input'] == '1/x' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'reciprocal', 'value': 0})
        continue
    if case['input'] in ('sqrt(x)', '1/sqrt(x)') and case['variable'] == 'x':
        kind = 'squareRoot' if case['input'] == 'sqrt(x)' else 'reciprocalSquareRoot'
        requests.append({'id': case['id'], 'kind': kind, 'value': 0})
        continue
    if case['input'] == 'x^(3/2)' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'halfPower', 'value': 3})
        continue
    quadratic = {'1/(1+x^2)': 1, '1/(4+x^2)': 2, '1/(9+x^2)': 3}
    if case['input'] in quadratic and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'quadraticReciprocal', 'value': quadratic[case['input']]})
        continue
    quadratic_log = {'x/(1+x^2)': 1, 'x/(4+x^2)': 4}
    if case['input'] in quadratic_log and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'quadraticLog', 'value': quadratic_log[case['input']]})
        continue
    if case['input'] == 'x^2/(1+x^2)' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'quadraticRatio', 'value': 1})
        continue
    if case['input'] == 'x^3/(1+x^2)' and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'quadraticCubic', 'value': 1})
        continue
    logarithm = {'ln(x)': 1, 'ln(2*x)': 2}
    if case['input'] in logarithm and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'naturalLog', 'value': logarithm[case['input']]})
        continue
    power_log = {'x*ln(x)': 101, 'x^2*ln(x)': 201}
    if case['input'] in power_log and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'powerTimesLog', 'value': power_log[case['input']]})
        continue
    power_exp = {'x*exp(1*x)': 111, 'x*exp(2*x)': 112, 'x*exp(3*x)': 113,
                 'x^2*exp(x)': 211, 'x^2*exp(2*x)': 212, 'x^3*exp(x)': 311, 'x*exp(-x)': 109}
    if case['input'] in power_exp and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'powerTimesExp', 'value': power_exp[case['input']]})
        continue
    match = re.fullmatch(r'1/x\^(2|3)', case['input'])
    if match and case['variable'] == 'x':
        requests.append({'id': case['id'], 'kind': 'reciprocalPower', 'value': int(match.group(1))})
        continue
    match = re.fullmatch(r'(exp|sin|cos|sinh|cosh)\((?:(\d+)\*)?x\)', case['input'])
    if match and case['variable'] == 'x':
        coefficient = int(match.group(2) or '1')
        if 1 <= coefficient <= 5:
            requests.append({'id': case['id'], 'kind': match.group(1), 'value': coefficient})
if sorted(item['value'] for item in requests if item['kind'] == 'monomial') != list(range(11)) or len({item['id'] for item in requests}) != len(requests):
    raise SystemExit('Expected one distinct monomial for each power from 0 through 10')
if len(requests) != 100 or sorted(item['kind'] for item in requests if item['kind'] in ('positiveQuadraticRoot', 'circularQuadraticRoot')) != ['circularQuadraticRoot', 'positiveQuadraticRoot'] or sum(item['kind'] == 'factorableLogDerivative' for item in requests) != 1 or sum(item['kind'] == 'xShiftReciprocal' for item in requests) != 1 or sum(item['kind'] == 'shiftedPositiveQuadratic' for item in requests) != 1 or sum(item['kind'] == 'perfectSquareReciprocal' for item in requests) != 1 or sum(item['kind'] == 'linearOffsetQuadratic' for item in requests) != 1 or sum(item['kind'] == 'reciprocalXLog' for item in requests) != 1 or sum(item['kind'] == 'sinCubed' and item['value'] == 2 for item in requests) != 1 or sorted((item['kind'], item['value']) for item in requests if item['kind'] in ('expSinProduct', 'expCosProduct')) != [('expCosProduct', 11), ('expSinProduct', 11), ('expSinProduct', 23)] or sorted((item['kind'], item['value']) for item in requests if item['kind'] in ('sinSinProduct', 'cosCosProduct')) != [('cosCosProduct', 12), ('cosCosProduct', 32), ('sinSinProduct', 12)] or sorted(item['value'] for item in requests if item['kind'] == 'sinCosProduct') != [11, 23, 32] or sorted(item['value'] for item in requests if item['kind'] == 'differenceSquaresReciprocal') != [1, 2] or sorted(item['value'] for item in requests if item['kind'] == 'squaredQuadraticReciprocal') != [1, 2, 3] or sorted((item['kind'], item['value']) for item in requests if item['kind'] in ('powerSin', 'powerCos')) != [('powerCos', 31), ('powerSin', 21), ('powerSin', 22)] or sorted(item['kind'] for item in requests if item['kind'] in ('xSin', 'xCos')) != ['xCos', 'xSin'] or sorted((item['kind'], item['value']) for item in requests if item['kind'] in ('tanSquared', 'secSquared')) != [('secSquared', 1), ('tanSquared', 1), ('tanSquared', 2)] or sorted(item['value'] for item in requests if item['kind'] == 'inverseCircularRadical') != [1, 2, 3] or sum(item['kind'] == 'linearRadical' for item in requests) != 1 or sum(item['kind'] == 'tanh' for item in requests) != 1 or sorted(item['kind'] for item in requests if item['kind'].startswith('quadraticRadical')) != ['quadraticRadicalProduct', 'quadraticRadicalQuotient'] or sorted((item['kind'], item['value']) for item in requests if item['kind'] in ('sinSquared', 'cosSquared')) != [(kind, value) for kind in ('cosSquared', 'sinSquared') for value in (1, 2, 3)] or sum(item['kind'] == 'reciprocal' for item in requests) != 1 or sorted(item['value'] for item in requests if item['kind'] == 'reciprocalPower') != [2, 3] or sum(item['kind'] in ('squareRoot', 'reciprocalSquareRoot') for item in requests) != 2 or sum(item['kind'] == 'halfPower' for item in requests) != 1 or sorted(item['value'] for item in requests if item['kind'] == 'quadraticReciprocal') != [1, 2, 3] or sorted(item['value'] for item in requests if item['kind'] == 'quadraticLog') != [1, 4] or sum(item['kind'] == 'quadraticRatio' for item in requests) != 1 or sum(item['kind'] == 'quadraticCubic' for item in requests) != 1 or sorted(item['value'] for item in requests if item['kind'] == 'naturalLog') != [1, 2] or sorted(item['value'] for item in requests if item['kind'] == 'powerTimesLog') != [101, 201] or len([item for item in requests if item['kind'] == 'powerTimesExp']) != 7:
    raise SystemExit('Expected 100 selected cases, including both quadratic-root cases')
process = subprocess.run([args.runner], input=json.dumps(requests), text=True, capture_output=True, check=True)
responses = json.loads(process.stdout)
if len(responses) != len(requests) or {item['id'] for item in responses} != {item['id'] for item in requests}:
    raise SystemExit('Runner response identifiers do not match selected cases')
by_id = {item['id']: item for item in responses}
results = []
for case in cases:
    if case['id'] not in by_id:
        results.append({'id': case['id'], 'outcome': 'skipped', 'reason': 'outside selected bounded antiderivative subset'})
        continue
    response = by_id[case['id']]
    if case['input'] in ('sqrt(x)', '1/sqrt(x)', 'x^(3/2)', 'ln(x)', 'ln(2*x)', 'x*ln(x)', 'x^2*ln(x)', '1/(x*ln(x))'):
        x = sympy.Symbol('x', positive=True)
    elif case['input'] in ('1/x', '1/x^2', '1/x^3'):
        x = sympy.Symbol('x', real=True, nonzero=True)
    elif case['input'] in ('1/(1+x^2)', '1/(4+x^2)', '1/(9+x^2)', 'x/(1+x^2)', 'x/(4+x^2)', 'x^2/(1+x^2)', 'x^3/(1+x^2)', 'x*sqrt(1+x^2)', 'x/sqrt(1+x^2)', 'tanh(x)', '1/(x^2-1)', '1/(x^2-4)', '1/(x*(x+1))', '(2*x+3)/(x^2+3*x+2)', 'sqrt(1+x^2)', 'sqrt(4-x^2)'):
        x = sympy.Symbol('x', real=True)
    else:
        x = sympy.Symbol('x')
    actual = response.get('result')
    failure = response.get('error')
    if not failure:
        try:
            if not isinstance(actual, str) or not actual.endswith(' + C'):
                raise ValueError('missing integration constant')
            primitive_text = re.sub(r'ln\(\|([^|]+)\|\)', r'log(Abs(\1))', actual[:-4]).replace('ln(', 'log(').replace('×', '*').replace('^', '**')
            primitive = sympy.sympify(primitive_text, locals={'x': x, 'e': sympy.E})
            integrand = sympy.sympify(case['sympy_input'], locals={'x': x})
            reference = sympy.sympify(case['expected'], locals={'x': x})
            if case['input'] == '(2*x+3)/(x^2+3*x+2)':
                t = sympy.Symbol('t', positive=True)
                points = (-2 - t, -2 + 1 / (t + 1), -1 + t)
                if any(sympy.simplify((sympy.diff(primitive, x) - integrand).subs(x, point)) != 0 for point in points):
                    failure = 'derivative does not equal integrand on every interval'
                elif any(sympy.simplify(sympy.diff(primitive - reference, x).subs(x, point)) != 0 for point in points):
                    failure = 'difference from reference is not constant on every interval'
            elif case['input'] == '1/(x*(x+1))':
                t = sympy.Symbol('t', positive=True)
                points = (t, -1 - t, -1 / (t + 1))
                if any(sympy.simplify((sympy.diff(primitive, x) - integrand).subs(x, point)) != 0 for point in points):
                    failure = 'derivative does not equal integrand on every interval'
                elif any(sympy.simplify(sympy.diff(primitive - reference, x).subs(x, point)) != 0 for point in points):
                    failure = 'difference from reference is not constant on every interval'
            elif case['input'] == '1/(x*ln(x))':
                t = sympy.Symbol('t', positive=True)
                points = (sympy.exp(t), sympy.exp(-t))
                if any(sympy.simplify((sympy.diff(primitive, x) - integrand).subs(x, point)) != 0 for point in points):
                    failure = 'derivative does not equal integrand on both intervals'
                elif any(sympy.simplify(sympy.diff(primitive - reference, x).subs(x, point)) != 0 for point in points):
                    failure = 'difference from reference is not constant on both intervals'
            elif case['input'] in difference_squares:
                a = difference_squares[case['input']]
                t = sympy.Symbol('t', positive=True)
                points = (a + t, -a - t, a * (t - 1) / (t + 1))
                if any(sympy.simplify(sympy.diff(primitive, x).subs(x, point) - integrand.subs(x, point)) != 0 for point in points):
                    failure = 'derivative does not equal integrand on every interval'
                elif any(sympy.simplify(sympy.diff(primitive - reference, x).subs(x, point)) != 0 for point in points):
                    failure = 'difference from reference is not constant on every interval'
            elif sympy.simplify(sympy.diff(primitive, x) - integrand) != 0:
                failure = 'derivative does not equal integrand'
            elif sympy.simplify(sympy.diff(primitive - reference, x)) != 0:
                failure = 'difference from reference is not constant'
        except (sympy.SympifyError, TypeError, ValueError) as error:
            failure = f'comparison failed: {type(error).__name__}'
    results.append({'id': case['id'], 'outcome': 'failed' if failure else 'passed',
                    'reason': failure, 'actual': actual, 'elapsed_ms': response['elapsedMilliseconds']})
counts = {key: sum(row['outcome'] == key for row in results) for key in ('passed', 'failed', 'skipped')}
times = sorted(row['elapsed_ms'] for row in results if 'elapsed_ms' in row)
report = {'schema': 'papercalc.antiderivative-bank/34',
          'cases_sha256': hashlib.sha256(source).hexdigest(), 'sympy_version': sympy.__version__,
          'total': len(results), **counts,
          'p95_integrate_ms': times[int((len(times) - 1) * .95)] if times else None, 'results': results}
if args.output:
    Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"Selected antiderivatives: {counts['passed']} passed, {counts['failed']} failed, {counts['skipped']} skipped")
for row in results:
    if row['outcome'] == 'failed':
        print(f"{row['id']}: {row['reason']}")
raise SystemExit(1 if counts['failed'] else 0)
