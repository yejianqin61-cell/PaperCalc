#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Build an honest execution/coverage report for the 81 input-order cases.

The report never recomputes which keys are supported: it consumes
`executable-subset.json` (written by `report_executable_subset.py`) and
`replay-results.json` (written by `InputOrderReplayManifestTests`). A case that
did not run is reported as "not executed", never as passed.

Run with `python -I`:
  python -I tests-spec/input-order/report_rule_coverage.py
  python -I tests-spec/input-order/report_rule_coverage.py \
      --test-log .build/input-order-replay.log --test-exit-code 0
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
from collections import Counter, OrderedDict

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
CASES = os.path.join(HERE, "cases.json")
COVERAGE = os.path.join(HERE, "coverage.json")
SUBSET = os.path.join(HERE, "executable-subset.json")
REPLAY = os.path.join(HERE, "replay-results.json")
OUT_JSON = os.path.join(HERE, "rule-coverage.json")
OUT_MD = os.path.join(HERE, "rule-coverage.md")
SWIFT = os.path.join(REPO, "Sources", "MathEditorCore", "MathEditor.swift")

KNOWN_REASONS = ("keys", "selection", "settings", "nested")
REASON_CN = {"keys": "按键", "selection": "选区", "settings": "设置", "nested": "嵌套"}
STATUS_CN = {"pass": "通过", "fail": "失败", "not_run": "未执行"}
CONF_CN = {
    "prd-explicit": "PRD 原文",
    "derived": "推导",
    "prd-conflict-resolved": "冲突取舍",
}
SWIFT_TEST_COMMAND = "PAPERCALC_REPLAY_MANIFEST=tests-spec/input-order/replay-results.json swift test --filter InputOrderReplayManifestTests"
WRAPPER_COMMAND = (
    "powershell -NoProfile -ExecutionPolicy Bypass "
    "-File scripts/report-input-order-cases.ps1"
)


def load_json(path):
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def relative(path):
    try:
        return os.path.relpath(path, REPO).replace(os.sep, "/")
    except ValueError:
        return path


def parse_test_log(path):
    if not path or not os.path.isfile(path):
        return {"available": False, "path": relative(path) if path else None}
    with open(path, encoding="utf-8-sig", errors="replace") as handle:
        text = handle.read()
    executed = re.findall(r"Executed (\d+) tests?, with (\d+) failures?", text)
    test_cases = sorted(re.findall(r"Test Case '([^']+)' (passed|failed)", text))
    return {
        "available": True,
        "path": relative(path),
        "executed_tests": int(executed[-1][0]) if executed else None,
        "failed_tests": int(executed[-1][1]) if executed else None,
        "test_cases": [{"name": name, "status": status} for name, status in test_cases],
    }


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--test-log", default=None, help="captured swift test output")
    parser.add_argument("--test-exit-code", type=int, default=None)
    return parser.parse_args()


def add_error(errors, message):
    errors.append(message)


