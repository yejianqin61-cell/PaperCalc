#!/usr/bin/env python3
"""Compare real libbf integer powers with Python exact integers."""
import ctypes
import hashlib
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import urllib.request

if hasattr(sys, "set_int_max_str_digits"):
    sys.set_int_max_str_digits(0)
spec = importlib.util.spec_from_file_location("verify_libbf_power", Path(__file__).with_name("verify_libbf_power.py"))
power = importlib.util.module_from_spec(spec)
spec.loader.exec_module(power)

with tempfile.TemporaryDirectory(prefix="papercalc-integer-power-") as directory:
    work = Path(directory)
    archive = work / "source.tar.gz"
    urllib.request.urlretrieve(power.URL, archive)
    if hashlib.sha256(archive.read_bytes()).hexdigest() != power.SHA256:
        raise SystemExit("libbf archive checksum mismatch")
    subprocess.run(["tar", "-xzf", str(archive), "-C", str(work), "--strip-components=1"], check=True)
    library = work / "bridge.so"
    subprocess.run(["cc", "-shared", "-fPIC", "-O2", "-I", str(work), "-I", str(power.ROOT / "Sources/LibBFBridge/include"), str(power.ROOT / "Sources/LibBFBridge/LibBFBridge.c"), str(work / "libbf.c"), str(work / "cutils.c"), "-lm", "-o", str(library)], check=True)
    calculate = ctypes.CDLL(str(library)).papercalc_libbf_integer_power
    calculate.argtypes = [ctypes.c_char_p, ctypes.c_uint32, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
    calculate.restype = ctypes.c_int
    cases = [(base, exponent) for base in range(-50, 51) for exponent in range(21)]
    cases += [(base, exponent) for base in (-9223372036854775808, 9223372036854775807, -2, 0, 1, 2) for exponent in (0, 1, 2, 999, 1000)]
    failures = []
    for base, exponent in cases:
        output = ctypes.create_string_buffer(24000)
        status = calculate(str(base).encode(), exponent, output, len(output))
        if status or output.value.decode() != str(base ** exponent):
            failures.append((base, exponent, status))
    output = ctypes.create_string_buffer(2)
    if calculate(b"2", 100, output, len(output)) != -4: failures.append(("small buffer",))
    if calculate(b"2", 1001, output, len(output)) == 0: failures.append(("invalid exponent",))
    if calculate(b"9223372036854775808", 1, output, len(output)) == 0: failures.append(("invalid base",))
    for failure in failures[:10]: print("integer power mismatch:", failure)
    print(f"libbf integer powers: {len(cases)} references checked; {len(failures)} failures")
    if failures: raise SystemExit(1)
