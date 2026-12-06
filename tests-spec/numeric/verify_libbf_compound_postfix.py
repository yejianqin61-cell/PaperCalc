#!/usr/bin/env python3
"""Compare compound factorial and percentages against independent references."""
import ctypes
from decimal import Decimal, localcontext
import hashlib
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import urllib.request
import mpmath

spec = importlib.util.spec_from_file_location("verify_libbf_power", Path(__file__).with_name("verify_libbf_power.py"))
power = importlib.util.module_from_spec(spec)
spec.loader.exec_module(power)

with tempfile.TemporaryDirectory(prefix="papercalc-compound-postfix-") as directory:
    work = Path(directory)
    archive = work / "source.tar.gz"
    urllib.request.urlretrieve(power.URL, archive)
    if hashlib.sha256(archive.read_bytes()).hexdigest() != power.SHA256:
        raise SystemExit("libbf archive checksum mismatch")
    subprocess.run(["tar", "-xzf", str(archive), "-C", str(work), "--strip-components=1"], check=True)
    library = work / "bridge.so"
    subprocess.run(["cc", "-shared", "-fPIC", "-O2", "-I", str(work), "-I", str(power.ROOT / "Sources/LibBFBridge/include"), str(power.ROOT / "Sources/LibBFBridge/LibBFBridge.c"), str(work / "libbf.c"), str(work / "cutils.c"), "-lm", "-o", str(library)], check=True)
    calculate = ctypes.CDLL(str(library)).papercalc_libbf_program
    calculate.argtypes = [ctypes.c_char_p, ctypes.c_uint32, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
    calculate.restype = ctypes.c_int
    failures, total = [], 0
    with localcontext() as context, mpmath.workdps(110):
        context.prec = 100
        for n in range(1001):
            program = f"#2,S,#{n},F,+"
            expected = Decimal(str(mpmath.sqrt(2) + mpmath.factorial(n)))
            output = ctypes.create_string_buffer(8192)
            status = calculate(program.encode(), 40, output, len(output))
            total += 1
            if status:
                failures.append((program, status)); continue
            actual = Decimal(output.value.decode())
            if abs((actual - expected) / expected) > Decimal("1e-38"):
                failures.append((program, str(actual), str(expected)))
        for n in range(2, 102):
            for percentage in range(-10, 11):
                sign = ",N" if percentage < 0 else ""
                program = f"#{n},S,#{abs(percentage)},#100,/{sign},*"
                expected = Decimal(str(mpmath.sqrt(n) * percentage / 100))
                output = ctypes.create_string_buffer(8192)
                status = calculate(program.encode(), 40, output, len(output))
                total += 1
                if status:
                    failures.append((program, status)); continue
                actual = Decimal(output.value.decode())
                error = abs(actual - expected)
                if expected: error /= abs(expected)
                if error > Decimal("1e-38"): failures.append((program, str(actual), str(expected)))
    for program, expected_status in ((b"#1,N,F", -6), (b"#1.5,F", -6), (b"#1001,F", -7), (b"#9999999999999999999999,F", -7)):
        output = ctypes.create_string_buffer(8192)
        status = calculate(program, 40, output, len(output))
        if status != expected_status: failures.append((program, status, expected_status))
    for failure in failures[:10]: print("compound postfix mismatch:", failure)
    print(f"libbf compound postfix: {total} references checked; {len(failures)} failures")
    if failures: raise SystemExit(1)
