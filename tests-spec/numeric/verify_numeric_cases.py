#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Recompute and verify the 500 numeric reference cases.

Fails (exit 1) on: wrong total, wrong category counts, changed digest, changed
expected value, or an mpmath/sympy disagreement. Writes verification_report.json.
"""
from __future__ import annotations

import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import mpmath as mp  # noqa: E402
import numeric_ref  # noqa: E402

REQUIRED_QUOTAS = {
    "arithmetic": 70,
    "power": 55,
    "root": 45,
    "log": 45,
    "trig": 55,
    "inverse_trig": 35,
    "hyperbolic": 30,
    "factorial": 20,
    "combinatorics": 25,
    "percent": 20,
    "constants": 40,
    "scientific_notation": 30,
    "boundary": 30,
}


def main():
    path = os.path.join(HERE, "numeric_cases.json")
    with open(path, encoding="utf-8") as fh:
        payload = json.load(fh)
    cases = payload["cases"]
    meta = payload["meta"]
    failures = []

    counts = {}
    for case in cases:
        counts[case["category"]] = counts.get(case["category"], 0) + 1

    if len(cases) != 500:
        failures.append("total %d != 500" % len(cases))
    for name, quota in REQUIRED_QUOTAS.items():
        if counts.get(name, 0) != quota:
            failures.append("%s count %d != %d" % (name, counts.get(name, 0), quota))
    if meta.get("total") != 500:
        failures.append("meta.total %r != 500" % meta.get("total"))

    canonical = json.dumps(cases, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    digest = hashlib.sha256(canonical.encode("utf-8")).hexdigest()
    if digest != meta.get("cases_sha256"):
        failures.append("cases digest changed")

    kind_counts = {}
    for case in cases:
        case_id = case["id"]
        try:
            fresh = numeric_ref.reference(case["expression"])
        except Exception as exc:  # noqa: BLE001 - report, do not abort the sweep
            failures.append("%s %s: recompute failed: %s" % (case_id, case["expression"], exc))
            continue

        if fresh["expected_kind"] != case["expected_kind"]:
            failures.append("%s kind %s != %s" % (case_id, fresh["expected_kind"], case["expected_kind"]))
            continue
        kind_counts[fresh["expected_kind"]] = kind_counts.get(fresh["expected_kind"], 0) + 1

        if fresh["expected_kind"].startswith("exact"):
            if fresh["expected"] != case["expected"]:
                failures.append("%s exact value changed" % case_id)
            if case["expected_kind"] == "exact_zero" and case["expected_display_30"] != "0":
                failures.append("%s exact zero display is %r" % (case_id, case["expected_display_30"]))
        else:
            tolerance = case.get("compare", {}).get("tolerance", "1e-38")
            stored = mp.mpf(case["expected"])
            if not numeric_ref.close(fresh["_mp_value"], stored, tolerance):
                failures.append("%s approx value off: %s vs %s"
                                % (case_id, fresh["expected"], case["expected"]))

        if fresh["expected_display_30"] != case["expected_display_30"]:
            failures.append("%s display_30 changed: %r != %r"
                            % (case_id, fresh["expected_display_30"], case["expected_display_30"]))

        # Independent second implementation: sympy at 60 dps.
        sym_numeric = mp.mpf(str(fresh["_sym_value"].evalf(numeric_ref.SYM_DPS)))
        if not numeric_ref.close(fresh["_mp_value"], sym_numeric):
            failures.append("%s mpmath/sympy disagree" % case_id)

    report = {
        "schema": "papercalc.numeric-verification/1",
        "checked": len(cases),
        "passed": len(cases) - len({f.split(" ")[0] for f in failures}),
        "failures": failures,
        "categories": {name: counts.get(name, 0) for name in REQUIRED_QUOTAS},
        "kinds": kind_counts,
        "cases_sha256": digest,
    }
    with open(os.path.join(HERE, "verification_report.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump(report, fh, ensure_ascii=False, indent=2)
        fh.write("\n")

    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    if failures:
        print("FAIL: %d problem(s)" % len(failures))
        for message in failures[:40]:
            print("  " + message)
        return 1
    print("OK: 500/500 cases verified; categories %d; kinds %s"
          % (len(REQUIRED_QUOTAS), json.dumps(kind_counts, sort_keys=True)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
