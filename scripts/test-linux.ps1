$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
# ponytail: use the same official Swift container locally and in CI to avoid host toolchain drift.
docker run --rm -v "${repo}:/workspace" -w /workspace swift:6.0 bash -lc 'swift build && swift test'
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
