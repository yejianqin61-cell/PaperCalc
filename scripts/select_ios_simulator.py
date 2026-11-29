#!/usr/bin/env python3
import json
import subprocess
import sys


def main() -> int:
    raw = subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"])
    data = json.loads(raw)
    candidates = []
    for runtime, devices in data.get("devices", {}).items():
        if "iOS" not in runtime:
            continue
        for dev in devices:
            if not dev.get("isAvailable"):
                continue
            name = dev.get("name", "")
            if "iPhone" not in name:
                continue
            if name == "iPhone 16":
                score = 100
            elif "iPhone 16" in name and "Pro" not in name:
                score = 95
            elif "iPhone 16" in name:
                score = 90
            elif "iPhone 15" in name:
                score = 80
            elif "SE" not in name:
                score = 70
            else:
                score = 50
            candidates.append((score, runtime, name, dev["udid"]))
    if not candidates:
        print("No available iPhone simulator found", file=sys.stderr)
        return 1
    candidates.sort(reverse=True)
    _, runtime, name, udid = candidates[0]
    print(f"{udid}|{name}|{runtime}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