def main():
    args = parse_args()
    errors, warnings = [], []

    for path in (CASES, COVERAGE, SUBSET):
        if not os.path.isfile(path):
            print("ERROR: missing input " + relative(path), file=sys.stderr)
            return 2

    cases_doc = load_json(CASES)
    coverage = load_json(COVERAGE)
    subset = load_json(SUBSET)

    cases = cases_doc.get("cases", [])
    cases_by_id = OrderedDict()
    for case in cases:
        cid = case.get("id")
        if cid in cases_by_id:
            add_error(errors, "duplicate case id: %s" % cid)
        cases_by_id[cid] = case

    runnable = list(subset.get("runnable", []))
    blocked = dict(subset.get("blocked", {}))
    supported = set(subset.get("supported_keys", []))
    run_set = set(runnable)

    if len(runnable) != len(run_set):
        add_error(errors, "runnable list contains duplicates")
    if run_set & set(blocked):
        add_error(errors, "cases are both runnable and blocked: %s" % sorted(run_set & set(blocked)))
    missing_from_partition = set(cases_by_id) - run_set - set(blocked)
    extra_in_partition = (run_set | set(blocked)) - set(cases_by_id)
    if missing_from_partition:
        add_error(errors, "cases missing from runnable/blocked: %s" % sorted(missing_from_partition))
    if extra_in_partition:
        add_error(errors, "unknown ids in runnable/blocked: %s" % sorted(extra_in_partition))
    if subset.get("total") != len(cases):
        add_error(errors, "subset total %r != cases %d" % (subset.get("total"), len(cases)))

    for cid in runnable:
        case = cases_by_id.get(cid)
        if case is None:
            continue
        if not set(case.get("keys", [])) <= supported:
            add_error(errors, "%s is runnable but uses unsupported keys %s" % (cid, sorted(set(case["keys"]) - supported)))
        if case.get("selection") and not subset.get("selection_editing", False):
            add_error(errors, "%s is runnable but needs a selection" % cid)
        if case.get("settings") and not subset.get("editor_settings", False):
            add_error(errors, "%s is runnable but needs settings" % cid)

    computed_blocked = Counter()
    for cid, reasons in blocked.items():
        if not reasons:
            add_error(errors, "%s has an empty blocked reason list" % cid)
            continue
        for reason in reasons:
            computed_blocked[reason] += 1
            if reason not in KNOWN_REASONS:
                add_error(errors, "%s has unknown blocked reason %r" % (cid, reason))
        case = cases_by_id.get(cid)
        if case is None:
            continue
        if "keys" in reasons and set(case.get("keys", [])) <= supported:
            add_error(errors, "%s is marked keys-blocked but all keys are supported" % cid)
        if "selection" in reasons and not case.get("selection"):
            add_error(errors, "%s is marked selection-blocked but has no selection" % cid)
        if "settings" in reasons and not case.get("settings"):
            add_error(errors, "%s is marked settings-blocked but has no settings" % cid)
        if "nested" in reasons and len(case.get("expected_cursor", {}).get("path", [])) <= 1:
            add_error(errors, "%s is marked nested but cursor is at root" % cid)

    declared_counts = {k: int(v) for k, v in subset.get("blocked_reason_counts", {}).items()}
    if dict(computed_blocked) != declared_counts:
        add_error(
            errors,
            "blocked_reason_counts %r != recomputed %r" % (declared_counts, dict(computed_blocked)),
        )
    if subset.get("nested_editing") and computed_blocked.get("nested"):
        add_error(errors, "nested editing is on but cases are still nested-blocked")

    # PRD §5.1 rules come from coverage.json, never from prd_ref grouping.
    rules = OrderedDict()
    for section in ("table", "supplement"):
        for name, ids in coverage.get(section, {}).items():
            rules[name] = list(ids)
        for name, ids in coverage.get(section, {}).items():
            if len(ids) != len(set(ids)):
                add_error(errors, "rule has duplicate case ids: %s" % name)

    case_rules = {cid: [] for cid in cases_by_id}
    for name, ids in rules.items():
        for cid in ids:
            if cid not in cases_by_id:
                add_error(errors, "rule %s references unknown case %s" % (name, cid))
            else:
                case_rules[cid].append(name)
    for cid, names in case_rules.items():
        if not names:
            add_error(errors, "case %s is not mapped to any PRD rule" % cid)
        ref = cases_by_id[cid].get("prd_ref")
        if ref and ref not in rules:
            warnings.append("case %s prd_ref %r is not a coverage.json rule" % (cid, ref))

    # Replay evidence: exact id-set equality with runnable, no silent intersection.
    replay_by_id = OrderedDict()
    replay_available = os.path.isfile(REPLAY)
    if replay_available:
        replay = load_json(REPLAY)
        results = replay.get("results", [])
        for item in results:
            cid = item.get("id")
            if cid in replay_by_id:
                add_error(errors, "duplicate replay result id: %s" % cid)
            replay_by_id[cid] = item
        result_ids = set(replay_by_id)
        if result_ids != run_set:
            add_error(
                errors,
                "replay ids != runnable (missing %s, extra %s)"
                % (sorted(run_set - result_ids), sorted(result_ids - run_set)),
            )
        for cid, item in replay_by_id.items():
            if item.get("status") not in ("pass", "fail"):
                add_error(errors, "replay %s has invalid status %r" % (cid, item.get("status")))
        passed_check = sum(1 for i in replay_by_id.values() if i.get("status") == "pass")
        failed_check = sum(1 for i in replay_by_id.values() if i.get("status") == "fail")
        if replay.get("total") != len(replay_by_id):
            add_error(errors, "manifest total %r != %d results" % (replay.get("total"), len(replay_by_id)))
        if replay.get("passed") != passed_check:
            add_error(errors, "manifest passed %r != %d" % (replay.get("passed"), passed_check))
        if replay.get("failed") != failed_check:
            add_error(errors, "manifest failed %r != %d" % (replay.get("failed"), failed_check))
        if replay.get("missing"):
            add_error(errors, "manifest reports missing runnable ids: %s" % replay["missing"])
    else:
        add_error(errors, "replay-results.json missing; run the Swift tests before this report")

    # Vocabulary drift: a key list that claims more than MathEditor.input(_:) does
    # would make unsupported cases look executable.
    vocabulary = {
        "supported": sorted(supported),
        "swift_multi_char_keys": [],
        "missing_from_swift": [],
        "missing_from_supported": [],
        "single_char_close_present": False,
    }
    if os.path.isfile(SWIFT):
        with open(SWIFT, encoding="utf-8") as handle:
            swift_text = handle.read()
        start = swift_text.find("public mutating func input")
        end = swift_text.find("public var snapshot", start)
        if start < 0 or end < 0:
            warnings.append("could not locate input(_:) in MathEditor.swift; vocabulary drift unchecked")
        else:
            block = swift_text[start:end]
            literals = set(re.findall(r'"([^"]+)"', block))
            multi_literals = {item for item in literals if len(item) > 1}
            multi_supported = {item for item in supported if len(item) > 1}
            vocabulary["swift_multi_char_keys"] = sorted(multi_literals)
            vocabulary["missing_from_swift"] = sorted(multi_supported - multi_literals)
            vocabulary["missing_from_supported"] = sorted(multi_literals - multi_supported)
            vocabulary["single_char_close_present"] = ")" in literals and ")" in supported
            if vocabulary["missing_from_swift"]:
                add_error(
                    errors,
                    "supported keys not found in input(_:): %s"
                    % vocabulary["missing_from_swift"],
                )
            if vocabulary["missing_from_supported"]:
                add_error(
                    errors,
                    "input(_:) keys missing from SUPPORTED_KEYS: %s"
                    % vocabulary["missing_from_supported"],
                )
            if not vocabulary["single_char_close_present"]:
                add_error(errors, "')' is not declared in both input(_:) and SUPPORTED_KEYS")
    else:
        warnings.append("MathEditor.swift missing; vocabulary drift unchecked")

    test_run = {
        "swift_test_command": SWIFT_TEST_COMMAND,
        "wrapper_command": WRAPPER_COMMAND,
        "subset_command": "python -I tests-spec/input-order/report_executable_subset.py",
        "report_command": "python -I tests-spec/input-order/report_rule_coverage.py",
        "exit_code": args.test_exit_code,
    }
    test_log = parse_test_log(args.test_log)
    test_run.update(test_log)
    if args.test_exit_code is not None and test_log.get("available"):
        if args.test_exit_code != 0 and (test_log.get("failed_tests") or 0) == 0:
            warnings.append("swift test exited %d but log reports 0 test failures" % args.test_exit_code)

    # Per-case status. Only manifest results count as executed.
    case_rows = []
    status_by_id = {}
    for cid, case in cases_by_id.items():
        if cid in replay_by_id:
            status = replay_by_id[cid].get("status")
            note = "manifest 回放通过" if status == "pass" else "manifest 回放失败"
        elif cid in run_set:
            status = "not_run"
            note = "缺少回放结果（manifest 未产出）" if not replay_available else "manifest 未列出该用例"
        else:
            status = "not_run"
            note = "、".join(REASON_CN.get(r, r) for r in blocked.get(cid, [])) or "未执行"
        status_by_id[cid] = status
        case_rows.append(
            {
                "id": cid,
                "prd_ref": case.get("prd_ref", ""),
                "rules": case_rules.get(cid, []),
                "confidence": case.get("confidence", ""),
                "status": status,
                "blocked": blocked.get(cid, []),
                "note": note,
            }
        )

    rule_rows = []
    for name, ids in rules.items():
        passed = sum(1 for cid in ids if status_by_id.get(cid) == "pass")
        failed = sum(1 for cid in ids if status_by_id.get(cid) == "fail")
        not_run = len(ids) - passed - failed
        if failed:
            rule_status = "有失败"
        elif passed == len(ids):
            rule_status = "已通过"
        elif passed:
            rule_status = "部分验证"
        else:
            rule_status = "未执行"
        reason_counter = Counter()
        for cid in ids:
            if status_by_id.get(cid) == "not_run":
                for reason in blocked.get(cid, []):
                    reason_counter[reason] += 1
        rule_rows.append(
            {
                "rule": name,
                "cases": ids,
                "total": len(ids),
                "passed": passed,
                "failed": failed,
                "not_run": not_run,
                "status": rule_status,
                "blocked_reasons": dict(sorted(reason_counter.items())),
            }
        )

    executed = len([cid for cid in run_set if cid in replay_by_id])
    passed = sum(1 for cid in run_set if status_by_id.get(cid) == "pass")
    failed = sum(1 for cid in run_set if status_by_id.get(cid) == "fail")
    not_run = len(cases_by_id) - executed
    rule_status_counts = Counter(row["status"] for row in rule_rows)

    unsupported_key_cases = Counter()
    for cid in blocked:
        for key in set(cases_by_id[cid].get("keys", [])) - supported:
            unsupported_key_cases[key] += 1
    unsupported_keys = [
        {"key": key, "cases": count}
        for key, count in sorted(unsupported_key_cases.items(), key=lambda item: (-item[1], item[0]))
    ]

    derived = [
        {
            "id": row["id"],
            "status": row["status"],
            "prd_ref": row["prd_ref"],
        }
        for row in case_rows
        if row["confidence"] == "derived"
    ]

    report = {
        "schema": "papercalc.input-order-coverage-report/0",
        "baseline": {
            "subset_generated_from_commit": subset.get("generated_from_commit"),
        },
        "inputs": {
            "cases": relative(CASES),
            "cases_sha256": sha256(CASES),
            "coverage_sha256": sha256(COVERAGE),
            "subset_sha256": sha256(SUBSET),
            "replay": relative(REPLAY) if replay_available else None,
            "replay_sha256": sha256(REPLAY) if replay_available else None,
        },
        "totals": {
            "cases": len(cases_by_id),
            "rules": len(rule_rows),
            "runnable": len(run_set),
            "executed": executed,
            "passed": passed,
            "failed": failed,
            "not_run": not_run,
            "runnable_not_executed": len(run_set) - executed,
            "rules_passed": rule_status_counts.get("已通过", 0),
            "rules_partial": rule_status_counts.get("部分验证", 0),
            "rules_not_run": rule_status_counts.get("未执行", 0),
            "rules_failed": rule_status_counts.get("有失败", 0),
        },
        "test_run": test_run,
        "vocabulary": vocabulary,
        "blocked_reason_counts": dict(sorted(computed_blocked.items())),
        "unsupported_keys": unsupported_keys,
        "derived_cases": derived,
        "rules": rule_rows,
        "cases": case_rows,
        "consistency": {"ok": not errors, "errors": errors, "warnings": warnings},
    }

    with open(OUT_JSON, "w", encoding="utf-8", newline="\n") as handle:
        json.dump(report, handle, ensure_ascii=False, indent=2)
        handle.write("\n")

    write_markdown(report, test_log)

    print(
        "cases %d: runnable %d, executed %d, passed %d, failed %d, not run %d"
        % (
            report["totals"]["cases"],
            report["totals"]["runnable"],
            executed,
            passed,
            failed,
            not_run,
        )
    )
    print(
        "rules %d: passed %d, partial %d, not run %d, failed %d"
        % (
            report["totals"]["rules"],
            report["totals"]["rules_passed"],
            report["totals"]["rules_partial"],
            report["totals"]["rules_not_run"],
            report["totals"]["rules_failed"],
        )
    )
    print("wrote " + os.path.basename(OUT_JSON) + " and " + os.path.basename(OUT_MD))
    for message in warnings:
        print("WARNING: " + message, file=sys.stderr)
    for message in errors:
        print("ERROR: " + message, file=sys.stderr)
    if errors:
        return 2
    if failed:
        return 1
    return 0


