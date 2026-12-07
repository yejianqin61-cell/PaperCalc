#!/usr/bin/env python3
"""Compare production libbf operations with independent numeric cases."""

import ctypes
from decimal import Decimal, localcontext
import hashlib
import json
from pathlib import Path
import re
import subprocess
import tempfile
import urllib.request

ROOT = Path(__file__).resolve().parents[2]
URL = "https://bellard.org/libbf/libbf-2025-06-03.tar.gz"
SHA256 = "4b23394d67a4a3c3266a38b66831094523fffb5d01974a5c05a0327b36b0a340"
NUMBER = r"[+-]?(?:\d+(?:\.\d*)?|\.\d+)"
POWER = re.compile(rf"^({NUMBER})\^({NUMBER})$")
ROOT_EXPRESSION = re.compile(rf"^sqrt\(({NUMBER})\)$")
LOG_EXPRESSION = re.compile(rf"^(ln|log10)\(({NUMBER})\)$")
ARBITRARY_LOG = re.compile(rf"^log\(({NUMBER}),({NUMBER})\)$")
POWER_LOG = re.compile(r"^log\((\d+)\^(\d+),(\d+)\)$")


def main():
    cases = json.loads((ROOT / "tests-spec/numeric/numeric_cases.json").read_text())["cases"]
    selected = []
    for case in cases:
        match = POWER.fullmatch(case["expression"])
        if match:
            selected.append((case, "power", match.groups()))
            continue
        match = ROOT_EXPRESSION.fullmatch(case["expression"])
        if match:
            selected.append((case, "sqrt", match.groups()))
            continue
        match = LOG_EXPRESSION.fullmatch(case["expression"])
        if match:
            selected.append((case, "log", match.groups()))
            continue
        match = ARBITRARY_LOG.fullmatch(case["expression"])
        if match:
            selected.append((case, "log_base", match.groups()))
            continue
        match = POWER_LOG.fullmatch(case["expression"])
        if match:
            selected.append((case, "log_base", (str(int(match[1]) ** int(match[2])), match[3])))
    if not selected:
        raise SystemExit("No directly supported power cases were found")

    with tempfile.TemporaryDirectory(prefix="papercalc-libbf-") as directory:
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
        power = ctypes.CDLL(str(library)).papercalc_libbf_power
        power.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint32,
                          ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
        power.restype = ctypes.c_int
        square_root = ctypes.CDLL(str(library)).papercalc_libbf_sqrt
        square_root.argtypes = [ctypes.c_char_p, ctypes.c_uint32,
                                ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
        square_root.restype = ctypes.c_int
        logarithm = ctypes.CDLL(str(library)).papercalc_libbf_logarithm
        logarithm.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_int, ctypes.c_uint32,
                              ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
        logarithm.restype = ctypes.c_int
        logarithm_base = ctypes.CDLL(str(library)).papercalc_libbf_logarithm_base
        logarithm_base.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_char_p, ctypes.c_char_p,
                                   ctypes.c_uint32, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
        logarithm_base.restype = ctypes.c_int
        failures = []
        with localcontext() as context:
            context.prec = 100
            for case, operation, operands in selected:
                output = ctypes.create_string_buffer(8192)
                if operation == "power":
                    status = power(operands[0].encode(), operands[1].encode(), 40, output, len(output))
                elif operation == "sqrt":
                    status = square_root(operands[0].encode(), 40, output, len(output))
                elif operation == "log":
                    status = logarithm(operands[1].encode(), b"1", operands[0] == "log10",
                                       40, output, len(output))
                else:
                    status = logarithm_base(operands[0].encode(), b"1", operands[1].encode(), b"1",
                                            40, output, len(output))
                if status:
                    failures.append(f"{case['id']}: status {status}")
                    continue
                actual = Decimal(output.value.decode())
                expected = Decimal(case["expected"])
                tolerance = Decimal(case["compare"]["tolerance"])
                error = abs(actual - expected)
                if case["compare"]["mode"] == "relative":
                    error /= abs(expected)
                if error > tolerance:
                    failures.append(f"{case['id']}: {actual} expected {expected}")
        for failure in failures:
            print(failure)
        print(f"libbf power, square root, and logarithm reference cases: {len(selected) - len(failures)}/{len(selected)} passed")
        if failures:
            raise SystemExit(1)


if __name__ == "__main__":
    main()
