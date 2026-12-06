# One command for the whole input-order case report:
#   1. refresh executable-subset.json (reusing report_executable_subset.py)
#   2. run the Swift tests in Docker (tests write replay-results.json)
#   3. build the PRD section 5.1 coverage report from the manifest
$ErrorActionPreference = 'Stop'
$env:PYTHONIOENCODING = 'utf-8'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$logDir = Join-Path $repo '.build'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir 'input-order-replay.log'

Push-Location $repo
try {
    python -I tests-spec/input-order/report_executable_subset.py
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    $previousErrorAction = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $output = & docker run --rm -v "${repo}:/workspace" -w /workspace -e PAPERCALC_REPLAY_MANIFEST=/workspace/tests-spec/input-order/replay-results.json swift:6.0 bash -lc 'swift build && swift test' 2>&1
    $testExit = $LASTEXITCODE
    $ErrorActionPreference = $previousErrorAction
    $text = ($output | ForEach-Object { $_.ToString() }) -join "`n"
    [IO.File]::WriteAllText($log, $text, [Text.UTF8Encoding]::new($false))
    Write-Host $text

    python -I tests-spec/input-order/report_rule_coverage.py --test-log $log --test-exit-code $testExit
    $reportExit = $LASTEXITCODE
    if ($reportExit -ne 0) { exit $reportExit }
    exit $testExit
}
finally {
    Pop-Location
}
