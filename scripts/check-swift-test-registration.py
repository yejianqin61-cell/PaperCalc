#!/usr/bin/env python3
"""Check that a hand-written XCTest runner covers each supplied test file."""

import re
import sys
from collections import Counter
from pathlib import Path


def check(runner: Path, sources: list[Path]) -> list[str]:
    text = runner.read_text(encoding="utf-8")
    errors = []
    for source in sources:
        class_name = source.stem
        declarations = re.findall(r"^\s*func\s+(test\w+)\s*\(", source.read_text(encoding="utf-8"), re.MULTILINE)
        entries = re.findall(r'\("(test\w+)",\s*' + re.escape(class_name) + r'\.(test\w+)\)', text)
        if not declarations:
            errors.append(f"{source}: no test methods found")
        for label, method in entries:
            if label != method:
                errors.append(f"{class_name}: label {label} refers to {method}")
        actual = Counter(method for _, method in entries)
        expected = Counter(declarations)
        for method, count in sorted((expected - actual).items()):
            errors.append(f"{class_name}.{method}: missing {count} registration(s)")
        for method, count in sorted((actual - expected).items()):
            errors.append(f"{class_name}.{method}: unexpected or duplicate registration ({count})")
    return errors


def main() -> int:
    if len(sys.argv) < 3:
        print(f"usage: {sys.argv[0]} RUNNER TEST_SOURCE...", file=sys.stderr)
        return 2
    errors = check(Path(sys.argv[1]), [Path(arg) for arg in sys.argv[2:]])
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
