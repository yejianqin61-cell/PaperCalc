#!/usr/bin/env python3
"""Compare libbf nth roots with independent high-precision references."""
import ctypes
from decimal import Decimal, localcontext
import hashlib
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import urllib.request
import mpmath

# LibBFBridge.c reports invalid real domains as PAPERCALC_ARITHMETIC_ERROR.
ARITHMETIC_ERROR = -3

spec = importlib.util.spec_from_file_location("verify_libbf_power", Path(__file__).with_name("verify_libbf_power.py"))
power = importlib.util.module_from_spec(spec)
spec.loader.exec_module(power)

with tempfile.TemporaryDirectory(prefix="papercalc-nthroot-") as directory:
    work = Path(directory)
    archive = work / "source.tar.gz"
    urllib.request.urlretrieve(power.URL, archive)
    if hashlib.sha256(archive.read_bytes()).hexdigest() != power.SHA256:
        raise SystemExit("libbf archive checksum mismatch")
    subprocess.run(["tar", "-xzf", str(archive), "-C", str(work), "--strip-components=1"], check=True)
    library = work / "bridge.so"
    subprocess.run(["cc", "-shared", "-fPIC", "-O2", "-I", str(work), "-I", str(power.ROOT / "Sources/LibBFBridge/include"), str(power.ROOT / "Sources/LibBFBridge/LibBFBridge.c"), str(work / "libbf.c"), str(work / "cutils.c"), "-lm", "-o", str(library)], check=True)
    root = ctypes.CDLL(str(library)).papercalc_libbf_nth_root
    root.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint64, ctypes.c_uint32, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
    root.restype = ctypes.c_int
    cases = [(n, d, index) for n in range(-50, 51) for d in (1, 2, 3, 7) for index in (2, 3, 5, 10, 31, 1000)]
    cases += [(n, d, index) for n in (1, -1, 9223372036854775807, -9223372036854775808) for d in (1, 9223372036854775807) for index in (3, 9223372036854775807)]
    failures = []
    numeric_total = numeric_passed = domain_total = domain_passed = 0
    with localcontext() as context, mpmath.workdps(110):
        context.prec = 100
        for numerator, denominator, index in cases:
            out = ctypes.create_string_buffer(8192)
            status = root(str(numerator).encode(), str(denominator).encode(), index, 40, out, len(out))
            if numerator < 0 and index % 2 == 0:
                domain_total += 1
                if status != ARITHMETIC_ERROR: failures.append((numerator, denominator, index, "unexpected domain status", status))
                else: domain_passed += 1
                continue
            numeric_total += 1
            if status:
                failures.append((numerator, denominator, index, status)); continue
            reference = mpmath.root(mpmath.mpf(abs(numerator)) / denominator, index)
            if numerator < 0: reference = -reference
            expected = Decimal(str(reference))
            actual = Decimal(out.value.decode())
            error = abs(actual - expected)
            if expected: error /= abs(expected)
            if error > Decimal("1e-38"): failures.append((numerator, denominator, index, str(actual), str(expected)))
            else: numeric_passed += 1
    for failure in failures[:10]: print("nth root mismatch:", failure)
    print(f"libbf nth root numeric references: {numeric_passed}/{numeric_total} passed")
    print(f"libbf nth root invalid domains: {domain_passed}/{domain_total} rejected")
    if failures: raise SystemExit(1)
