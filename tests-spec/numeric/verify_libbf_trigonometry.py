#!/usr/bin/env python3
"""Compare real libbf sine/cosine results against high-precision mpmath."""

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
    # Whole turns, offsets on either side of quadrants, large inputs and fractions.
    inputs = [(value, 1) for value in range(-360, 361)]
    inputs += [(90 * scale + offset, scale)
               for scale in (10, 1000, 1000000, 1000000000000, 10000000000000000, 100000000000000000)
               for offset in (-2, -1, 1, 2)]
    inputs += [(9223372036854775807, 1), (-9223372036854775807, 1),
               (1, 9223372036854775807), (-1, 9223372036854775807)]
    with tempfile.TemporaryDirectory(prefix="papercalc-trig-") as directory:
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
        trig = ctypes.CDLL(str(library)).papercalc_libbf_trigonometric
        trig.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_char_p, ctypes.c_int,
                         ctypes.c_uint32, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
        trig.restype = ctypes.c_int

        failures = []
        total = 0
        with localcontext() as context, mpmath.workdps(110):
            context.prec = 100
            for degrees in (False, True):
                for operation in (0, 1, 2):
                    for numerator, denominator in inputs:
                        total += 1
                        output = ctypes.create_string_buffer(8192)
                        status = trig(operation, str(numerator).encode(), str(denominator).encode(),
                                      degrees, 40, output, len(output))
                        is_quadrant = degrees and numerator % (90 * denominator) == 0
                        quadrant = (numerator // (90 * denominator)) % 4 if is_quadrant else None
                        if operation == 2 and is_quadrant and quadrant % 2:
                            if status == 0:
                                failures.append((operation, numerator, denominator, degrees, "pole accepted"))
                            continue
                        if status:
                            failures.append((operation, numerator, denominator, degrees, f"status {status}"))
                            continue
                        x = mpmath.mpf(numerator) / denominator
                        if degrees:
                            x *= mpmath.pi / 180
                        expected = (mpmath.sin, mpmath.cos, mpmath.tan)[operation](x)
                        if is_quadrant:
                            values = ([0, 1, 0, -1], [1, 0, -1, 0], [0, 0, 0, 0])
                            expected = mpmath.mpf(values[operation][quadrant])
                        reference = Decimal(str(expected))
                        actual = Decimal(output.value.decode())
                        error = abs(actual - reference)
                        if reference:
                            error /= abs(reference)
                        if error > Decimal("1e-38"):
                            failures.append((operation, numerator, denominator, degrees, str(actual), str(reference)))

            inverse_inputs = [(value, 100) for value in range(-100, 101)]
            inverse_inputs += [(sign * (scale + offset), scale)
                               for sign in (-1, 1)
                               for scale in (1000000000, 1000000000000000000)
                               for offset in (-1, 1)]
            inverse_inputs += [(2, 1), (-2, 1), (9223372036854775807, 1),
                               (-9223372036854775807, 1)]
            for degrees in (False, True):
                for operation in (3, 4, 5):
                    for numerator, denominator in inverse_inputs:
                        total += 1
                        output = ctypes.create_string_buffer(8192)
                        status = trig(operation, str(numerator).encode(), str(denominator).encode(),
                                      degrees, 40, output, len(output))
                        if operation in (3, 4) and abs(numerator) > denominator:
                            if status == 0:
                                failures.append((operation, numerator, denominator, degrees, "domain error accepted"))
                            continue
                        if status:
                            failures.append((operation, numerator, denominator, degrees, f"status {status}"))
                            continue
                        x = mpmath.mpf(numerator) / denominator
                        expected = (mpmath.asin, mpmath.acos, mpmath.atan)[operation - 3](x)
                        if degrees:
                            expected *= 180 / mpmath.pi
                        if degrees and numerator in (0, denominator, -denominator):
                            special = {
                                3: {-1: -90, 0: 0, 1: 90},
                                4: {-1: 180, 0: 90, 1: 0},
                                5: {-1: -45, 0: 0, 1: 45},
                            }
                            sign = 0 if numerator == 0 else (1 if numerator > 0 else -1)
                            expected = mpmath.mpf(special[operation][sign])
                        reference = Decimal(str(expected))
                        actual = Decimal(output.value.decode())
                        error = abs(actual - reference)
                        if reference:
                            error /= abs(reference)
                        if error > Decimal("1e-38"):
                            failures.append((operation, numerator, denominator, degrees, str(actual), str(reference)))

        for failure in failures[:10]:
            print("trigonometric mismatch:", failure)
        print(f"libbf trigonometric references: {total - len(failures)}/{total} passed")
        if failures:
            raise SystemExit(1)


if __name__ == "__main__":
    main()
