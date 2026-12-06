#!/usr/bin/env python3
"""Compare compound pi and e calculations with independent references."""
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

with tempfile.TemporaryDirectory(prefix="papercalc-compound-constants-") as directory:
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
        for numerator in range(-100, 101):
            for denominator in (1, 2, 3, 7):
                sign = ",N" if numerator < 0 else ""
                prefix = f"#{abs(numerator)}{sign},#{denominator},/,"
                factor = mpmath.mpf(numerator) / denominator
                cases = (("p,*,E,+", factor * mpmath.pi + mpmath.e),
                         ("p,*,E,-", factor * mpmath.pi - mpmath.e),
                         ("E,*,p,+", factor * mpmath.e + mpmath.pi))
                for suffix, value in cases:
                    program = prefix + suffix
                    output = ctypes.create_string_buffer(8192)
                    status = calculate(program.encode(), 40, output, len(output))
                    total += 1
                    if status:
                        failures.append((program, status)); continue
                    actual, expected = Decimal(output.value.decode()), Decimal(str(value))
                    error = abs(actual - expected)
                    if expected: error /= abs(expected)
                    if error > Decimal("1e-38"): failures.append((program, str(actual), str(expected)))
        for program, expected in ((b"p,#2,/,s", Decimal(1)), (b"E,L", Decimal(1))):
            output = ctypes.create_string_buffer(8192)
            status = calculate(program, 40, output, len(output))
            total += 1
            if status or abs(Decimal(output.value.decode()) - expected) > Decimal("1e-38"):
                failures.append((program, status, output.value))
    for failure in failures[:10]: print("compound constant mismatch:", failure)
    print(f"libbf compound constants: {total} references checked; {len(failures)} failures")
    if failures: raise SystemExit(1)
