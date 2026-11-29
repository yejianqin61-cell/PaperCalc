# T-C2 逐条回放证据（Swift 测试写出 manifest）

## 1. Where this task sits

- **Phase 1 编辑器原型**：现有 `testGeneratedExecutableInputOrderCases` 只给"整条测试通过/失败"，无法证明 16 条各自都回放过。
- **本任务移动 R-1 结构化编辑器**：新增一个测试，把每条可执行用例的 `id` 与 `pass/fail` 写成机器可读的 `replay-results.json`，供 T-C3 汇总。
- **前置**：T-C1 的 16 条清单。**后续**：T-C3 的 PRD §5.1 规则覆盖报告。

## 2. What the developer needs to know

**Read first**

- `Tests/MathEditorCoreTests/MathEditorCoreTests.swift` — 现有用例回放与 `parseNode` 的写法，直接复用同一序列化约定。
- `tests-spec/input-order/cases.json` — 独立期望树与光标，禁止从 `MathEditor` 反推。
- `tests-spec/input-order/executable-subset.json` — `runnable` 是唯一执行名单；`blocked` 不得被执行。
- `tests-spec/input-order/SPEC.md` §1–§2 — 树/光标 JSON 的形状。

**Settled**

- 只新增测试文件，不改 `MathEditorCore` 源码，不改已有断言，不改 `cases.json` / `executable-subset.json`。
- 测试必须断言：manifest 的 id 集合与 `runnable` **完全相等**，数量相等，无重复。
- 失败也先写 manifest，再让测试失败；失败信息带 `id`。
- manifest 内容必须确定：按 `cases.json` 顺序输出，JSON key 排序，无时间戳，重复运行字节一致。

**Edges and seam**

- 新文件 `Tests/MathEditorCoreTests/InputOrderReplayManifestTests.swift`；产物 `tests-spec/input-order/replay-results.json`。
- 缝：T-C3 读取 `replay-results.json` 的 `results[].id/status`，不解析 XCTest 文本。

**Run**

- `docker run --rm -v "${PWD}:/workspace" -w /workspace swift:6.0 bash -lc 'swift build && swift test'`
- 或 `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/test-linux.ps1`

**Unknowns**

- 若写文件路径解析不到仓库根（`#filePath` 在 Linux/macOS 的差异），停下来报路径，不要改成写 `/tmp` 让报告读不到。
- 若 `runnable` 里有键不在 `supported_keys`，不要回放，按 manifest 之外的错误上报。

## 3. The workflow

1. 读现有测试与 SPEC，用一句话复述：为每条可执行用例留下独立的 pass/fail 证据。
2. 新增测试类，读取 `cases.json` 与 `executable-subset.json`。
3. 按 `runnable` 过滤，逐条构造 `MathEditor`、重放按键、序列化树与光标、与期望深比较。
4. 每条记录 `{id, status, detail}`；累计 passed/failed；先写 `replay-results.json`。
5. 断言 id 集合与 `runnable` 相等、无重复；断言 failed 为空。
6. 在 Docker 里跑全量测试，确认 8 个测试全绿、16/16 pass；提交。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | 16 条可执行用例 | manifest 16 条，全部 `pass` | `replay-results.json` |
| 2 | IO-006 嵌套分数 | `pass`，树与光标按 `cases.json` | `MathEditor.input` |
| 3 | 故意把一条期望改错（仅本地验证后还原） | 该条 `fail`，其余继续，测试最终失败 | manifest |
| 4 | `runnable` 数量与 manifest 数量 | 完全相等 | 测试断言 |
| 5 | 连续跑两次 | manifest 字节一致 | 文件内容 |
