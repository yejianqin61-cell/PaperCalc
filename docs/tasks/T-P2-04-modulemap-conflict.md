# T-P2-04 移除 XCFramework 模块映射冲突

## 1. Where this task sits

- Phase 1 移除重复模块映射输出：PR #7 的 iOS Simulator 构建及计算链路通过 CI。
- This task moves R-1 避免共享 `module.modulemap` 输出 and R-2 保持桥接链路可用.
- Starts after plan and failing CI baseline are recorded. Blocks CI re-verification and summary.

## 2. What the developer needs to know

**Read first**

- `scripts/build-libbf-xcframework.sh` — libbf header/module map packaging.
- `scripts/build-symengine-xcframework.sh` — the module map retained by the other XCFramework.
- `Sources/LibBFBridge/LibBFBridge.c` — libbf is consumed through a C header include.
- `.github/workflows/ci.yml` — required macOS and Simulator checks.

**Settled**

- CI run 46343829370 fails because both XCFramework processors output `include/module.modulemap`.
- Swift imports `LibBFBridge`; it does not import `LibBF` directly.
- Preserve the libbf header and static library; leave SymEngine packaging unchanged.

**Edges and seam**

- Touch only libbf packaging and this task's plan/summary documents.
- Seam: existing macOS CI package, iOS Simulator and App demo steps.

**Run**

- `bash scripts/build-libbf-xcframework.sh`
- CI executes `swift test`, iOS `xcodebuild test -only-testing:MathSolverCoreTests`, and the PaperCalcApp scheme.

**Unknowns**

- Windows cannot run Apple framework tooling. If CI cannot compile the C header include or link libbf, stop and inspect the first compiler/linker error.

## 3. The workflow

1. Read part 2 and restate the task: remove only libbf's unused module map while preserving its C header and library.
2. Record the red baseline: job 141601403490 reports duplicate `include/module.modulemap` outputs.
3. Remove libbf module map creation and copying from the build script.
4. Check the diff to confirm SymEngine packaging and libbf headers/libraries remain.
5. Commit the focused fix with the configured Git identity.
6. Push to PR #7 and inspect all required macOS CI steps.

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | Run 46343829370 iOS package build | Duplicate output is reproduced | SwiftPM Simulator build |
| 2 | Updated iOS package tests | No duplicate map; test build succeeds | SwiftPM Simulator build |
| 3 | `MathSolverCoreTests` | Reference calculations pass | iOS Simulator |
| 4 | PaperCalcApp UI scheme | `2^0.5` result assertion passes | iOS Simulator |
| 5 | macOS `swift test` | Package tests pass | macOS SwiftPM |
