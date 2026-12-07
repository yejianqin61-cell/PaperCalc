#!/usr/bin/env python3
"""Compare real libbf combinatorics with Python's exact integer arithmetic."""
import ctypes
import hashlib
import importlib.util
import math
from pathlib import Path
import subprocess
import tempfile
import urllib.request

spec = importlib.util.spec_from_file_location("verify_libbf_power", Path(__file__).with_name("verify_libbf_power.py"))
power = importlib.util.module_from_spec(spec)
spec.loader.exec_module(power)

with tempfile.TemporaryDirectory(prefix="papercalc-combinatorics-") as directory:
    work = Path(directory)
    archive = work / "source.tar.gz"
    urllib.request.urlretrieve(power.URL, archive)
    if hashlib.sha256(archive.read_bytes()).hexdigest() != power.SHA256:
        raise SystemExit("libbf archive checksum mismatch")
    subprocess.run(["tar", "-xzf", str(archive), "-C", str(work), "--strip-components=1"], check=True)
    library = work / "bridge.so"
    subprocess.run(["cc", "-shared", "-fPIC", "-O2", "-I", str(work), "-I", str(power.ROOT / "Sources/LibBFBridge/include"), str(power.ROOT / "Sources/LibBFBridge/LibBFBridge.c"), str(work / "libbf.c"), str(work / "cutils.c"), "-lm", "-o", str(library)], check=True)
    calculate = ctypes.CDLL(str(library)).papercalc_libbf_combinatorial
    calculate.argtypes = [ctypes.c_uint32, ctypes.c_uint32, ctypes.c_int, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
    calculate.restype = ctypes.c_int
    cases = [(n, r) for n in range(101) for r in range(n + 1)]
    cases += [(1000, r) for r in (0, 1, 2, 50, 499, 500, 999, 1000)]
    failures = []
    for n, r in cases:
        for combination, reference in ((1, math.comb), (0, math.perm)):
            output = ctypes.create_string_buffer(8192)
            status = calculate(n, r, combination, output, len(output))
            if status or output.value.decode() != str(reference(n, r)):
                failures.append((n, r, combination, status))
    for n, r, combination in ((1001, 1, 1), (2, 3, 1), (3, 1, 2)):
        output = ctypes.create_string_buffer(8192)
        if calculate(n, r, combination, output, len(output)) == 0:
            failures.append((n, r, combination, "invalid accepted"))
    output = ctypes.create_string_buffer(2)
    if calculate(100, 50, 1, output, len(output)) != -4:
        failures.append(("small buffer",))
    for failure in failures[:10]:
        print("combinatorial mismatch:", failure)
    print(f"libbf combinatorial references: {len(cases) * 2} checked; {len(failures)} failures")
    if failures:
        raise SystemExit(1)
