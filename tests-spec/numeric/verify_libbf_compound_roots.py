#!/usr/bin/env python3
"""Compare compound square root calculations with independent references."""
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

with tempfile.TemporaryDirectory(prefix="papercalc-compound-root-") as directory:
    work = Path(directory)
    archive = work / "source.tar.gz"
    urllib.request.urlretrieve(power.URL, archive)
    if hashlib.sha256(archive.read_bytes()).hexdigest() != power.SHA256:
        raise SystemExit("libbf archive checksum mismatch")
    subprocess.run(["tar", "-xzf", str(archive), "-C", str(work), "--strip-components=1"], check=True)
    library = work / "bridge.so"
    subprocess.run(["cc", "-shared", "-fPIC", "-O2", "-I", str(work), "-I", str(power.ROOT / "Sources/LibBFBridge/include"), str(power.ROOT / "Sources/LibBFBridge/LibBFBridge.c"), str(work / "libbf.c"), str(work / "cutils.c"), "-lm", "-o", str(library)], check=True)
    calculate = ctypes.CDLL(str(library)).papercalc_libbf_program
    calculate.argtypes = [ctypes.c_char_p, ctypes.c_uint32, ctypes.POINTER(ctypes.c_char), ctypes.c_size_t]
    calculate.restype = ctypes.c_int
    failures = []
    total = 0
    with localcontext() as context, mpmath.workdps(110):
        context.prec = 100
        for n in range(2, 102):
            for offset in range(1, 11):
                for operation in ("+", "-", "*", "/"):
                    program = f"#{n},S,#{offset},{operation}"
                    value = mpmath.sqrt(n)
                    expected = {"+": lambda: value + offset, "-": lambda: value - offset,
                                "*": lambda: value * offset, "/": lambda: value / offset}[operation]()
                    output = ctypes.create_string_buffer(8192)
                    status = calculate(program.encode(), 40, output, len(output))
                    total += 1
                    if status:
                        failures.append((program, status)); continue
                    actual, reference = Decimal(output.value.decode()), Decimal(str(expected))
                    error = abs(actual - reference)
                    if reference: error /= abs(reference)
                    if error > Decimal("1e-38"): failures.append((program, str(actual), str(reference)))
    with localcontext() as context, mpmath.workdps(220):
        context.prec = 200
        literal = mpmath.nstr(mpmath.sqrt(2), 102)
        output = ctypes.create_string_buffer(8192)
        program = f"#2,S,#{literal},-".encode()
        status = calculate(program, 40, output, len(output))
        reference = Decimal(str(mpmath.sqrt(2) - mpmath.mpf(literal)))
        if status or abs((Decimal(output.value.decode()) - reference) / reference) > Decimal("1e-38"):
            failures.append(("near cancellation", status, output.value))
        total += 1
    for program in (b"#1,", b"#1,#2", b"#1,+", b"#1,unknown", b"#1,#0,/", b"#1,N,S", b"#nan", b"#1,,#2,+"):
        output = ctypes.create_string_buffer(8192)
        if calculate(program, 40, output, len(output)) == 0: failures.append((program, "invalid accepted"))
    output = ctypes.create_string_buffer(2)
    if calculate(b"#2,S", 40, output, len(output)) != -4: failures.append(("small buffer",))
    for failure in failures[:10]: print("compound root mismatch:", failure)
    print(f"libbf compound roots: {total} references checked; {len(failures)} failures")
    if failures: raise SystemExit(1)
