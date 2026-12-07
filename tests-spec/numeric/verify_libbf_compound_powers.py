#!/usr/bin/env python3
"""Compare compound positive-base powers against independent references."""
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

with tempfile.TemporaryDirectory(prefix="papercalc-compound-power-") as directory:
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
    failures = []
    total = 0
    with localcontext() as context, mpmath.workdps(110):
        context.prec = 100
        for base in range(1, 101):
            for exponent in ("0.1", "0.2", "0.5", "1.5", "2.5"):
                for offset in range(-2, 3):
                    term = f"#{abs(offset)}" + (",N" if offset < 0 else "")
                    program = f"#{base},#{exponent},P,{term},+"
                    reference = Decimal(str(mpmath.power(base, mpmath.mpf(exponent)) + offset))
                    output = ctypes.create_string_buffer(8192)
                    status = calculate(program.encode(), 40, output, len(output))
                    total += 1
                    if status:
                        failures.append((program, status)); continue
                    actual = Decimal(output.value.decode())
                    error = abs(actual - reference)
                    if reference: error /= abs(reference)
                    if error > Decimal("1e-38"): failures.append((program, str(actual), str(reference)))
    for program in (b"#2,N,#.5,P", b"#0,#1,N,P", b"#1,P"):
        output = ctypes.create_string_buffer(8192)
        if calculate(program, 40, output, len(output)) == 0: failures.append((program, "invalid accepted"))
    for failure in failures[:10]: print("compound power mismatch:", failure)
    print(f"libbf compound powers: {total} references checked; {len(failures)} failures")
    if failures: raise SystemExit(1)
