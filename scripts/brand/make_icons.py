import argparse
import json
import math
import struct
import sys
import zlib
from pathlib import Path

CATALOG = Path(__file__).resolve().parents[2] / "ios" / "PaperCalcApp" / "Assets.xcassets"
SIZE = 1024
SIGNATURE = b"\x89PNG\r\n\x1a\n"
LIGHT = "AppIcon-light.png"
VARIANTS = {
    "light": ("#2f6bff", "#ffffff", "#111111", "#2f6bff"),
    "dark": ("#0b1020", "#1c1c1e", "#f2f2f7", "#5e8bff"),
    "tinted": ("#000000", "#2c2c2e", "#e5e5ea", "#aeaeb2"),
}
MAC_POINTS = (16, 32, 128, 256, 512)
MAC_PIXELS = (1024, 512, 256, 128, 64, 32, 16)
LAUNCH_LIGHT = "#f2f2f7"
LAUNCH_DARK = "#000000"
INFO = {"author": "xcode", "version": 1}


def rgb(color):
    return tuple(int(color[start : start + 2], 16) for start in (1, 3, 5))


def gray(color):
    red, green, blue = rgb(color)
    return (round(0.2126 * red + 0.7152 * green + 0.0722 * blue),)


def coverage(distance):
    return min(1.0, max(0.0, 0.5 - distance))


def rounded_box(left, top, width, height, radius):
    middle_x, middle_y = left + width / 2, top + height / 2
    reach_x, reach_y = width / 2 - radius, height / 2 - radius

    def alpha(x, y):
        over_x, over_y = abs(x - middle_x) - reach_x, abs(y - middle_y) - reach_y
        outside = math.hypot(max(over_x, 0.0), max(over_y, 0.0))
        return coverage(outside + min(max(over_x, over_y), 0.0) - radius)

    return alpha, (left, top, left + width, top + height)


def straight(start, end):
    length = math.dist(start, end)
    step_x, step_y = (end[0] - start[0]) / length, (end[1] - start[1]) / length

    def nearest(x, y):
        along = min(length, max(0.0, (x - start[0]) * step_x + (y - start[1]) * step_y))
        return math.hypot(x - start[0] - along * step_x, y - start[1] - along * step_y), along

    return length, nearest


def quarter_arc(center, radius, first_angle):
    quarter = math.pi / 2

    def nearest(x, y):
        turned = (math.atan2(y - center[1], x - center[0]) - first_angle) % (2 * math.pi)
        if turned > quarter:
            turned = quarter if turned - quarter < 2 * math.pi - turned else 0.0
        angle = first_angle + turned
        distance = math.hypot(x - center[0] - radius * math.cos(angle), y - center[1] - radius * math.sin(angle))
        return distance, radius * turned

    return radius * quarter, nearest


def stroke(points, width):
    half = width / 2
    pieces = [straight(start, end) for start, end in zip(points, points[1:])]

    def alpha(x, y):
        return coverage(min(nearest(x, y)[0] for _, nearest in pieces) - half)

    across, down = [point[0] for point in points], [point[1] for point in points]
    return alpha, (min(across) - half, min(down) - half, max(across) + half, max(down) + half)


def dashed_box(left, top, width, height, radius, line, dash, gap):
    right, bottom = left + width, top + height
    inner_left, inner_right = left + radius, right - radius
    inner_top, inner_bottom = top + radius, bottom - radius
    quarter = math.pi / 2
    pieces = [
        straight((inner_left, top), (inner_right, top)),
        quarter_arc((inner_right, inner_top), radius, -quarter),
        straight((right, inner_top), (right, inner_bottom)),
        quarter_arc((inner_right, inner_bottom), radius, 0.0),
        straight((inner_right, bottom), (inner_left, bottom)),
        quarter_arc((inner_left, inner_bottom), radius, quarter),
        straight((left, inner_bottom), (left, inner_top)),
        quarter_arc((inner_left, inner_top), radius, 2 * quarter),
    ]
    total = sum(length for length, _ in pieces)
    dashes = [[start, min(start + dash, total)] for start in range(0, math.ceil(total), dash + gap)]
    if len(dashes) > 1 and dashes[-1][1] >= total:
        dashes[0][0] = dashes.pop()[0] - total
    half = line / 2

    def alpha(x, y):
        distance, position, offset = math.inf, 0.0, 0.0
        for length, nearest in pieces:
            found, along = nearest(x, y)
            if found < distance:
                distance, position = found, offset + along
            offset += length
        if distance > half + 1:
            return 0.0
        inside = max(min(at - start, end - at) for start, end in dashes for at in (position, position - total))
        return min(coverage(distance - half), coverage(-inside))

    return alpha, (left - half, top - half, right + half, bottom + half)


def paint(pixels, shape, color):
    alpha, (left, top, right, bottom) = shape
    channels = len(color)
    for y in range(max(0, int(top) - 1), min(SIZE, int(bottom) + 2)):
        for x in range(max(0, int(left) - 1), min(SIZE, int(right) + 2)):
            amount = alpha(x + 0.5, y + 0.5)
            if amount <= 0.0:
                continue
            first = (y * SIZE + x) * channels
            for channel in range(channels):
                old = pixels[first + channel]
                pixels[first + channel] = round(old + (color[channel] - old) * amount)


