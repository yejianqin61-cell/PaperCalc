#!/usr/bin/env python3
import argparse
import json
import re
import subprocess
import sys


def parse_ios_major(runtime: str) -> int:
    match = re.search(r"iOS-(\d+)", runtime)
    return int(match.group(1)) if match else 0


def select_device(data: dict, family: str):
    candidates = []
    for runtime, devices in data.get("devices", {}).items():
        if "iOS" not in runtime:
            continue
        major = parse_ios_major(runtime)
        if major == 18:
            runtime_bonus = 200
        elif major > 18:
            runtime_bonus = 100
        else:
            runtime_bonus = 0
        for dev in devices:
            if not dev.get("isAvailable"):
                continue
            name = dev.get("name", "")
            if family == "ipad":
                if "iPad" not in name or not ("13-inch" in name or "12.9-inch" in name):
                    continue
                score = 100 if "Pro" in name else 80
            else:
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
            candidates.append((runtime_bonus + score, runtime, name, dev["udid"]))
    if not candidates:
        return None
    return max(candidates)[1:]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--family", choices=("iphone", "ipad"), default="iphone")
    args = parser.parse_args()
    raw = subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"])
    selected = select_device(json.loads(raw), args.family)
    if selected is None:
        print(f"No available {'large iPad' if args.family == 'ipad' else 'iPhone'} simulator found", file=sys.stderr)
        return 1
    runtime, name, udid = selected
    print(f"{udid}|{name}|{runtime}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
