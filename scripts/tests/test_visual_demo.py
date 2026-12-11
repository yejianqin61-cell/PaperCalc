import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
FETCH_SCRIPT = REPO / "scripts" / "fetch-cloud-demo.py"
WORKFLOW_FILE = REPO / ".github" / "workflows" / "visual-demo.yml"
UI_TEST_FILE = REPO / "ios" / "PaperCalcAppUITests" / "VisualBaselineUITests.swift"


class VisualDemoWorkflowTests(unittest.TestCase):
    def test_workflow_is_manual_dispatch_only_and_covers_all_requirements(self):
        self.assertTrue(WORKFLOW_FILE.is_file())
        text = WORKFLOW_FILE.read_text(encoding="utf-8")
        self.assertIn("workflow_dispatch:", text)
        self.assertNotRegex(text, r"(?m)^\s*push\s*:")
        self.assertNotRegex(text, r"(?m)^\s*pull_request\s*:")
        self.assertIn("--time 9:41", text)
        self.assertIn("--batteryLevel 100", text)
        self.assertIn("--cellularBars 4", text)
        self.assertIn("recordVideo --codec=h264", text)
        self.assertIn('kill -INT "$REC_PID"', text)
        self.assertIn("if: always()", text)
        self.assertIn("name: visual-redesign-evidence", text)
        for preset in ("iphone-se", "iphone-16", "iphone-pro-max", "ipad"):
            self.assertIn(preset, text)
        for appearance in ("light", "dark"):
            self.assertIn(appearance, text)

    def test_expected_shot_list_matches_swift_ui_test_declarations(self):
        completed = subprocess.run(
            [sys.executable, str(FETCH_SCRIPT), "--list-shots"],
            cwd=str(REPO),
            capture_output=True,
            text=True,
            timeout=15,
        )
        self.assertEqual(completed.returncode, 0, completed.stderr)
        lines = [line.strip() for line in completed.stdout.splitlines() if line.strip()]
        self.assertEqual(lines[0], "visual-redesign-demo.mp4")
        self.assertEqual(len(lines), 1 + 4 * 2 * 9)

        swift_text = UI_TEST_FILE.read_text(encoding="utf-8")
        swift_shots = re.findall(r'"(\d{2}-[a-z0-9-]+\.png)"', swift_text)
        unique_shots = sorted(set(swift_shots))
        self.assertEqual(len(unique_shots), 9)
        for shot in unique_shots:
            self.assertTrue(any(line.endswith(f"/{shot}") for line in lines), shot)

    def test_check_mode_fails_without_gh_and_passes_with_fake_gh(self):
        with tempfile.TemporaryDirectory() as empty_dir:
            env = dict(os.environ, PATH=empty_dir)
            failed = subprocess.run(
                [sys.executable, str(FETCH_SCRIPT), "--check", "--ref", "feat/visual-redesign"],
                cwd=str(REPO),
                env=env,
                capture_output=True,
                text=True,
                timeout=15,
            )
            self.assertNotEqual(failed.returncode, 0)
            self.assertIn("gh", failed.stderr)

            fake_gh = Path(empty_dir) / "gh"
            fake_gh.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
            fake_gh.chmod(0o755)
            passed = subprocess.run(
                [sys.executable, str(FETCH_SCRIPT), "--check", "--ref", "feat/visual-redesign"],
                cwd=str(REPO),
                env=env,
                capture_output=True,
                text=True,
                timeout=15,
            )
            self.assertEqual(passed.returncode, 0, passed.stderr)
            self.assertIn("visual-demo.yml", passed.stdout)
            self.assertIn("visual-redesign-evidence", passed.stdout)

    def test_fetch_downloads_artifacts_even_when_watch_reports_partial_failure(self):
        with tempfile.TemporaryDirectory() as scratch:
            fake_bin = Path(scratch) / "bin"
            fake_bin.mkdir()
            out_dir = Path(scratch) / "out"
            state_file = Path(scratch) / "dispatched"
            fake_gh = fake_bin / "gh"
            fake_gh.write_text(
                "#!/bin/sh\n"
                'cmd="$1"\n'
                'sub="$2"\n'
                'if [ "$cmd" = "run" ] && [ "$sub" = "list" ]; then\n'
                f'  if [ -f "{state_file.as_posix()}" ]; then\n'
                '    printf \'[{"databaseId": 202}]\'\n'
                "  else\n"
                '    printf \'[{"databaseId": 101}]\'\n'
                "  fi\n"
                "  exit 0\n"
                "fi\n"
                'if [ "$cmd" = "workflow" ] && [ "$sub" = "run" ]; then\n'
                f'  touch "{state_file.as_posix()}"\n'
                "  exit 0\n"
                "fi\n"
                'if [ "$cmd" = "run" ] && [ "$sub" = "watch" ]; then\n'
                "  exit 1\n"
                "fi\n"
                'if [ "$cmd" = "run" ] && [ "$sub" = "download" ]; then\n'
                f'  mkdir -p "{out_dir.as_posix()}"\n'
                f'  printf "mp4" > "{(out_dir / "visual-redesign-demo.mp4").as_posix()}"\n'
                "  exit 0\n"
                "fi\n"
                "exit 2\n",
                encoding="utf-8",
            )
            fake_gh.chmod(0o755)
            env = dict(os.environ, PATH=f"{fake_bin}{os.pathsep}{os.environ.get('PATH', '')}")
            completed = subprocess.run(
                [
                    sys.executable,
                    str(FETCH_SCRIPT),
                    "--ref",
                    "feat/visual-redesign",
                    "--output-dir",
                    str(out_dir),
                ],
                cwd=str(REPO),
                env=env,
                capture_output=True,
                text=True,
                timeout=20,
            )
            self.assertEqual(completed.returncode, 1)
            self.assertTrue((out_dir / "visual-redesign-demo.mp4").is_file())
            self.assertIn("downloaded: visual-redesign-demo.mp4", completed.stdout)


if __name__ == "__main__":
    unittest.main()
