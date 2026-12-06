#!/usr/bin/env python3
"""Compare compound nth roots with independent high-precision references."""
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

with tempfile.TemporaryDirectory(prefix="papercalc-compound-nth-root-") as directory:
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
    cases = [(n, d, index) for n in range(-60, 61) for d in (1, 3, 7) for index in (2, 3, 5, 6, 11, 1000)]
    cases += [(n, d, index) for n in (1, -1, 9223372036854775807, -9223372036854775808) for d in (1, 9223372036854775807) for index in (3, 9223372036854775807)]
    failures = []
    with localcontext() as context, mpmath.workdps(110):
        context.prec = 100
        for numerator, denominator, index in cases:
            sign = ",N" if numerator < 0 else ""
            program = f"#{index},#{abs(numerator)}{sign},#{denominator},/,R,#2,*,#3,+"
            output = ctypes.create_string_buffer(8192)
            status = calculate(program.encode(), 40, output, len(output))
            if numerator < 0 and index % 2 == 0:
                if not status: failures.append((program, "invalid accepted"))
                continue
            if status:
                failures.append((program, status)); continue
            root = mpmath.root(mpmath.mpf(abs(numerator)) / denominator, index)
            if numerator < 0: root = -root
            expected = Decimal(str(root * 2 + 3))
            actual = Decimal(output.value.decode())
            error = abs(actual - expected)
            if expected: error /= abs(expected)
            if error > Decimal("1e-38"): failures.append((program, str(actual), str(expected)))
    for program in (b"#0,#2,R", b"#3,N,#2,R", b"#1.5,#2,R", b"#9223372036854775808,#2,R", b"#2,#2,N,R"):
        output = ctypes.create_string_buffer(8192)
        if calculate(program, 40, output, len(output)) != -6: failures.append((program, "invalid index or domain accepted"))
    for failure in failures[:10]: print("compound nth root mismatch:", failure)
    print(f"libbf compound nth roots: {len(cases)} references checked; {len(failures)} failures")
    if failures: raise SystemExit(1)
