#!/usr/bin/env python3
"""Compare compound trigonometry with independent high-precision references."""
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

with tempfile.TemporaryDirectory(prefix="papercalc-compound-trig-") as directory:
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
        for degrees, angles in ((True, range(-359, 360)), (False, range(-100, 101))):
            for angle in angles:
                for operation, function in enumerate((mpmath.sin, mpmath.cos, mpmath.tan)):
                    if degrees and operation == 2 and angle % 180 == 90: continue
                    opcode = ("uvw" if degrees else "sct")[operation]
                    if degrees:
                        number = str(abs(angle))
                        argument = mpmath.mpf(angle) * mpmath.pi / 180
                    else:
                        number = f"{abs(angle)}.0"
                        argument = mpmath.mpf(angle)
                    prefix = f"#{number}" + (",N" if angle < 0 else "")
                    if degrees and angle % 90 == 0:
                        quadrant = (angle // 90) % 4
                        value = ((0, 1, 0, -1), (1, 0, -1, 0), (0, 0, 0, 0))[operation][quadrant]
                        reference = mpmath.mpf(value) + 2
                    else:
                        reference = function(argument) + 2
                    program = f"{prefix},{opcode},#2,+"
                    output = ctypes.create_string_buffer(8192)
                    status = calculate(program.encode(), 40, output, len(output))
                    total += 1
                    if status:
                        failures.append((program, status)); continue
                    actual, expected = Decimal(output.value.decode()), Decimal(str(reference))
                    error = abs(actual - expected)
                    if expected: error /= abs(expected)
                    if error > Decimal("1e-38"): failures.append((program, str(actual), str(expected)))
    with localcontext() as context, mpmath.workdps(110):
        context.prec = 100
        for numerator in (1, 179, 181, 541, -1, -179, -181, -541):
            for operation, function in enumerate((mpmath.sin, mpmath.cos, mpmath.tan)):
                sign = ",N" if numerator < 0 else ""
                program = f"#{abs(numerator)}{sign},#2,/,{'uvw'[operation]},#2,+"
                expected = Decimal(str(function(mpmath.mpf(numerator) * mpmath.pi / 360) + 2))
                output = ctypes.create_string_buffer(8192)
                status = calculate(program.encode(), 40, output, len(output))
                total += 1
                if status or abs((Decimal(output.value.decode()) - expected) / expected) > Decimal("1e-38"):
                    failures.append((program, status, output.value))
    for angle in (90, -90, 270, -270, 450, -450):
        program = f"#{abs(angle)}" + (",N" if angle < 0 else "") + ",w"
        output = ctypes.create_string_buffer(8192)
        if calculate(program.encode(), 40, output, len(output)) == 0: failures.append((program, "pole accepted"))
    for failure in failures[:10]: print("compound trigonometry mismatch:", failure)
    print(f"libbf compound trigonometry: {total} references checked; {len(failures)} failures")
    if failures: raise SystemExit(1)