def write_markdown(report, test_log):
    totals = report["totals"]
    test_run = report["test_run"]
    lines = []
    lines.append("# PaperCalc 输入顺序用例执行与 PRD §5.1 覆盖报告")
    lines.append("")
    lines.append(
        "基线：可执行清单生成于 `%s`；用例总数 **%d**。"
        % (report["baseline"]["subset_generated_from_commit"], totals["cases"])
    )
    lines.append("")
    lines.append("## 1. 结论")
    lines.append("")
    lines.append(
        "**%d 条用例中实际执行 %d 条，通过 %d 条，失败 %d 条，未执行 %d 条。**"
        % (totals["cases"], totals["executed"], totals["passed"], totals["failed"], totals["not_run"])
    )
    lines.append("")
    lines.append(
        "PRD §5.1 共 %d 项规则：**%d 项已通过，%d 项部分验证，%d 项未执行，%d 项有失败**。"
        % (
            totals["rules"],
            totals["rules_passed"],
            totals["rules_partial"],
            totals["rules_not_run"],
            totals["rules_failed"],
        )
    )
    lines.append("")
    lines.append(
        "未执行的 %d 条按原因拆分（一条可多因）：按键未实现 %d 条、选择区 %d 条、settings %d 条、嵌套 %d 条。"
        % (
            totals["not_run"],
            report["blocked_reason_counts"].get("keys", 0),
            report["blocked_reason_counts"].get("selection", 0),
            report["blocked_reason_counts"].get("settings", 0),
            report["blocked_reason_counts"].get("nested", 0),
        )
    )
    lines.append("")
    lines.append("## 2. 执行证据")
    lines.append("")
    lines.append("| 项 | 值 |")
    lines.append("|---|---|")
    lines.append("| 可执行清单 | `%s`（%d 条） |" % (relative(SUBSET), totals["runnable"]))
    lines.append("| 逐条 manifest | `%s`（%d 条，pass %d / fail %d） |" % (relative(REPLAY), totals["executed"], totals["passed"], totals["failed"]))
    lines.append("| `swift test` 退出码 | `%s` |" % (test_run.get("exit_code") if test_run.get("exit_code") is not None else "未提供"))
    if test_log.get("available") and test_log.get("executed_tests") is not None:
        lines.append(
            "| `swift test` 摘要 | `Executed %d tests, with %d failures` |"
            % (test_log["executed_tests"], test_log["failed_tests"])
        )
        lines.append("| 测试日志 | `%s` |" % test_log["path"])
    else:
        lines.append("| `swift test` 摘要 | 未提供日志（本报告只依赖 manifest 判定单条） |")
    lines.append("")
    lines.append("复现命令：")
    lines.append("")
    lines.append("```powershell")
    lines.append("python -I tests-spec/input-order/report_executable_subset.py")
    lines.append("powershell -NoProfile -ExecutionPolicy Bypass -File scripts/report-input-order-cases.ps1")
    lines.append("```")
    lines.append("")
    lines.append("等价的手工命令：")
    lines.append("")
    lines.append("```bash")
    lines.append("python3 -I tests-spec/input-order/report_executable_subset.py")
    lines.append(SWIFT_TEST_COMMAND + " > tests-spec/input-order/replay-test.txt 2>&1")
    lines.append("test_status=$?")
    lines.append('python3 -I tests-spec/input-order/report_rule_coverage.py --test-log tests-spec/input-order/replay-test.txt --test-exit-code "$test_status"')
    lines.append("```")
    lines.append("")
    lines.append("## 3. PRD §5.1 逐项状态")
    lines.append("")
    lines.append("| PRD 条目 | 用例 | 通过 | 未执行 | 失败 | 状态 | 未执行原因 |")
    lines.append("|---|---:|---:|---:|---:|---|---|")
    for row in report["rules"]:
        reasons = "、".join(
            "%s×%d" % (REASON_CN.get(key, key), count)
            for key, count in row["blocked_reasons"].items()
        ) or "—"
        lines.append(
            "| %s | %d | %d | %d | %d | **%s** | %s |"
            % (row["rule"], row["total"], row["passed"], row["not_run"], row["failed"], row["status"], reasons)
        )
    lines.append("")
    lines.append("状态口径：`已通过` = 该规则全部用例 pass；`部分验证` = 有 pass、无 fail、仍有未执行；`未执行` = 无 pass 无 fail；`有失败` = 至少一条 fail。")
    lines.append("")
    lines.append("## 4. 81 条逐条状态")
    lines.append("")
    lines.append("| 用例 | PRD 条目 | 状态 | 置信度 | 阻塞原因 / 说明 |")
    lines.append("|---|---|---|---|---|")
    for row in report["cases"]:
        blocked = "、".join(REASON_CN.get(key, key) for key in row["blocked"]) or "—"
        note = row["note"]
        if blocked != "—" and row["status"] == "not_run":
            note = blocked
        lines.append(
            "| %s | %s | **%s** | %s | %s |"
            % (
                row["id"],
                row["prd_ref"],
                STATUS_CN.get(row["status"], row["status"]),
                CONF_CN.get(row["confidence"], row["confidence"]),
                note,
            )
        )
    lines.append("")
    lines.append("## 5. 未执行用例卡在哪")
    lines.append("")
    lines.append("| 未实现按键 | 涉及未执行用例 |")
    lines.append("|---|---:|")
    for item in report["unsupported_keys"]:
        lines.append("| `%s` | %d |" % (item["key"], item["cases"]))
    if not report["unsupported_keys"]:
        lines.append("| — | 0 |")
    lines.append("")
    lines.append("## 6. 规范与证据说明")
    lines.append("")
    lines.append("- `IO-006`：PRD §5.1 表-01 的分数规则；`cases.json` 期望二级分母，逐条执行状态见 `replay-results.json`。")
    lines.append("- `derived` 用例共 %d 条：%s；其中本轮执行并通过的是 %s。推导用例通过只证明 `SPEC.md` 的推导规则，不等同 PRD 原文。" % (
        len(report["derived_cases"]),
        "、".join(item["id"] for item in report["derived_cases"]) or "无",
        "、".join(item["id"] for item in report["derived_cases"] if item["status"] == "pass") or "无",
    ))
    lines.append("- PRD §5.1 表-03“按 `→` 或继续输入运算符自动跳出”与补充规则“跳出格子”的冲突，仍按 `SPEC.md` §6 第 1 条取舍：默认留在格子内，`→` 跳出，`settings.operatorAutoExit` 改行为；本报告不重开该决定。")
    lines.append("- 未执行不等于通过：未进入 manifest 的用例均标为“未执行”。本报告只覆盖编辑器模型回放，不能代替模拟器或真机交互验收。")
    lines.append("")
    with open(OUT_MD, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(lines))


if __name__ == "__main__":
    sys.exit(main())
