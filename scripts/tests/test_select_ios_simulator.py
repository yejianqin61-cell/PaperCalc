import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from select_ios_simulator import select_device


class SelectSimulatorTests(unittest.TestCase):
    def test_phone_default_selection_keeps_existing_preference(self):
        data = {"devices": {
            "com.apple.CoreSimulator.SimRuntime.iOS-18-0": [
                {"name": "iPhone 16", "udid": "phone", "isAvailable": True},
                {"name": "iPad Pro 13-inch (M4)", "udid": "pad", "isAvailable": True},
            ],
            "com.apple.CoreSimulator.SimRuntime.iOS-19-0": [
                {"name": "iPhone 17", "udid": "new", "isAvailable": True},
            ],
        }}
        self.assertEqual(select_device(data, "iphone")[2], "phone")
        self.assertEqual(select_device(data, "ipad")[2], "pad")

    def test_large_ipad_required_and_unavailable_is_ignored(self):
        data = {"devices": {"com.apple.CoreSimulator.SimRuntime.iOS-18-0": [
            {"name": "iPad mini", "udid": "mini", "isAvailable": True},
            {"name": "iPad Pro 13-inch (M4)", "udid": "unavailable", "isAvailable": False},
        ]}}
        self.assertIsNone(select_device(data, "ipad"))
        data["devices"]["com.apple.CoreSimulator.SimRuntime.iOS-18-0"].append(
            {"name": "iPad Pro (12.9-inch) (6th generation)", "udid": "large", "isAvailable": True}
        )
        self.assertEqual(select_device(data, "ipad")[2], "large")

    def test_presets_pick_se_standard_pro_pro_max_and_ipad(self):
        data = {"devices": {"com.apple.CoreSimulator.SimRuntime.iOS-18-2": [
            {"name": "iPhone SE (3rd generation)", "udid": "se", "isAvailable": True},
            {"name": "iPhone 16", "udid": "p16", "isAvailable": True},
            {"name": "iPhone 16 Pro", "udid": "p16pro", "isAvailable": True},
            {"name": "iPhone 16 Pro Max", "udid": "p16max", "isAvailable": True},
            {"name": "iPad Pro 13-inch (M4)", "udid": "ipad13", "isAvailable": True},
        ]}}
        self.assertEqual(select_device(data, preset="iphone-se")[2], "se")
        self.assertEqual(select_device(data, preset="iphone-16")[2], "p16")
        self.assertEqual(select_device(data, preset="iphone-pro")[2], "p16pro")
        self.assertEqual(select_device(data, preset="iphone-pro-max")[2], "p16max")
        self.assertEqual(select_device(data, preset="ipad")[2], "ipad13")


if __name__ == "__main__":
    unittest.main()
