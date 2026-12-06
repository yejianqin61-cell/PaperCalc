#!/usr/bin/env python3
"""Compare real libbf hyperbolic functions with high-precision mpmath."""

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


def main():
    inputs = [(value, 10) for value in range(-200, 201)]
    inputs += [(1, 9223372036854775807), (-1, 9223372036854775807),
               (1000, 1), (-1000, 1)]
    with tempfile.TemporaryDirectory(prefix="papercalc-hyperbolic-") as directory:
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
        hyperbolic = ctypes.CDLL(str(library)).papercalc_libbf_hyperbolic
        hyperbolic.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint32,
                               ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
        hyperbolic.restype = ctypes.c_int

        failures = []
        total = 0
        with localcontext() as context, mpmath.workdps(110):
            context.prec = 100
            for operation, function in enumerate((mpmath.sinh, mpmath.cosh, mpmath.tanh)):
                for numerator, denominator in inputs:
                    total += 1
                    output = ctypes.create_string_buffer(8192)
                    status = hyperbolic(operation, str(numerator).encode(), str(denominator).encode(),
                                        40, output, len(output))
                    if status:
                        failures.append((operation, numerator, denominator, f"status {status}"))
                        continue
                    reference = Decimal(str(function(mpmath.mpf(numerator) / denominator)))
                    actual = Decimal(output.value.decode())
                    error = abs(actual - reference)
                    if reference:
                        error /= abs(reference)
                    if error > Decimal("1e-38"):
                        failures.append((operation, numerator, denominator, str(actual), str(reference)))
            inverse_inputs = list(inputs)
            inverse_inputs += [
                (scale + offset, scale)
                for scale in (1000000, 1000000000000000000)
                for offset in (-1, 0, 1)
            ]
            inverse_inputs += [
                (-scale + offset, scale)
                for scale in (1000000, 1000000000000000000)
                for offset in (-1, 0, 1)
            ]
            inverse_inputs += [(9223372036854775807, 1), (-9223372036854775808, 1)]
            for operation, function in enumerate((mpmath.asinh, mpmath.acosh, mpmath.atanh), start=3):
                for numerator, denominator in inverse_inputs:
                    total += 1
                    output = ctypes.create_string_buffer(8192)
                    status = hyperbolic(operation, str(numerator).encode(), str(denominator).encode(),
                                        40, output, len(output))
                    invalid = ((operation == 4 and numerator < denominator)
                               or (operation == 5 and abs(numerator) >= denominator))
                    if invalid:
                        if status == 0:
                            failures.append((operation, numerator, denominator, "domain error accepted"))
                        continue
                    if status:
                        failures.append((operation, numerator, denominator, f"status {status}"))
                        continue
                    reference = Decimal(str(function(mpmath.mpf(numerator) / denominator)))
                    actual = Decimal(output.value.decode())
                    error = abs(actual - reference)
                    if reference:
                        error /= abs(reference)
                    if error > Decimal("1e-38"):
                        failures.append((operation, numerator, denominator, str(actual), str(reference)))
            for number in ("1000000", "-1000000", "9223372036854775807", "-9223372036854775808"):
                total += 1
                output = ctypes.create_string_buffer(8192)
                status = hyperbolic(2, number.encode(), b"1", 40, output, len(output))
                expected = Decimal(-1 if number.startswith("-") else 1)
                if status or Decimal(output.value.decode()) != expected:
                    failures.append((2, number, 1, f"status {status}", output.value))

        for failure in failures[:10]:
            print("hyperbolic mismatch:", failure)
        print(f"libbf hyperbolic references: {total - len(failures)}/{total} passed")
        if failures:
            raise SystemExit(1)


if __name__ == "__main__":
    main()
