import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

GATE_DIR = Path(__file__).resolve().parents[1]
REPO = GATE_DIR.parents[1]
GATE = GATE_DIR / "gate.py"
STAGES = ("rules", "typecheck", "swift")
TIMEOUT = 180

SCREEN = "Sources/PaperCalcUI/App/Screen.swift"
NOTES = "Sources/PaperCalcUI/App/Notes.swift"
WORKFLOW = ".github/workflows/ci.yml"

BASELINE = {
    SCREEN: [
        "import SwiftUI",
        "",
        "struct Screen: View {",
        "    var body: some View {",
        "        VStack {",
        '            Text("结果")',
        '                .accessibilityIdentifier("calculation-result")',
        '            Button("历史") {} // legacy note from before the redesign',
        '                .accessibilityIdentifier("history-open")',
        '            TextField("", text: $value)',
        r'                .accessibilityIdentifier("matrix-\(name)-\(row)")',
        "        }",
        "    }",
        "}",
    ],
    NOTES: ["/*", "legacy block", "*/", "struct Notes {}"],
    "Sources/MathEditorCore/Editor.swift": ["public struct Editor {", "    public var value = 0", "}"],
    "Sources/MathSolverCore/Engine.swift": ["public enum Engine {}"],
    "ios/PaperCalcApp/App.swift": ["import SwiftUI", "struct PaperApp {}"],
    "ios/PaperCalcAppUITests/UITests.swift": ["import XCTest", 'let historyIdentifier = "history-open"'],
    WORKFLOW: ["name: CI  # legacy", "on: push"],
    ".gitignore": ["__pycache__/"],
    "README.md": ["# PaperCalc"],
}


def isolated_env():
    env = {
        key: value
        for key, value in os.environ.items()
        if not key.upper().startswith("GIT_") and key.upper() not in ("PYTHONIOENCODING", "PYTHONUTF8")
    }
    env["PYTHONDONTWRITEBYTECODE"] = "1"
    return env


def remove_tree(path):
    def make_writable(function, target, _):
        os.chmod(target, stat.S_IWRITE)
        function(target)

    shutil.rmtree(path, onerror=make_writable)


class Result:
    def __init__(self, completed):
        self.code = completed.returncode
        self.output = completed.stdout.decode("utf-8", "replace") + completed.stderr.decode("utf-8", "replace")


def run_gate(script, cwd, *arguments, env=None):
    completed = subprocess.run(
        [sys.executable, str(script), *arguments],
        cwd=str(cwd),
        env=env or isolated_env(),
        capture_output=True,
        timeout=TIMEOUT,
    )
    return Result(completed)


class GateCase(unittest.TestCase):
    def setUp(self):
        self.assertTrue(GATE.is_file(), f"{GATE} does not exist yet")

    def assert_rejected(self, result, *mentions):
        self.assertNotEqual(result.code, 0, result.output)
        self.assertNotIn("Traceback", result.output)
        for mention in mentions:
            self.assertIn(mention, result.output)


class ArgumentTests(GateCase):
    def test_brief_case_3_unknown_stage_lists_the_valid_stages(self):
        self.assert_rejected(run_gate(GATE, REPO, "--only", "nope"), *STAGES)

    def test_only_without_a_stage_name_is_rejected(self):
        self.assert_rejected(run_gate(GATE, REPO, "--only"))

    def test_unknown_option_is_rejected(self):
        self.assert_rejected(run_gate(GATE, REPO, "--no-such-option"))


class MissingDockerTests(GateCase):
    def setUp(self):
        super().setUp()
        git = shutil.which("git")
        if git is None:
            self.skipTest("git is not installed")
        self.reduced_path = os.pathsep.join([str(Path(sys.executable).parent), str(Path(git).parent)])
        if shutil.which("docker", path=self.reduced_path):
            self.skipTest("docker shares a directory with git or python on this machine")

    def run_without_docker(self, stage):
        env = isolated_env()
        env["PATH"] = self.reduced_path
        return run_gate(GATE, REPO, "--only", stage, env=env)

    def test_typecheck_fails_loudly_instead_of_passing(self):
        self.assert_rejected(self.run_without_docker("typecheck"), "typecheck")

    def test_swift_fails_loudly_instead_of_passing(self):
        self.assert_rejected(self.run_without_docker("swift"), "swift")


