import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "scripts" / "run-ios.sh"
FOUR_TOOLS = ("xcodebuild", "xcrun", "xcodegen", "cmake")


class RunIosScriptTests(unittest.TestCase):
    def setUp(self):
        self.bash = shutil.which("bash")
        if self.bash is None:
            self.skipTest("bash is not installed")

    def run_script(self, *arguments, tools=()):
        with tempfile.TemporaryDirectory() as fake_bin:
            for name in tools:
                target = Path(fake_bin) / name
                target.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
                target.chmod(0o755)
            env = dict(os.environ, PATH=fake_bin)
            completed = subprocess.run(
                [self.bash, str(SCRIPT), *arguments],
                cwd=str(REPO),
                env=env,
                capture_output=True,
                timeout=30,
            )
            output = completed.stdout.decode("utf-8", "replace") + completed.stderr.decode("utf-8", "replace")
            return completed.returncode, output

    def test_script_file_exists(self):
        self.assertTrue(SCRIPT.is_file(), f"{SCRIPT} does not exist")

    def test_check_with_missing_xcodebuild_and_xcodegen_reports_both_and_exits_nonzero(self):
        code, output = self.run_script("--check", tools=("xcrun", "cmake"))
        self.assertNotEqual(code, 0, output)
        self.assertIn("xcodebuild", output)
        self.assertIn("xcodegen", output)
        self.assertNotIn("missing: xcrun", output)
        self.assertNotIn("missing: cmake", output)

    def test_check_with_empty_path_reports_all_four_tools(self):
        code, output = self.run_script("--check", tools=())
        self.assertNotEqual(code, 0, output)
        for tool in FOUR_TOOLS:
            self.assertIn(tool, output)

    def test_check_with_four_fake_commands_exits_zero_and_prints_steps(self):
        code, output = self.run_script("--check", tools=FOUR_TOOLS)
        self.assertEqual(code, 0, output)
        self.assertIn("LibBF.xcframework", output)
        self.assertIn("SymEngine.xcframework", output)
        self.assertIn("xcodegen", output)
        self.assertIn("com.papercalc.app", output)

    def test_unknown_argument_exits_nonzero_and_prints_usage(self):
        code, output = self.run_script("--unknown-flag", tools=FOUR_TOOLS)
        self.assertNotEqual(code, 0, output)
        self.assertIn("Usage:", output)
        self.assertIn("--check", output)


if __name__ == "__main__":
    unittest.main()
