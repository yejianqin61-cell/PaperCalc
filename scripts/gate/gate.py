#!/usr/bin/env python3
import argparse
import sys
from pathlib import Path

import rules
import swift_tests
import typecheck

REPO = Path(__file__).resolve().parents[2]

STAGES = {
    "rules": rules.run,
    "typecheck": typecheck.run,
    "swift": swift_tests.run,
}


def main(argv=None):
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description="PaperCalc local gate")
    parser.add_argument("--only", action="append", choices=list(STAGES), help="run only this stage; repeatable")
    parser.add_argument("--filter", action="append", default=[], help="swift stage: run only matching tests; repeatable")
    options = parser.parse_args(argv)
    selected = options.only or list(STAGES)
    if options.filter and "swift" not in selected:
        parser.error("--filter only applies to the swift stage, which is not selected")
    results = []
    for name in selected:
        print(f"== {name}", flush=True)
        arguments = (REPO, options.filter) if name == "swift" else (REPO,)
        results.append((name, STAGES[name](*arguments)))
    print("== summary")
    for name, passed in results:
        print(f"{name}: {'ok' if passed else 'FAILED'}")
    return 0 if all(passed for _, passed in results) else 1


if __name__ == "__main__":
    sys.exit(main())
