# Phase 1 Docker and CI verification

## 1. Where this task sits
- Phase 1 makes MathEditorCore build and test on a non-Mac host.
- This task adds repeatable Linux checks, case replay and guarded macOS CI.
- Starts from the current `main`; waits on green local Docker and GitHub runs.

## 2. What the developer needs to know
**Read first**
- `Package.swift` — Swift tools version and targets.
- `Tests/MathEditorCoreTests/MathEditorCoreTests.swift` — current behavior tests.
- `tests-spec/input-order/report_executable_subset.py` — source for runnable IDs.
- `tests-spec/input-order/cases.json` — independent expected trees and cursors.

**Settled**
- Use official Swift 6 Docker image for Linux checks.
- Replay all and only the generated executable subset; never edit case expectations.
- macOS runs only on main pushes and manual dispatch.

**Edges and seam**
- Touch scripts, tests, workflow and summary only as needed for Linux compatibility.
- Keep MathEditorCore free of UI and calculation dependencies.

**Run**
- `python -I tests-spec/input-order/report_executable_subset.py`
- `./scripts/test-linux.ps1` and `docker run ... swift test` as documented in script.

**Unknowns**
- Docker image tag or SwiftPM incompatibility: stop if an official Swift image cannot build.
- GitHub permission or billing blocks a run: report the exact run status; do not alter repository access.

## 3. The workflow
1. Read this brief and restate the goal in one line.
2. Add the repeatable Docker script and run `swift build` and `swift test`.
3. Replay generated runnable input cases against their expected tree and cursor.
4. Add Linux and guarded macOS jobs with concurrency cancellation.
5. Push to main and inspect both job results.
6. Write a dated Markdown summary and commit each intent with local identity.

## 4. The test cases
| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | Docker Swift package build | Build succeeds | SwiftPM |
| 2 | Docker Swift package tests | All tests pass | XCTest |
| 3 | Generated runnable case IDs | Every case replays exactly | MathEditor.input |
| 4 | Push to feature branch or PR | Linux job runs | GitHub Actions |
| 5 | Push to main or manual run | macOS job builds iOS target and tests | GitHub Actions |
