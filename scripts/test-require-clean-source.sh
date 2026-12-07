#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
task_dir="$(mktemp -d "${TMPDIR:-/tmp}/papercalc-clean-source.XXXXXX")"
trap 'rm -rf "$task_dir"' EXIT
git init -q "$task_dir"
printf 'original\n' > "$task_dir/tracked"
git -C "$task_dir" add tracked
git -C "$task_dir" -c user.name=Test -c user.email=test@example.invalid commit -qm initial

check() { bash "$repo_root/scripts/require-clean-source.sh" "$task_dir"; }
expect_rejected() {
  if check > /dev/null 2>&1; then
    printf 'Expected dirty source to be rejected\n' >&2
    exit 1
  fi
}

check
printf 'modified\n' > "$task_dir/tracked"
expect_rejected
[[ "$(cat "$task_dir/tracked")" == modified ]]
git -C "$task_dir" add tracked
expect_rejected
git -C "$task_dir" reset -q HEAD -- tracked
printf 'original\n' > "$task_dir/tracked"
printf 'keep\n' > "$task_dir/untracked"
expect_rejected
[[ "$(cat "$task_dir/untracked")" == keep ]]
printf 'Clean source accepted; modified, staged and untracked files rejected and preserved.\n'
