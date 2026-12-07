#!/usr/bin/env python3
"""Compare the bounded exact integer program against Python integers."""
import ctypes
import hashlib
from fractions import Fraction
from decimal import Decimal, localcontext
import importlib.util
import math
from pathlib import Path
import subprocess
import sys
import tempfile
import urllib.request

if hasattr(sys, 'set_int_max_str_digits'):
    sys.set_int_max_str_digits(0)
spec = importlib.util.spec_from_file_location('power', Path(__file__).with_name('verify_libbf_power.py'))
power = importlib.util.module_from_spec(spec)
spec.loader.exec_module(power)

with tempfile.TemporaryDirectory(prefix='papercalc-compound-integer-') as directory:
    work = Path(directory)
    archive = work / 'source.tar.gz'
    urllib.request.urlretrieve(power.URL, archive)
    if hashlib.sha256(archive.read_bytes()).hexdigest() != power.SHA256:
        raise SystemExit('libbf archive checksum mismatch')
    subprocess.run(['tar', '-xzf', str(archive), '-C', str(work), '--strip-components=1'], check=True)
    library = work / 'bridge.so'
    subprocess.run(['cc', '-shared', '-fPIC', '-O2', '-I', str(work), '-I', str(power.ROOT / 'Sources/LibBFBridge/include'), str(power.ROOT / 'Sources/LibBFBridge/LibBFBridge.c'), str(work / 'libbf.c'), str(work / 'cutils.c'), '-lm', '-o', str(library)], check=True)
    calculate = ctypes.CDLL(str(library)).papercalc_libbf_integer_program
    calculate.argtypes = [ctypes.c_char_p, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
    calculate.restype = ctypes.c_int
    failures = []
    def check(program, expected, status=0, capacity=24000):
        output = ctypes.create_string_buffer(capacity)
        actual_status = calculate(program.encode(), output, len(output))
        if actual_status != status or (not status and output.value.decode() != str(expected)):
            failures.append((program, actual_status, status))
    count = 0
    for base in range(-20, 21):
        for exponent in range(51):
            literal = f'#{abs(base)}' + (',N' if base < 0 else '')
            check(f'{literal},#{exponent},P,#1,+', base ** exponent + 1)
            count += 1
    for n in range(1001):
        check(f'#{n},F,#1,+', math.factorial(n) + 1)
        count += 1
    for n in range(101):
        for r in range(n + 1):
            for operation, expected in [('K', math.comb(n, r)), ('Q', math.perm(n, r))]:
                check(f'#{n},#{r},{operation},#1,+', expected + 1)
                count += 1
    for n, r in [(1000, 0), (1000, 1), (1000, 500), (1000, 1000)]:
        for operation, expected in [('K', math.comb(n, r)), ('Q', math.perm(n, r))]:
            check(f'#{n},#{r},{operation},#1,+', expected + 1)
            count += 1
    for n in [21, 30, 100, 500, 1000]:
        for dividend_sign in (1, -1):
            for divisor in list(range(-30, 0)) + list(range(1, 31)):
                dividend = math.factorial(n) + 1
                dividend_token = f'#{n},F,#1,+' + (',N' if dividend_sign < 0 else '')
                divisor_token = f'#{abs(divisor)}' + (',N' if divisor < 0 else '')
                check(f'{dividend_token},{divisor_token},M', (dividend * dividend_sign) % abs(divisor))
                count += 1
    for n in range(1001):
        check(f'#{n},F,N,A,#1,+', math.factorial(n) + 1)
        count += 1
    check('#0,N,A', 0)
    check('A', None, -1)
    check('#1,#0,M', None, -5)
    check('#10,#1000,P,#1,+,#10,#1000,P,-', 1)
    check('#12,#3,/', 4)
    check('#5,#2,/', None, -8)
    check('#1,#0,/', None, -5)
    check('#1,N,F', None, -6)
    check('#2,#1000,P,#1000,P', None, -7)
    check('#2,#100,P', None, -4, 2)
    check('#1,', None, -1)
    boundary = '#2,#1000,P,#65,P,#2,#535,P,*'
    check(boundary, 2 ** 65535)
    check(boundary + ',#1,*', 2 ** 65535)
    check(boundary + ',N,#1,*', -(2 ** 65535))
    check(boundary + ',#1,P', 2 ** 65535)
    check(boundary + ',#0,*', 0)
    check(boundary + ',#2,*', None, -7)
    check('#2,#1000,P,#65,P,#2,#536,P,*', None, -7)
    ratio = ctypes.CDLL(str(library)).papercalc_libbf_integer_ratio
    ratio.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
    ratio.restype = ctypes.c_int
    ratio_count = 0
    for n in range(0, 1001, 10):
        for offset in (-7, -1, 1, 7):
            for sign in (-1, 1):
                numerator = sign * (math.factorial(n) + offset)
                for denominator in (-30030, -7, 2, 30030):
                    output = ctypes.create_string_buffer(40000)
                    status = ratio(str(numerator).encode(), str(denominator).encode(), output, len(output))
                    expected = str(Fraction(numerator, denominator))
                    if status or output.value.decode() != expected:
                        failures.append(('ratio', n, offset, sign, denominator, status))
                    ratio_count += 1
    for numerator, denominator, expected in [(b'1', b'0', -5), (b'1.5', b'2', -2), (b'1', b'2e1', -2)]:
        output = ctypes.create_string_buffer(40000)
        if ratio(numerator, denominator, output, len(output)) != expected:
            failures.append(('ratio invalid input', numerator, denominator))
    print(f'libbf exact ratios: {ratio_count} Python Fraction references and 3 invalid cases')
    ratio_decimal = ctypes.CDLL(str(library)).papercalc_libbf_integer_ratio_decimal
    ratio_decimal.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint32, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
    ratio_decimal.restype = ctypes.c_int
    decimal_count = 0
    with localcontext() as context:
        context.prec = 40
        for n in range(0, 1001, 10):
            for offset in (-1, 1):
                for sign in (-1, 1):
                    for denominator in (-30030, -7, 2, 30030):
                        numerator = sign * (math.factorial(n) + offset)
                        output = ctypes.create_string_buffer(8192)
                        status = ratio_decimal(str(numerator).encode(), str(denominator).encode(), 40, output, len(output))
                        expected = Decimal(numerator) / Decimal(denominator)
                        if status or Decimal(output.value.decode()) != expected:
                            failures.append(('ratio decimal', n, offset, sign, denominator, status))
                        decimal_count += 1
        for numerator, denominator in [(1, 10**1000 + 1), (10**1000 + 1, 7), (-1, 10**1000 + 1)]:
            output = ctypes.create_string_buffer(8192)
            status = ratio_decimal(str(numerator).encode(), str(denominator).encode(), 40, output, len(output))
            if status or Decimal(output.value.decode()) != Decimal(numerator) / Decimal(denominator):
                failures.append(('ratio decimal extreme', status))
            decimal_count += 1
    print(f'libbf decimal ratios: {decimal_count} Decimal references')

    for failure in failures[:10]: print('integer program mismatch:', failure)
    print(f'libbf compound integers: {count} references and 18 boundary cases; {len(failures)} failures')
    if failures: raise SystemExit(1)
