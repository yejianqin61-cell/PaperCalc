#!/usr/bin/env python3
"""Compare compound hyperbolic functions with independent references."""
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

with tempfile.TemporaryDirectory(prefix="papercalc-compound-hyperbolic-") as directory:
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
    functions = (("H", mpmath.sinh), ("C", mpmath.cosh), ("T", mpmath.tanh), ("h", mpmath.asinh), ("f", mpmath.acosh), ("g", mpmath.atanh))
    with localcontext() as context, mpmath.workdps(120):
        context.prec = 110
        for numerator in range(-100, 101):
            for denominator in (10, 100):
                for opcode, function in functions:
                    sign = ",N" if numerator < 0 else ""
                    program = f"#{abs(numerator)}{sign},#{denominator},/,{opcode}"
                    output = ctypes.create_string_buffer(8192)
                    status = calculate(program.encode(), 40, output, len(output))
                    total += 1
                    invalid = (opcode == "f" and numerator < denominator) or (opcode == "g" and abs(numerator) >= denominator)
                    if invalid:
                        if not status: failures.append((program, "invalid accepted"))
                        continue
                    if status:
                        failures.append((program, status)); continue
                    expected = Decimal(str(function(mpmath.mpf(numerator) / denominator)))
                    actual = Decimal(output.value.decode())
                    error = abs(actual - expected)
                    if expected: error /= abs(expected)
                    if error > Decimal("1e-38"): failures.append((program, str(actual), str(expected)))
        for numerator, denominator in ((10**18-1, 10**18), (10**18+1, 10**18), (-10**18+1, 10**18), (-10**18-1, 10**18)):
            for opcode, function in functions:
                sign = ",N" if numerator < 0 else ""
                program = f"#{abs(numerator)}{sign},#{denominator},/,{opcode}"
                output = ctypes.create_string_buffer(8192)
                status = calculate(program.encode(), 40, output, len(output))
                total += 1
                invalid = (opcode == "f" and numerator < denominator) or (opcode == "g" and abs(numerator) >= denominator)
                if invalid:
                    if not status: failures.append((program, "invalid accepted"))
                    continue
                if status:
                    failures.append((program, status)); continue
                expected = Decimal(str(function(mpmath.mpf(numerator) / denominator)))
                actual = Decimal(output.value.decode())
                error = abs(actual - expected)
                if expected: error /= abs(expected)
                if error > Decimal("1e-38"): failures.append((program, str(actual), str(expected)))
        for opcode, function in functions:
            if opcode == "f": continue
            for negative in (False, True):
                program = "#1,#10,#1000,P,/" + (",N" if negative else "") + f",{opcode}"
                output = ctypes.create_string_buffer(8192)
                status = calculate(program.encode(), 40, output, len(output))
                total += 1
                value = mpmath.mpf("-1e-1000" if negative else "1e-1000")
                expected = Decimal(str(function(value)))
                if status:
                    failures.append((program, status)); continue
                actual = Decimal(output.value.decode())
                error = abs(actual - expected)
                if expected: error /= abs(expected)
                if error > Decimal("1e-38"): failures.append((program, str(actual), str(expected)))
        for negative in (False, True):
            program = "#1000" + (",N" if negative else "") + ",T"
            output = ctypes.create_string_buffer(8192)
            status = calculate(program.encode(), 40, output, len(output))
            total += 1
            if status or Decimal(output.value.decode()) != (-1 if negative else 1): failures.append((program, status, output.value))
    with localcontext() as context, mpmath.workdps(240):
        context.prec = 220
        for opcode, function in (("H", mpmath.sinh), ("T", mpmath.tanh), ("h", mpmath.asinh), ("g", mpmath.atanh)):
            literal = "0." + "0" * 49 + "1"
            program = f"#{literal},{opcode},#{literal},-"
            output = ctypes.create_string_buffer(8192)
            status = calculate(program.encode(), 40, output, len(output))
            expected = Decimal(str(function(mpmath.mpf(literal)) - mpmath.mpf(literal)))
            total += 1
            if status or abs((Decimal(output.value.decode()) - expected) / expected) > Decimal("1e-38"):
                failures.append((program, status, output.value, str(expected)))
        program = "#100,T,#1,-"
        output = ctypes.create_string_buffer(8192)
        status = calculate(program.encode(), 40, output, len(output))
        expected = Decimal(str(mpmath.tanh(100) - 1))
        total += 1
        if status or abs((Decimal(output.value.decode()) - expected) / expected) > Decimal("1e-38"):
            failures.append((program, status, output.value, str(expected)))
    for failure in failures[:10]: print("compound hyperbolic mismatch:", failure)
    print(f"libbf compound hyperbolic: {total} references checked; {len(failures)} failures")
    if failures: raise SystemExit(1)
