#!/usr/bin/env python3
import argparse
import json
import shutil
import subprocess
import sys
import time
from pathlib import Path

WORKFLOW = "showcase-video.yml"
ARTIFACT = "papercalc-showcase-video"


def current_branch(repo: Path) -> str:
    completed = subprocess.run(
        ["git", "rev-parse", "--abbrev-ref", "HEAD"],
        cwd=str(repo),
        capture_output=True,
        text=True,
    )
    branch = completed.stdout.strip()
    return branch if completed.returncode == 0 and branch and branch != "HEAD" else "main"


def check_environment(ref: str, output_dir: str) -> int:
    gh = shutil.which("gh")
    if gh is None:
        print("missing: gh — install GitHub CLI from https://cli.github.com and run: gh auth login", file=sys.stderr)
        return 1
    print(f"1. gh workflow run {WORKFLOW} --ref {ref}")
    print(f"2. gh run list --workflow {WORKFLOW} --branch {ref} --limit 1 --json databaseId,status")
    print("3. gh run watch <run-id> --exit-status")
    print(f"4. gh run download <run-id> --name {ARTIFACT} --dir {output_dir}")
    return 0


def peek_current_run_id(gh: str, ref: str):
    completed = subprocess.run(
        [gh, "run", "list", "--workflow", WORKFLOW, "--branch", ref, "--limit", "1", "--json", "databaseId"],
        capture_output=True,
        text=True,
    )
    if completed.returncode == 0 and completed.stdout.strip():
        entries = json.loads(completed.stdout)
        if entries:
            return str(entries[0]["databaseId"])
    return None


def latest_run_id(gh: str, ref: str, previous_id):
    for _ in range(15):
        completed = subprocess.run(
            [gh, "run", "list", "--workflow", WORKFLOW, "--branch", ref, "--limit", "1", "--json", "databaseId"],
            capture_output=True,
            text=True,
        )
        if completed.returncode == 0 and completed.stdout.strip():
            entries = json.loads(completed.stdout)
            if entries:
                run_id = str(entries[0]["databaseId"])
                if run_id != previous_id:
                    return run_id
        time.sleep(2)
    return None


def run_fetch(ref: str, output_dir: Path) -> int:
    gh = shutil.which("gh")
    if gh is None:
        print("missing: gh — install GitHub CLI from https://cli.github.com and run: gh auth login", file=sys.stderr)
        return 1
    previous_id = peek_current_run_id(gh, ref)
    dispatch = subprocess.run([gh, "workflow", "run", WORKFLOW, "--ref", ref])
    if dispatch.returncode != 0:
        return dispatch.returncode
    run_id = latest_run_id(gh, ref, previous_id)
    if run_id is None:
        print(f"failed to locate newly triggered workflow run for {WORKFLOW} on {ref}", file=sys.stderr)
        return 1
    print(f"Watching workflow run {run_id}...")
    watch = subprocess.run([gh, "run", "watch", run_id, "--exit-status"])
    if output_dir.exists():
        shutil.rmtree(output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    download = subprocess.run(
        [gh, "run", "download", run_id, "--name", ARTIFACT, "--dir", str(output_dir)]
    )
    if download.returncode != 0:
        return download.returncode
    files = sorted(path.relative_to(output_dir).as_posix() for path in output_dir.rglob("*") if path.is_file())
    for item in files:
        print(f"downloaded: {item}")
    return watch.returncode


def main(argv=None) -> int:
    repo = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser(description="Trigger and download PaperCalc clean showcase video")
    parser.add_argument("--ref", default=None, help="git branch or ref to dispatch")
    parser.add_argument("--output-dir", default=".build/showcase-demo", help="directory for downloaded artifacts")
    parser.add_argument("--check", action="store_true", help="check gh availability and print steps")
    args = parser.parse_args(argv)

    ref = args.ref or current_branch(repo)
    if args.check:
        return check_environment(ref, args.output_dir)
    return run_fetch(ref, Path(args.output_dir))


if __name__ == "__main__":
    raise SystemExit(main())
