import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
FETCH_SCRIPT = REPO / "scripts" / "fetch-showcase-video.py"
WORKFLOW_FILE = REPO / ".github" / "workflows" / "showcase-video.yml"
UI_TEST_FILE = REPO / "ios" / "PaperCalcAppUITests" / "VisualBaselineUITests.swift"


class ShowcaseVideoWorkflowTests(unittest.TestCase):
    def test_workflow_is_manual_cached_clean_and_outputs_dual_mp4(self):
        self.assertTrue(WORKFLOW_FILE.is_file())
        text = WORKFLOW_FILE.read_text(encoding="utf-8")
        self.assertIn("workflow_dispatch:", text)
        self.assertNotRegex(text, r"(?m)^\s*push\s*:")
        self.assertNotRegex(text, r"(?m)^\s*pull_request\s*:")
        self.assertIn("actions/cache@v4", text)
        self.assertIn(".build/LibBF.xcframework", text)
        self.assertIn(".build/SymEngine.xcframework", text)
        self.assertIn("--time 9:41", text)
        self.assertIn("testShowcaseRecording", text)
        self.assertIn("recordVideo --codec=h264", text)
        self.assertIn('kill -INT "$REC_PID"', text)
        self.assertIn("papercalc-showcase-hd.mp4", text)
        self.assertIn("papercalc-showcase-wechat.mp4", text)
        self.assertIn("name: papercalc-showcase-video", text)

    def test_ui_test_defines_showcase_recording_method(self):
        swift_text = UI_TEST_FILE.read_text(encoding="utf-8")
        self.assertIn("func testShowcaseRecording()", swift_text)
        self.assertIn("ui-ready-epoch.txt", swift_text)
        self.assertIn("ui-end-epoch.txt", swift_text)

    def test_check_mode_reports_workflow_and_artifact(self):
        with tempfile.TemporaryDirectory() as fake_dir:
            fake_gh = Path(fake_dir) / "gh"
            fake_gh.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
            fake_gh.chmod(0o755)
            env = dict(os.environ, PATH=fake_dir)
            completed = subprocess.run(
                [sys.executable, str(FETCH_SCRIPT), "--check", "--ref", "main"],
                cwd=str(REPO),
                env=env,
                capture_output=True,
                text=True,
                timeout=15,
            )
            self.assertEqual(completed.returncode, 0, completed.stderr)
            self.assertIn("showcase-video.yml", completed.stdout)
            self.assertIn("papercalc-showcase-video", completed.stdout)


if __name__ == "__main__":
    unittest.main()
