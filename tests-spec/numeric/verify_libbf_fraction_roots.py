#!/usr/bin/env python3
"""Check the real libbf fractional-root bridge against two independent references."""

import ctypes
from decimal import Decimal, localcontext
import hashlib
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import urllib.request

import mpmath

power_script = Path(__file__).with_name("verify_libbf_power.py")
spec = importlib.util.spec_from_file_location("verify_libbf_power", power_script)
power_module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(power_module)
ROOT, SHA256, URL = power_module.ROOT, power_module.SHA256, power_module.URL


def cases():
    # Distinct operand pairs across small and large values, including values close to one.
    denominators = [
        1, 2, 3, 7, 11, 97, 100, 997, 10000, 99991,
        1000000, 9999991, 100000000, 999999937,
        10000000000, 99999999977, 1000000000000,
        9999999999997, 100000000000000, 999999999999989,
    ]
    numerators = list(range(1, 91)) + [
        99991, 1000000, 999999937, 10000000000, 99999999977,
        1000000000000, 9999999999997, 100000000000000,
        999999999999989, 9223372036854775807,
    ]
    return [(numerator, denominator) for denominator in denominators for numerator in numerators]


def main():
    with tempfile.TemporaryDirectory(prefix="papercalc-fraction-root-") as directory:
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

        square_root = ctypes.CDLL(str(library)).papercalc_libbf_sqrt_fraction
        square_root.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint32,
                                ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
        square_root.restype = ctypes.c_int
        failures = []
        reference_failures = []
        invalid_failures = []
        passed = 0
        inputs = cases()
        with localcontext() as context, mpmath.workdps(100):
            context.prec = 100
            for numerator, denominator in inputs:
                expected = (Decimal(numerator) / Decimal(denominator)).sqrt()
                independent = Decimal(str(mpmath.sqrt(mpmath.mpf(numerator) / denominator)))
                if abs(expected - independent) / expected > Decimal("1e-90"):
                    reference_failures.append((numerator, denominator))
                    continue
                output = ctypes.create_string_buffer(8192)
                status = square_root(str(numerator).encode(), str(denominator).encode(),
                                     40, output, len(output))
                if status:
                    failures.append((numerator, denominator, f"status {status}"))
                    continue
                actual = Decimal(output.value.decode())
                if abs(actual - expected) / expected > Decimal("1e-38"):
                    failures.append((numerator, denominator, str(actual)))
                else:
                    passed += 1

            for numerator, denominator in [("-1", "2"), ("1", "0"), ("bad", "3")]:
                output = ctypes.create_string_buffer(8192)
                if square_root(numerator.encode(), denominator.encode(), 40, output, len(output)) == 0:
                    invalid_failures.append((numerator, denominator, "expected an error"))

        for failure in reference_failures[:10]:
            print("reference disagreement:", failure)
        for failure in failures[:10]:
            print("bridge failure:", failure)
        print(f"Reference cross-check: {len(inputs) - len(reference_failures)}/{len(inputs)} passed")
        print(f"Fractional roots: {passed}/{len(inputs)} passed")
        for failure in invalid_failures:
            print("invalid input accepted:", failure)
        print(f"Invalid inputs: {3 - len(invalid_failures)}/3 rejected")
        if failures or reference_failures or invalid_failures:
            raise SystemExit(1)


if __name__ == "__main__":
    main()