class RulesStageTests(GateCase):
    def setUp(self):
        super().setUp()
        if shutil.which("git") is None:
            self.skipTest("git is not installed")
        scratch = Path(tempfile.mkdtemp(prefix="papercalc-gate-"))
        self.addCleanup(remove_tree, scratch)
        self.root = scratch / "沙盒 repo"
        self.root.mkdir()
        global_config = scratch / "gitconfig"
        global_config.write_text("", encoding="utf-8")
        self.env = isolated_env()
        self.env.update(
            GIT_CONFIG_GLOBAL=str(global_config),
            GIT_CONFIG_NOSYSTEM="1",
            GIT_CEILING_DIRECTORIES=str(scratch),
        )
        shutil.copytree(
            GATE_DIR,
            self.root / "scripts" / "gate",
            ignore=shutil.ignore_patterns("tests", "__pycache__", ".build"),
        )
        for relative, lines in BASELINE.items():
            self.write(relative, lines)
        self.git("init", "-q")
        self.git("symbolic-ref", "HEAD", "refs/heads/main")
        for key, value in (
            ("user.name", "gate test"),
            ("user.email", "gate@example.invalid"),
            ("core.autocrlf", "false"),
            ("commit.gpgsign", "false"),
        ):
            self.git("config", key, value)
        self.commit("baseline")
        self.git("checkout", "-q", "-b", "feat/sandbox")

    def git(self, *arguments):
        completed = subprocess.run(
            ["git", *arguments], cwd=str(self.root), env=self.env, capture_output=True, timeout=TIMEOUT
        )
        self.assertEqual(completed.returncode, 0, completed.stderr.decode("utf-8", "replace"))

    def write(self, relative, lines, newline="\n"):
        target = self.root / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes("".join(line + newline for line in lines).encode("utf-8"))

    def commit(self, message):
        self.git("add", "-A")
        self.git("commit", "-q", "-m", message)

    def screen(self, replace=None, append=()):
        lines = list(BASELINE[SCREEN])
        for number, text in (replace or {}).items():
            lines[number - 1] = text
        return lines + list(append)

    def screen_without_history_identifier(self):
        return [line for line in BASELINE[SCREEN] if '"history-open"' not in line]

    def gate(self, **extra_env):
        script = self.root / "scripts" / "gate" / "gate.py"
        return run_gate(script, self.root, "--only", "rules", env=dict(self.env, **extra_env))

    def assert_passes(self):
        result = self.gate()
        self.assertEqual(result.code, 0, result.output)
        return result

    def assert_reports(self, result, filename, line):
        self.assert_rejected(result, filename)
        self.assertRegex(result.output, re.escape(filename) + r"\D{0,12}?" + str(line) + r"(?!\d)")

    def test_untouched_branch_passes_and_ends_with_a_stage_summary(self):
        result = self.assert_passes()
        tail = [line for line in result.output.splitlines() if line.strip()][-5:]
        self.assertTrue(any("rules" in line for line in tail), result.output)

    def test_new_code_without_comments_passes(self):
        self.write(
            "Sources/PaperCalcUI/App/Links.swift",
            ['let help = "https://example.com/帮助//a"', 'let banner = "/* not a comment */"'],
        )
        self.commit("links")
        self.assert_passes()

    def test_brief_case_2_committed_comment_is_reported_with_file_and_line(self):
        self.write(SCREEN, self.screen(append=["let answer = 42 // why"]))
        self.commit("comment")
        self.assert_reports(self.gate(), "Screen.swift", 15)

    def test_uncommitted_comment_is_reported(self):
        self.write(SCREEN, self.screen(append=["let answer = 42 // why"]))
        self.assert_reports(self.gate(), "Screen.swift", 15)

    def test_untracked_file_is_checked(self):
        self.write("Sources/PaperCalcUI/App/Draft.swift", ["struct Draft {}", "// scratch"])
        self.assert_reports(self.gate(), "Draft.swift", 2)

    def test_file_with_a_chinese_name_is_checked(self):
        self.write("Sources/PaperCalcUI/App/草稿.swift", ["struct Draft {}", "// scratch"])
        self.commit("chinese file name")
        self.assert_rejected(self.gate(), ".swift")

    def test_new_workflow_comment_is_reported(self):
        self.write(WORKFLOW, BASELINE[WORKFLOW] + ["env: {}  # why"])
        self.assert_reports(self.gate(), "ci.yml", 3)

    def test_old_comments_on_untouched_lines_are_ignored(self):
        self.write(SCREEN, self.screen(replace={6: '            Text("答案")'}))
        self.write(WORKFLOW, ["name: CI  # legacy", "on: pull_request"])
        self.commit("edit around old comments")
        self.assert_passes()

    def test_edited_line_that_still_carries_a_comment_is_reported(self):
        edited = '            Button("记录") {} // legacy note from before the redesign'
        self.write(SCREEN, self.screen(replace={8: edited}))
        self.assert_reports(self.gate(), "Screen.swift", 8)

    def test_line_added_inside_an_old_block_comment_is_reported(self):
        self.write(NOTES, ["/*", "legacy block", "fresh remark", "*/", "struct Notes {}"])
        self.assert_reports(self.gate(), "Notes.swift", 3)

    def test_pure_rename_does_not_resurface_old_comments(self):
        self.git("mv", SCREEN, "Sources/PaperCalcUI/App/HomeScreen.swift")
        self.commit("rename")
        self.assert_passes()

    def test_markdown_headings_are_not_comments(self):
        self.write("README.md", ["# PaperCalc", "## Build"])
        self.assert_passes()

    def test_committed_core_module_edit_fails(self):
        self.write("Sources/MathEditorCore/Editor.swift", ["public struct Editor {", "    public var value = 1", "}"])
        self.commit("touch core")
        self.assert_rejected(self.gate(), "MathEditorCore")

    def test_untracked_file_in_a_core_module_fails(self):
        self.write("Sources/MathSolverCore/Extra.swift", ["public enum Extra {}"])
        self.assert_rejected(self.gate(), "MathSolverCore")

    def test_deleting_a_core_module_file_fails(self):
        (self.root / "Sources/MathSolverCore/Engine.swift").unlink()
        self.assert_rejected(self.gate(), "MathSolverCore")

    def test_removing_an_identifier_fails_and_names_it(self):
        self.write(SCREEN, self.screen_without_history_identifier())
        self.commit("drop identifier")
        self.assert_rejected(self.gate(), "history-open")

    def test_identifier_moved_to_another_file_passes(self):
        self.write(SCREEN, self.screen_without_history_identifier())
        self.write(
            "Sources/PaperCalcUI/App/Toolbar.swift",
            [
                "import SwiftUI",
                "struct Toolbar: View {",
                "    var body: some View {",
                '        Button("历史") {}',
                '            .accessibilityIdentifier("history-open")',
                "    }",
                "}",
            ],
        )
        self.commit("move identifier")
        self.assert_passes()

    def test_renaming_an_interpolated_variable_keeps_the_identifier(self):
        renamed = r'                .accessibilityIdentifier("matrix-\(title)-\(index)")'
        self.write(SCREEN, self.screen(replace={11: renamed}))
        self.assert_passes()

    def test_missing_baseline_branch_fails_closed(self):
        self.git("branch", "-m", "main", "trunk")
        self.assert_rejected(self.gate())

    def test_remote_main_is_enough_when_there_is_no_local_main(self):
        self.git("update-ref", "refs/remotes/origin/main", "main")
        self.git("branch", "-q", "-D", "main")
        self.assert_passes()
        self.write("Sources/PaperCalcUI/App/Draft.swift", ["// scratch"])
        self.commit("comment")
        self.assert_reports(self.gate(), "Draft.swift", 1)

    def test_chinese_comment_on_a_legacy_console_does_not_crash(self):
        self.write("Sources/PaperCalcUI/App/Draft.swift", ["// 中文说明"])
        self.assert_rejected(self.gate(PYTHONIOENCODING="cp1252"), "Draft.swift")

    def test_crlf_checkout_keeps_line_numbers_and_ignores_old_comments(self):
        self.git("config", "core.autocrlf", "true")
        for relative, lines in BASELINE.items():
            self.write(relative, lines, newline="\r\n")
        self.assert_passes()
        self.write(SCREEN, self.screen(append=["let answer = 42 // why"]), newline="\r\n")
        self.assert_reports(self.gate(), "Screen.swift", 15)


if __name__ == "__main__":
    unittest.main()
