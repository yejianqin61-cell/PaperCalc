#!/usr/bin/env python3
"""Compare libbf exponentials against independent high-precision references."""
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

with tempfile.TemporaryDirectory(prefix="papercalc-exp-") as directory:
    work = Path(directory)
    archive = work / "source.tar.gz"
    urllib.request.urlretrieve(power.URL, archive)
    if hashlib.sha256(archive.read_bytes()).hexdigest() != power.SHA256:
        raise SystemExit("libbf archive checksum mismatch")
    subprocess.run(["tar", "-xzf", str(archive), "-C", str(work), "--strip-components=1"], check=True)
    library = work / "bridge.so"
    subprocess.run(["cc", "-shared", "-fPIC", "-O2", "-I", str(work), "-I", str(power.ROOT / "Sources/LibBFBridge/include"), str(power.ROOT / "Sources/LibBFBridge/LibBFBridge.c"), str(work / "libbf.c"), str(work / "cutils.c"), "-lm", "-o", str(library)], check=True)
    exponential = ctypes.CDLL(str(library)).papercalc_libbf_exponential
    exponential.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint32, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
    exponential.restype = ctypes.c_int
    failures = []
    inputs = [(n, d) for n in range(-200, 201) for d in (1, 2, 3, 7, 10, 97)]
    inputs += [(1, 9223372036854775807), (-1, 9223372036854775807), (1000, 1), (-1000, 1)]
    with localcontext() as context, mpmath.workdps(110):
        context.prec = 100
        for base10 in (0, 1):
            for numerator, denominator in inputs:
                out = ctypes.create_string_buffer(8192)
                status = exponential(base10, str(numerator).encode(), str(denominator).encode(), 40, out, len(out))
                if status:
                    failures.append((base10, numerator, denominator, status))
                    continue
                exponent = mpmath.mpf(numerator) / denominator
                reference = Decimal(str(mpmath.power(10, exponent) if base10 else mpmath.exp(exponent)))
                actual = Decimal(out.value.decode())
                if abs((actual - reference) / reference) > Decimal("1e-38"):
                    failures.append((base10, numerator, denominator, str(actual), str(reference)))
    for failure in failures[:10]:
        print("exponential mismatch:", failure)
    for denominator in (b"0", b"-1"):
        out = ctypes.create_string_buffer(8192)
        if exponential(0, b"1", denominator, 40, out, len(out)) == 0:
            failures.append(("accepted invalid denominator", denominator))
    out = ctypes.create_string_buffer(2)
    if exponential(0, b"1", b"1", 40, out, len(out)) != -4:
        failures.append(("buffer too small",))
    total = len(inputs) * 2
    print(f"libbf exponential references: {total - len(failures)}/{total} passed; invalid inputs checked")
    if failures:
        raise SystemExit(1)
