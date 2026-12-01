# P3-01 follow-up plan — insertion absorption boundaries

Date: 2026-12-01
Baseline: PR #11 at `1e9dd72`

## Plan

1. Add behavior assertions for `pow`, `sq`, and `fraction` at operator and incomplete-structure boundaries, plus `abs` ghost-close conversion.
2. Run the focused core suite and verify the assertions fail against the current implementation.
3. Use one shared completeness predicate for all absorption call sites; convert the nearest abs ghost close to real.
4. Run core tests, build, fixture validator, and inspect replay output.

Proof: the new assertions and existing P3-01 fixtures pass. Scope excludes other input rules and UI interaction.

# P3-01 follow-up brief — complete preceding atoms and abs close

## 1. Where this task sits

- Phase 3 editor input rules; preserve the SPEC §4.1 absorption contract and §4.3 ghost-close contract.
- Correct the P3-01 insertion behavior at the existing `MathEditor.input(_:)` seam.
- Starts from PR #11 head `1e9dd72`; blocks dependent P3-02 work until merged.

## 2. What the developer needs to know

**Read first**
- `tests-spec/input-order/SPEC.md` — independent absorption and close-state rules.
- `Sources/MathEditorCore/MathEditor.swift` — absorption call sites and close replacement.
- `Tests/MathEditorCoreTests/MathEditorCoreTests.swift` — behavior test seam.

**Settled**
- Absorption is only the immediately preceding complete atom; operators and incomplete structures are excluded (SPEC §4.1).
- `)` changes the nearest ancestor ghost close to real; abs, paren, and function obey that rule (SPEC §4.3).

**Edges and seam**
- Use `MathEditor.input(_:)`; fix shared eligibility logic used by fraction/pow/sq.
- Leave rendering, UI interaction, and evaluation unchanged.

**Run**
- `swift test --scratch-path C:\Temp\p301-fix-build --filter MathEditorCoreTests`
- `swift build --scratch-path C:\Temp\p301-fix-build`

**Unknowns**
- If a structure's completeness cannot be determined from SPEC §4.1 slots, stop and report the node and rule; do not infer.

## 3. The workflow

1. Read this brief and restate the boundary fix.
2. Add the operator and incomplete-structure tests, then observe them fail.
3. Add the abs close test and observe it fail.
4. Apply the shared eligibility and abs-close fixes.
5. Run the focused core suite, build, and `python -I tests-spec/input-order/validate_input_order_cases.py`.
6. Commit each intent and summarize the result.

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | `x,+,pow` | operator remains; empty power follows it | `input(_:)` |
| 2 | `x,pow,right,sq` | incomplete power remains; square follows it | `input(_:)` |
| 3 | `fraction,right,pow` | empty fraction remains; power follows it | `input(_:)` |
| 4 | `x,+,fraction` and `fraction,right,fraction` | operator and incomplete fraction are not absorbed | `input(_:)` |
| 5 | `abs,x,)` | abs close is real; cursor follows abs | `input(_:)` |
