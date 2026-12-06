#!/bin/bash
set -euo pipefail

source_dir="${1:?source checkout path is required}"
changes="$(git -C "$source_dir" status --porcelain --untracked-files=normal)"
if [[ -n "$changes" ]]; then
  printf 'Source checkout has local changes; preserve or remove them before building: %s\n' "$source_dir" >&2
  printf '%s\n' "$changes" >&2
  exit 1
fi
