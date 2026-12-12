import json
import re
import shlex
import tempfile
from dataclasses import dataclass
from pathlib import Path

import container

STUBS = "scripts/gate/stubs"
NEGATIVE = "scripts/gate/negative"
GENERATED = "generated"
OUTPUT = "/tmp/papercalc-typecheck"
CONDITION = re.compile(r"^\s*#(if|elseif)\b")
PREVIEW = re.compile(r"^(\s*)#Preview\b.*\{\s*$")
RESOURCE_BUNDLE = "import Foundation\n\nextension Bundle {\n    static var module: Bundle { .main }\n}\n"


@dataclass(frozen=True)
class Unit:
    module: str
    sources: tuple
    full: bool = False


def stub(module):
    return Unit(module, (f"{STUBS}/{module}",))


SHARED = (
    stub("PlatformShim"),
    stub("CoreText"),
    Unit("MathEditorCore", ("Sources/MathEditorCore",)),
    stub("MathSolverCore"),
)


def application(kit, tests):
    return (
        stub(kit),
        stub("SwiftUI"),
        stub("SwiftMath"),
        stub("Charts"),
        stub("XCUIStub"),
        Unit("PaperCalcUI", ("Sources/PaperCalcUI", f"{GENERATED}/PaperCalcUI"), full=True),
        Unit("PaperCalcApp", ("ios/PaperCalcApp",), full=True),
        Unit(tests, (f"ios/{tests}",), full=True),
    )


PLATFORMS = {
    "ios": ("PAPERCALC_IOS", application("UIKit", "PaperCalcAppUITests")),
    "macos": ("PAPERCALC_MACOS", application("AppKit", "PaperCalcMacUITests")),
}


def rewrite(relative, text):
    is_ui_test = relative.startswith("ios/") and "UITests/" in relative
    lines = []
    for number, line in enumerate(text.split("\n"), 1):
        if CONDITION.match(line):
            line = line.replace("os(iOS)", "PAPERCALC_IOS").replace("os(macOS)", "PAPERCALC_MACOS")
        preview = PREVIEW.match(line)
        if preview:
            line = f"{preview[1]}@MainActor @ViewBuilder private func papercalcPreview{number}() -> some View {{"
        if is_ui_test and line.strip() == "import XCTest":
            line = "import XCUIStub"
        lines.append(line)
    return "\n".join(lines)


def swift_files(root, directories):
    found = []
    for directory in directories:
        found += sorted(path.relative_to(root).as_posix() for path in (root / directory).rglob("*.swift"))
    return found


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


def negative_samples(repo):
    directory = repo / NEGATIVE
    expected = json.loads((directory / "expected.json").read_text(encoding="utf-8"))
    present = {path.relative_to(directory).as_posix() for path in directory.rglob("*.swift")}
    if present != set(expected):
        raise SystemExit(f"typecheck: {NEGATIVE}/expected.json disagrees about {sorted(present ^ set(expected))}")
    return expected


def stage_sources(repo, root):
    units = list(SHARED) + [unit for _, group in PLATFORMS.values() for unit in group]
    directories = {directory for unit in units for directory in unit.sources} | {NEGATIVE}
    for relative in swift_files(repo, sorted(directories)):
        write(root / relative, rewrite(relative, (repo / relative).read_text(encoding="utf-8")))
    write(root / GENERATED / "PaperCalcUI" / "ResourceBundle.swift", RESOURCE_BUNDLE)


def compiler(platform, flag, output_dir=OUTPUT):
    words = ["swiftc", "-swift-version", "6", "-suppress-warnings"]
    if flag:
        words += ["-D", flag]
    return words + ["-I", f"{output_dir}/shared", "-I", f"{output_dir}/{platform}"]


def quoted(words):
    return " ".join(shlex.quote(word) for word in words)


def build_step(root, unit, platform, flag, output_dir=OUTPUT):
    directory = f"{output_dir}/{platform}"
    words = compiler(platform, flag, output_dir) + ["-parse-as-library", "-wmo", "-module-name", unit.module]
    words += ["-emit-module", "-emit-module-path", f"{directory}/{unit.module}.swiftmodule"]
    if unit.full:
        words += ["-c", "-o", f"{directory}/{unit.module}.o"]
    return f"step {platform}/{unit.module} " + quoted(words + swift_files(root, unit.sources))


def reject_step(name, message, platform, flag, output_dir=OUTPUT):
    words = compiler(platform, flag, output_dir) + ["-module-name", "Sample", "-emit-sil", "-o", "/dev/null", f"{NEGATIVE}/{name}"]
    return f"reject {platform}/{name} {shlex.quote(message)} " + quoted(words)


def shell_helpers(src_dir):
    return f"""cd {shlex.quote(src_dir)} || exit 2
status=0
step() {{
  label=$1
  shift
  if "$@"; then echo "ok     $label"; else echo "FAILED $label"; return 1; fi
}}
reject() {{
  label=$1
  expected=$2
  shift 2
  if output=$("$@" 2>&1); then
    echo "FAILED $label was accepted but must be rejected"
    status=1
  elif printf '%s' "$output" | grep -qF -- "$expected"; then
    echo "ok     $label rejected"
  else
    echo "FAILED $label was rejected for another reason"
    printf '%s\\n' "$output"
    status=1
  fi
}}"""


def script(root, negatives, stage_dir="/stage", output_dir=OUTPUT):
    blocks = [("shared", None, SHARED)] + [(name, flag, group) for name, (flag, group) in PLATFORMS.items()]
    lines = [shell_helpers(f"{stage_dir}/src"), f"mkdir -p {quoted(f'{output_dir}/{name}' for name, _, _ in blocks)}"]
    for name, flag, group in blocks:
        steps = " &&\n  ".join(build_step(root, unit, name, flag, output_dir) for unit in group)
        lines += [f"build_{name}() {{", f"  {steps}", "}"]
    lines += ["build_shared || exit 1"]
    for platform, (flag, _) in PLATFORMS.items():
        lines += [f"if build_{platform}; then"]
        lines += [
            f"  {reject_step(name, message, platform, flag, output_dir)}"
            for name, message in sorted(negatives.items())
            if name.split("/")[0] in ("shared", platform)
        ]
        lines += ["else", "  status=1", "fi"]
    lines += ["exit $status"]
    return "\n".join(lines) + "\n"


def run(repo):
    repo = Path(repo)
    negatives = negative_samples(repo)
    with tempfile.TemporaryDirectory(prefix="papercalc-typecheck-", ignore_cleanup_errors=True) as temporary:
        stage = Path(temporary)
        root = stage / "src"
        stage_sources(repo, root)
        if container.has_docker():
            write(stage / "typecheck.sh", script(root, negatives))
            return container.run(
                "typecheck",
                ["-v", f"{stage}:/stage:ro", container.IMAGE, "bash", "/stage/typecheck.sh"],
                rewrite=lambda line: line.replace("/stage/src/", ""),
            )
        if container.has_native_linux_swift():
            stage_posix = stage.as_posix()
            script_path = stage / "typecheck.sh"
            write(script_path, script(root, negatives, stage_dir=stage_posix, output_dir=(stage / "out").as_posix()))
            return container.run_shell(
                "typecheck",
                f"bash {shlex.quote(script_path.as_posix())}",
                rewrite=lambda line: line.replace(f"{stage_posix}/src/", ""),
            )
        return container.run("typecheck", [])
