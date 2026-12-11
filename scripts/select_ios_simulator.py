#!/usr/bin/env python3
import argparse
import json
import re
import subprocess
import sys

PRESETS = ("iphone-se", "iphone-16", "iphone-pro", "iphone-pro-max", "ipad")


def parse_ios_major(runtime: str) -> int:
    match = re.search(r"iOS-(\d+)", runtime)
    return int(match.group(1)) if match else 0


def runtime_score(major: int) -> int:
    if major == 18:
        return 200
    if major > 18:
        return 100
    return 0


def device_score(name: str, target: str):
    if target == "ipad":
        if "iPad" not in name or not ("13-inch" in name or "12.9-inch" in name):
            return None
        return 100 if "Pro" in name else 80
    if "iPhone" not in name:
        return None
    if target == "iphone-se":
        if "SE" in name:
            return 120
        if "mini" in name:
            return 90
        return 40
    if target == "iphone-pro-max":
        if "iPhone 16 Pro Max" in name:
            return 130
        if "Pro Max" in name:
            return 120
        if "Plus" in name:
            return 100
        if "Pro" in name:
            return 70
        return 40
    if target == "iphone-pro":
        if name == "iPhone 16 Pro":
            return 130
        if "Pro" in name and "Max" not in name:
            return 120
        if "iPhone 16" in name:
            return 95
        return 60
    if name == "iPhone 16":
        return 100
    if "iPhone 16" in name and "Pro" not in name:
        return 95
    if "iPhone 16" in name:
        return 90
    if "iPhone 15" in name:
        return 80
    if "SE" not in name:
        return 70
    return 50


def select_device(data: dict, family: str = "iphone", preset: str = None):
    target = preset or family
    candidates = []
    for runtime, devices in data.get("devices", {}).items():
        if "iOS" not in runtime:
            continue
        bonus = runtime_score(parse_ios_major(runtime))
        for dev in devices:
            if not dev.get("isAvailable"):
                continue
            name = dev.get("name", "")
            score = device_score(name, target)
            if score is None:
                continue
            candidates.append((bonus + score, runtime, name, dev["udid"]))
    if not candidates:
        return None
    return max(candidates)[1:]


def main(argv=None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--family", choices=("iphone", "ipad"), default="iphone")
    parser.add_argument("--preset", choices=PRESETS, default=None)
    args = parser.parse_args(argv)
    raw = subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"])
    selected = select_device(json.loads(raw), family=args.family, preset=args.preset)
    if selected is None:
        label = args.preset or ("large iPad" if args.family == "ipad" else "iPhone")
        print(f"No available {label} simulator found", file=sys.stderr)
        return 1
    runtime, name, udid = selected
    print(f"{udid}|{name}|{runtime}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