def draw(colors, convert):
    background, paper, ink, accent = [convert(color) for color in colors]
    pixels = bytearray(bytes(background) * (SIZE * SIZE))
    paint(pixels, rounded_box(170, 150, 684, 724, 96), paper)
    paint(pixels, stroke([(290, 512), (734, 512)], 54), ink)
    paint(pixels, stroke([(462, 300), (512, 258), (512, 434)], 54), ink)
    paint(pixels, dashed_box(400, 590, 224, 196, 40, 44, 92, 52), accent)
    return pixels


def halve(size, pixels):
    half, row = size // 2, size * 3
    smaller = bytearray(half * half * 3)
    for y in range(half):
        upper = 2 * y * row
        lower = upper + row
        for index in range(half * 3):
            first = (index // 3) * 6 + index % 3
            total = pixels[upper + first] + pixels[upper + first + 3] + pixels[lower + first] + pixels[lower + first + 3]
            smaller[y * half * 3 + index] = (total + 2) // 4
    return smaller


def chunk(tag, body):
    return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body))


def png(size, pixels, channels):
    stride = size * channels
    raw = b"".join(b"\x00" + bytes(pixels[start : start + stride]) for start in range(0, size * stride, stride))
    head = struct.pack(">IIBBBBB", size, size, 8, 2 if channels == 3 else 0, 0, 0, 0)
    return SIGNATURE + chunk(b"IHDR", head) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")


def write_json(path, value):
    path.write_bytes((json.dumps(value, indent=2) + "\n").encode("utf-8"))


def luminosity(value):
    return [{"appearance": "luminosity", "value": value}]


def icon_entries():
    phone = {"idiom": "universal", "platform": "ios", "size": "1024x1024"}
    entries = [
        {"filename": LIGHT, **phone},
        {"appearances": luminosity("dark"), "filename": "AppIcon-dark.png", **phone},
        {"appearances": luminosity("tinted"), "filename": "AppIcon-tinted.png", **phone},
    ]
    entries += [
        {"filename": f"AppIcon-mac-{points * scale}.png", "idiom": "mac", "scale": f"{scale}x", "size": f"{points}x{points}"}
        for points in MAC_POINTS
        for scale in (1, 2)
    ]
    return entries


def color_entry(color):
    red, green, blue = (f"0x{value:02X}" for value in rgb(color))
    components = {"alpha": "1.000", "blue": blue, "green": green, "red": red}
    return {"color": {"color-space": "srgb", "components": components}, "idiom": "universal"}


def write_catalog(catalog):
    icons = catalog / "AppIcon.appiconset"
    launch = catalog / "LaunchBackground.colorset"
    icons.mkdir(parents=True, exist_ok=True)
    launch.mkdir(parents=True, exist_ok=True)
    write_json(catalog / "Contents.json", {"info": INFO})
    write_json(icons / "Contents.json", {"images": icon_entries(), "info": INFO})
    dark = {"appearances": luminosity("dark"), **color_entry(LAUNCH_DARK)}
    write_json(launch / "Contents.json", {"colors": [color_entry(LAUNCH_LIGHT), dark], "info": INFO})
    light = draw(VARIANTS["light"], rgb)
    (icons / LIGHT).write_bytes(png(SIZE, light, 3))
    (icons / "AppIcon-dark.png").write_bytes(png(SIZE, draw(VARIANTS["dark"], rgb), 3))
    (icons / "AppIcon-tinted.png").write_bytes(png(SIZE, draw(VARIANTS["tinted"], gray), 1))
    pixels = light
    for size in MAC_PIXELS:
        if size < SIZE:
            pixels = halve(size * 2, pixels)
        (icons / f"AppIcon-mac-{size}.png").write_bytes(png(size, pixels, 3))


def expected_icons():
    names = {LIGHT: SIZE, "AppIcon-dark.png": SIZE, "AppIcon-tinted.png": SIZE}
    names.update({f"AppIcon-mac-{size}.png": size for size in MAC_PIXELS})
    return names


def chunk_tags(data):
    offset = len(SIGNATURE)
    while offset + 8 <= len(data):
        length = struct.unpack(">I", data[offset : offset + 4])[0]
        yield data[offset + 4 : offset + 8]
        offset += length + 12


def icon_problem(path, size):
    if not path.is_file():
        return f"{path.name} is missing"
    data = path.read_bytes()
    if not data.startswith(SIGNATURE) or len(data) < 26 or data[12:16] != b"IHDR":
        return f"{path.name} is not a PNG"
    width, height = struct.unpack(">II", data[16:24])
    if (width, height) != (size, size):
        return f"{path.name} is {width}x{height}, expected {size}x{size}"
    if path.name == LIGHT and (data[25] in (4, 6) or b"tRNS" in chunk_tags(data)):
        return f"{path.name} must not have an alpha channel"
    return None


def check_catalog(catalog):
    icons = catalog / "AppIcon.appiconset"
    problems = [icon_problem(icons / name, size) for name, size in expected_icons().items()]
    for listing in ("AppIcon.appiconset/Contents.json", "LaunchBackground.colorset/Contents.json"):
        if not (catalog / listing).is_file():
            problems.append(f"{listing} is missing")
    return [problem for problem in problems if problem]


def main(arguments=None):
    parser = argparse.ArgumentParser(description="Generate or check the app icon and the launch color.")
    parser.add_argument("--check", action="store_true", help="only verify the files, write nothing")
    parser.add_argument("--catalog", type=Path, default=CATALOG)
    options = parser.parse_args(arguments)
    if not options.check:
        write_catalog(options.catalog)
    problems = check_catalog(options.catalog)
    for problem in problems:
        print(problem)
    print(f"brand: {len(problems)} problem(s)")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
