#!/usr/bin/env python3
"""Compare libbf rational powers against independent high-precision references."""
import ctypes
from decimal import Decimal, localcontext
import hashlib
import importlib.util
import math
from pathlib import Path
import subprocess
import tempfile
import urllib.request
import mpmath

spec = importlib.util.spec_from_file_location("verify_libbf_power", Path(__file__).with_name("verify_libbf_power.py"))
power = importlib.util.module_from_spec(spec)
spec.loader.exec_module(power)

with tempfile.TemporaryDirectory(prefix="papercalc-rational-power-") as directory:
    work = Path(directory)
    archive = work / "source.tar.gz"
    urllib.request.urlretrieve(power.URL, archive)
    if hashlib.sha256(archive.read_bytes()).hexdigest() != power.SHA256:
        raise SystemExit("libbf archive checksum mismatch")
    subprocess.run(["tar", "-xzf", str(archive), "-C", str(work), "--strip-components=1"], check=True)
    library = work / "bridge.so"
    subprocess.run(["cc", "-shared", "-fPIC", "-O2", "-I", str(work), "-I", str(power.ROOT / "Sources/LibBFBridge/include"), str(power.ROOT / "Sources/LibBFBridge/LibBFBridge.c"), str(work / "libbf.c"), str(work / "cutils.c"), "-lm", "-o", str(library)], check=True)
    calculate = ctypes.CDLL(str(library)).papercalc_libbf_rational_power
    calculate.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint32, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
    calculate.restype = ctypes.c_int
    cases = [(bn, bd, en, ed) for bn in range(-10, 11) if bn for bd in (1, 3, 7) for en in range(-4, 5) for ed in (1, 2, 3, 5, 6)]
    failures = []
    with localcontext() as context, mpmath.workdps(110):
        context.prec = 100
        for bn, bd, en, ed in cases:
            out = ctypes.create_string_buffer(8192)
            status = calculate(*(str(x).encode() for x in (bn, bd, en, ed)), 40, out, len(out))
            divisor = math.gcd(en, ed)
            reduced_n, reduced_d = en // divisor, ed // divisor
            if bn < 0 and reduced_d % 2 == 0:
                if status == 0: failures.append((bn, bd, en, ed, "invalid accepted"))
                continue
            if status:
                failures.append((bn, bd, en, ed, status)); continue
            reference = mpmath.power(mpmath.mpf(abs(bn)) / bd, mpmath.mpf(en) / ed)
            if bn < 0 and reduced_n % 2: reference = -reference
            expected, actual = Decimal(str(reference)), Decimal(out.value.decode())
            if abs((actual - expected) / expected) > Decimal("1e-38"):
                failures.append((bn, bd, en, ed, str(actual), str(expected)))
    for failure in failures[:10]: print("rational power mismatch:", failure)
    print(f"libbf rational power references: {len(cases) - len(failures)}/{len(cases)} passed")
    if failures: raise SystemExit(1)
