import json
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(SCRIPTS / "gate"))
sys.path.insert(0, str(SCRIPTS / "brand"))

import make_icons
import rules

SIGNATURE = b"\x89PNG\r\n\x1a\n"


def chunks(path):
    data = path.read_bytes()
    assert data[:8] == SIGNATURE
    offset = 8
    while offset < len(data):
        length = struct.unpack(">I", data[offset : offset + 4])[0]
        yield data[offset + 4 : offset + 8], data[offset + 8 : offset + 8 + length]
        offset += length + 12


def header(path):
    return struct.unpack(">IIBB", dict(chunks(path))[b"IHDR"][:10])


def rgb_reader(path):
    width = header(path)[0]
    raw = zlib.decompress(b"".join(body for tag, body in chunks(path) if tag == b"IDAT"))
    stride = width * 3 + 1

    def pixel(x, y):
        assert raw[y * stride] == 0
        start = y * stride + 1 + x * 3
        return tuple(raw[start : start + 3])

    return pixel


def flat_png(size, color_type):
    channels = {2: 3, 6: 4}[color_type]
    raw = (b"\x00" + b"\x80" * (size * channels)) * size

    def chunk(tag, body):
        return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body))

    head = struct.pack(">IIBBBBB", size, size, 8, color_type, 0, 0, 0)
    return SIGNATURE + chunk(b"IHDR", head) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b"")


class BrandAssetTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.workspace = tempfile.TemporaryDirectory()
        cls.generated = Path(cls.workspace.name) / "generated"
        make_icons.write_catalog(cls.generated)

    @classmethod
    def tearDownClass(cls):
        cls.workspace.cleanup()

    def copy(self):
        target = Path(self.workspace.name) / self.id().rsplit(".", 1)[-1]
        shutil.copytree(self.generated, target)
        return target

    def icon(self, catalog, name):
        return catalog / "AppIcon.appiconset" / name

    def test_freshly_generated_assets_pass(self):
        self.assertEqual(make_icons.check_catalog(self.generated), [])

    def test_the_three_ios_icons_have_the_required_format(self):
        self.assertEqual(header(self.icon(self.generated, "AppIcon-light.png")), (1024, 1024, 8, 2))
        self.assertEqual(header(self.icon(self.generated, "AppIcon-dark.png")), (1024, 1024, 8, 2))
        self.assertEqual(header(self.icon(self.generated, "AppIcon-tinted.png")), (1024, 1024, 8, 0))

    def test_the_light_icon_matches_the_prototype(self):
        pixel = rgb_reader(self.icon(self.generated, "AppIcon-light.png"))
        blue, white, ink = (0x2F, 0x6B, 0xFF), (0xFF, 0xFF, 0xFF), (0x11, 0x11, 0x11)
        self.assertEqual(pixel(20, 20), blue)
        self.assertEqual(pixel(240, 300), white)
        self.assertEqual(pixel(400, 512), ink)
        self.assertEqual(pixel(512, 350), ink)
        self.assertEqual(pixel(480, 590), blue)
        self.assertEqual(pixel(558, 590), white)
        self.assertEqual(pixel(512, 688), white)

    def test_every_listed_icon_file_exists(self):
        listing = json.loads(self.icon(self.generated, "Contents.json").read_text(encoding="utf-8"))
        for entry in listing["images"]:
            with self.subTest(entry=entry):
                pixels = int(entry["size"].split("x")[0]) * int(entry.get("scale", "1x")[0])
                self.assertEqual(header(self.icon(self.generated, entry["filename"]))[:2], (pixels, pixels))

    def test_the_launch_color_has_a_light_and_a_dark_value(self):
        path = self.generated / "LaunchBackground.colorset" / "Contents.json"
        colors = json.loads(path.read_text(encoding="utf-8"))["colors"]
        values = [tuple(c["color"]["components"][name] for name in ("red", "green", "blue")) for c in colors]
        self.assertEqual(values, [("0xF2", "0xF2", "0xF7"), ("0x00", "0x00", "0x00")])
        self.assertEqual(colors[1]["appearances"], [{"appearance": "luminosity", "value": "dark"}])

    def test_a_missing_dark_icon_is_reported(self):
        catalog = self.copy()
        self.icon(catalog, "AppIcon-dark.png").unlink()
        self.assertEqual(make_icons.check_catalog(catalog), ["AppIcon-dark.png is missing"])

    def test_an_alpha_channel_on_the_light_icon_is_reported(self):
        catalog = self.copy()
        self.icon(catalog, "AppIcon-light.png").write_bytes(flat_png(1024, 6))
        self.assertEqual(make_icons.check_catalog(catalog), ["AppIcon-light.png must not have an alpha channel"])

    def test_a_wrong_size_is_reported(self):
        catalog = self.copy()
        self.icon(catalog, "AppIcon-light.png").write_bytes(flat_png(512, 2))
        self.assertEqual(make_icons.check_catalog(catalog), ["AppIcon-light.png is 512x512, expected 1024x1024"])

    def test_check_mode_exits_nonzero_and_writes_nothing(self):
        catalog = Path(self.workspace.name) / "absent"
        completed = subprocess.run(
            [sys.executable, str(SCRIPTS / "brand" / "make_icons.py"), "--check", "--catalog", str(catalog)],
            capture_output=True,
        )
        self.assertEqual(completed.returncode, 1)
        self.assertFalse(catalog.exists())

    def test_the_rules_stage_checks_the_catalog_when_the_repo_has_the_generator(self):
        repo = Path(self.workspace.name) / "repo"
        repo.mkdir()
        self.assertEqual(rules.brand_asset_problems(repo, None), [])
        marker = repo / "scripts" / "brand" / "make_icons.py"
        marker.parent.mkdir(parents=True)
        marker.write_text("", encoding="utf-8")
        self.assertIn(
            "ios/PaperCalcApp/Assets.xcassets: AppIcon-light.png is missing", rules.brand_asset_problems(repo, None)
        )
        shutil.copytree(self.generated, repo / "ios" / "PaperCalcApp" / "Assets.xcassets")
        self.assertEqual(rules.brand_asset_problems(repo, None), [])
        self.assertIn(rules.brand_asset_problems, rules.CHECKS)


if __name__ == "__main__":
    unittest.main()
