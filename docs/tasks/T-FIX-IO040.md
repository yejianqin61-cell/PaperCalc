# T-FIX-IO040: Recursive nested function editing

## 1. Where this task sits

- Phase 1 editor prototype: edit formula cells through nested structures.
- This task fixes nested cursor paths and ghost-close handling in MathEditorCore.
- Starts from current main plus queued summary commit; unlocks IO-040 replay.

## 2. What the developer needs to know

**Read first**
- `Sources/MathEditorCore/MathEditor.swift` — current editor operations.
- `Tests/MathEditorCoreTests/MathEditorCoreTests.swift` — fixture replay and assertions.
- `tests-spec/input-order/cases.json` — independent IO-040 expected tree and cursor.
- `tests-spec/input-order/SPEC.md` — path and nearest-ancestor ghost rules.

**Settled**
- Do not alter test fixtures; SPEC §4.3 defines `)` matching.
- Cursor paths are atom index plus slot at every level.

**Edges and seam**
- Change recursive cell editing and close matching in `MathEditorCore` only.
- Keep public formula and cursor shapes stable.

**Run**
- `./scripts/test-linux.ps1` — Docker build and full Swift tests.
- `python -I tests-spec/input-order/report_executable_subset.py` — replayable count.

**Unknowns**
- If IO-040 conflicts with PRD §5.1, stop and report exact fixture and rule.
- Do not expand supported keys beyond nested editing.

## 3. The workflow

1. Read this brief and restate its task in one line.
2. Add a failing nested-function regression test based on IO-040.
3. Implement recursive cell lookup and replacement for every path level.
4. Make `)` update the nearest matching ghost ancestor and return outside it.
5. Run the Docker test script and executable-subset report.
6. Commit the fix with the configured Ye Jianqin identity.

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| IO-040 | `sin`, `cos`, `3`, `)` | `sin(cos(3))`, both closes real, root cursor after function | `MathEditor.input` |
| nested fraction | function then fraction and denominator tokens | Exact fixture tree and nested cursor | `MathEditor.input` |
| empty close | unmatched `)` | Tree and cursor unchanged | `MathEditor.input` |
