#!/usr/bin/env python3
"""Compare exact libbf factorials against Python's independent integer arithmetic."""

import ctypes
import hashlib
import importlib.util
import math
from pathlib import Path
import subprocess
import tempfile
import urllib.request

power_script = Path(__file__).with_name("verify_libbf_power.py")
spec = importlib.util.spec_from_file_location("verify_libbf_power", power_script)
power_module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(power_module)
ROOT, SHA256, URL = power_module.ROOT, power_module.SHA256, power_module.URL


def main():
    with tempfile.TemporaryDirectory(prefix="papercalc-factorial-") as directory:
        work = Path(directory)
        archive = work / "source.tar.gz"
        urllib.request.urlretrieve(URL, archive)
        if hashlib.sha256(archive.read_bytes()).hexdigest() != SHA256:
            raise SystemExit("libbf archive checksum mismatch")
        subprocess.run(["tar", "-xzf", str(archive), "-C", str(work), "--strip-components=1"], check=True)
        library = work / "bridge.so"
        subprocess.run([
            "cc", "-shared", "-fPIC", "-O2", "-I", str(work),
            "-I", str(ROOT / "Sources/LibBFBridge/include"),
            str(ROOT / "Sources/LibBFBridge/LibBFBridge.c"),
            str(work / "libbf.c"), str(work / "cutils.c"), "-lm", "-o", str(library),
        ], check=True)

        factorial = ctypes.CDLL(str(library)).papercalc_libbf_factorial
        factorial.argtypes = [ctypes.c_uint32, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
        factorial.restype = ctypes.c_int
        failures = []
        for number in range(1001):
            output = ctypes.create_string_buffer(8192)
            status = factorial(number, output, len(output))
            if status != 0 or output.value.decode() != str(math.factorial(number)):
                failures.append(number)

        output = ctypes.create_string_buffer(2)
        if factorial(1001, output, len(output)) == 0:
            raise SystemExit("out-of-range input was accepted")
        if factorial(21, output, len(output)) != -4:
            raise SystemExit("small output buffer did not return the expected error")
        if failures:
            raise SystemExit(f"factorial mismatches: {failures[:10]}")
        print("Exact factorial references: 1001/1001 passed")
        print("Out-of-range and small-buffer checks: 2/2 passed")


if __name__ == "__main__":
    main()
