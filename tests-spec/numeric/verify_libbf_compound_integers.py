#!/usr/bin/env python3
"""Compare the bounded exact integer program against Python integers."""
import ctypes
import hashlib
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
    for failure in failures[:10]: print('integer program mismatch:', failure)
    print(f'libbf compound integers: {count} references and 18 boundary cases; {len(failures)} failures')
    if failures: raise SystemExit(1)
