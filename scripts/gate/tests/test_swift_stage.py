import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

GATE_DIR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(GATE_DIR))

import container
import swift_tests


class SwiftStageTests(unittest.TestCase):
    def test_without_a_filter_every_test_runs(self):
        self.assertNotIn("--filter", swift_tests.script([]))

    def test_each_filter_is_passed_shell_quoted(self):
        script = swift_tests.script(["PaperCalcUITests.ResultTypesetterTests", "a; false"])
        self.assertIn("--filter PaperCalcUITests.ResultTypesetterTests", script)
        self.assertIn("--filter 'a; false'", script)

    def test_a_run_that_executed_no_test_does_not_count_as_passing(self):
        executed = re.compile(swift_tests.EXECUTED_SOMETHING)
        self.assertIsNone(executed.search("\t Executed 0 tests, with 0 failures (0 unexpected)"))
        self.assertIsNotNone(executed.search("\t Executed 1 test, with 0 failures (0 unexpected)"))
        self.assertIsNotNone(executed.search("\t Executed 1212 tests, with 0 failures (0 unexpected)"))

    def test_a_filter_without_the_swift_stage_is_rejected(self):
        completed = subprocess.run(
            [sys.executable, str(GATE_DIR / "gate.py"), "--only", "rules", "--filter", "X"],
            capture_output=True,
        )
        self.assertEqual(completed.returncode, 2)
        self.assertIn(b"--filter", completed.stderr)

    def test_native_linux_runner_is_used_when_docker_is_absent_and_swift_is_present(self):
        with tempfile.TemporaryDirectory() as fake_bin:
            for tool in ("bash", "swift", "swiftc"):
                path = Path(fake_bin) / tool
                path.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
                path.chmod(0o755)
            previous = os.environ.get("PATH", "")
            os.environ["PATH"] = fake_bin
            try:
                if sys.platform.startswith("linux"):
                    self.assertTrue(container.run_shell("probe", "exit 0"))
            finally:
                os.environ["PATH"] = previous


if __name__ == "__main__":
    unittest.main()
