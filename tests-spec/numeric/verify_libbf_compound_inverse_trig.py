#!/usr/bin/env python3
"""Compare compound inverse trigonometry against high-precision references."""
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

with tempfile.TemporaryDirectory(prefix="papercalc-compound-inverse-trig-") as directory:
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
        for numerator in range(-120, 121):
            for denominator in (10, 100):
                for degrees in (False, True):
                    for operation, function in enumerate((mpmath.asin, mpmath.acos, mpmath.atan)):
                        opcode = ("IJK" if degrees else "ijk")[operation]
                        sign = ",N" if numerator < 0 else ""
                        program = f"#{abs(numerator)}{sign},#{denominator},/,{opcode},#2,+"
                        output = ctypes.create_string_buffer(8192)
                        status = calculate(program.encode(), 40, output, len(output))
                        total += 1
                        if operation < 2 and abs(numerator) > denominator:
                            if not status: failures.append((program, "invalid accepted"))
                            continue
                        if status:
                            failures.append((program, status)); continue
                        value = function(mpmath.mpf(numerator) / denominator)
                        if degrees: value = value * 180 / mpmath.pi
                        reference = Decimal(str(value + 2))
                        actual = Decimal(output.value.decode())
                        error = abs(actual - reference)
                        if reference: error /= abs(reference)
                        if error > Decimal("1e-38"): failures.append((program, str(actual), str(reference)))
    with localcontext() as context, mpmath.workdps(110):
        context.prec = 100
        denominator = 10 ** 18
        for numerator in (denominator - 1, denominator, denominator + 1, -denominator + 1, -denominator, -denominator - 1):
            for degrees in (False, True):
                for operation, function in enumerate((mpmath.asin, mpmath.acos, mpmath.atan)):
                    opcode = ("IJK" if degrees else "ijk")[operation]
                    sign = ",N" if numerator < 0 else ""
                    program = f"#{abs(numerator)}{sign},#{denominator},/,{opcode},#2,+"
                    output = ctypes.create_string_buffer(8192)
                    status = calculate(program.encode(), 40, output, len(output))
                    total += 1
                    if operation < 2 and abs(numerator) > denominator:
                        if not status: failures.append((program, "invalid accepted"))
                        continue
                    if status:
                        failures.append((program, status)); continue
                    value = function(mpmath.mpf(numerator) / denominator)
                    if degrees: value = value * 180 / mpmath.pi
                    reference = Decimal(str(value + 2))
                    actual = Decimal(output.value.decode())
                    error = abs(actual - reference)
                    if reference: error /= abs(reference)
                    if error > Decimal("1e-38"): failures.append((program, str(actual), str(reference)))
    for failure in failures[:10]: print("compound inverse trigonometry mismatch:", failure)
    print(f"libbf compound inverse trigonometry: {total} references checked; {len(failures)} failures")
    if failures: raise SystemExit(1)
