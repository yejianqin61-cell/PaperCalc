import XCTest
@testable import MathEditorCore

/// Optionally exports per-case replay results for the coverage report.
/// The fixture files stay the only source of expected trees and cursors.
final class InputOrderReplayManifestTests: XCTestCase {
    func testWritesPerCaseReplayManifest() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let base = root.appendingPathComponent("tests-spec/input-order")
        let casesData = try Data(contentsOf: base.appendingPathComponent("cases.json"))
        let subsetData = try Data(contentsOf: base.appendingPathComponent("executable-subset.json"))

        let cases = try XCTUnwrap(
            (JSONSerialization.jsonObject(with: casesData) as? [String: Any])?["cases"] as? [[String: Any]]
        )
        let runnable = try XCTUnwrap(
            (JSONSerialization.jsonObject(with: subsetData) as? [String: Any])?["runnable"] as? [String]
        )

        let selected = cases.filter { runnable.contains($0["id"] as? String ?? "") }
        let selectedIDs = selected.compactMap { $0["id"] as? String }
        let missing = runnable.filter { !selectedIDs.contains($0) }

        var results: [[String: Any]] = []
        var failures: [String] = []
        for item in selected {
            let id = item["id"] as? String ?? "<missing id>"
            let keys = item["keys"] as? [String] ?? []
            let tree = item["expected_tree"] as? [String: Any] ?? [:]
            let rootCell = tree["root"] as? [String: Any] ?? [:]
            let expectedNodes = ((rootCell["items"] as? [[String: Any]]) ?? []).map(parseNode)
            let cursorObject = item["expected_cursor"] as? [String: Any] ?? [:]
            let path = ((cursorObject["path"] as? [[String: Any]]) ?? []).map { entry -> CursorPath in
                let slotName = entry["slot"] as? String ?? ""
                return CursorPath(
                    atom: entry["atom"] as? Int ?? -1,
                    slot: Cell(rawValue: slotName) ?? .numerator
                )
            }
            let expectedCursor = Cursor(path: path, position: cursorObject["position"] as? Int ?? -1)

            var editor = MathEditor()
            if let settings = item["settings"] as? [String: Any],
               let operatorAutoExit = settings["operatorAutoExit"] as? Bool {
                editor.settings.operatorAutoExit = operatorAutoExit
            }
            if let selection = item["selection"] as? [String: Any] {
                let afterKeys = selection["after_keys"] as? Int ?? -1
                let selectedPath = ((selection["path"] as? [[String: Any]]) ?? []).map { entry in
                    CursorPath(
                        atom: entry["atom"] as? Int ?? -1,
                        slot: Cell(rawValue: entry["slot"] as? String ?? "") ?? .numerator
                    )
                }
                let bounds = selection["range"] as? [Int] ?? []
                for key in keys.prefix(max(0, afterKeys)) { editor.input(key) }
                let selectionAccepted = bounds.count == 2 && editor.select(range: bounds[0]..<bounds[1], in: selectedPath)
                if !selectionAccepted { failures.append("\(id): invalid fixture selection") }
                keys.dropFirst(max(0, afterKeys)).forEach { editor.input($0) }
            } else {
                keys.forEach { editor.input($0) }
            }
            let treeMatches = editor.expression == expectedNodes
            let cursorMatches = editor.cursor == expectedCursor
            let status = treeMatches && cursorMatches ? "pass" : "fail"
            if status == "fail" {
                failures.append("\(id): tree=\(treeMatches) cursor=\(cursorMatches)")
            }
            results.append([
                "id": id,
                "status": status,
                "tree_match": treeMatches,
                "cursor_match": cursorMatches,
            ])
        }

        let passed = results.filter { ($0["status"] as? String) == "pass" }.count
        let failed = results.count - passed
        let manifest: [String: Any] = [
            "schema": "papercalc.input-order-replay/0",
            "runner": "MathEditorCoreTests.InputOrderReplayManifestTests",
            "source": "tests-spec/input-order/cases.json + executable-subset.json",
            "total": results.count,
            "passed": passed,
            "failed": failed,
            "missing": missing,
            "results": results,
        ]
        if let path = ProcessInfo.processInfo.environment["PAPERCALC_REPLAY_MANIFEST"], !path.isEmpty {
            let output = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
            try output.write(to: URL(fileURLWithPath: path), options: .atomic)
        }

        XCTAssertTrue(missing.isEmpty, "runnable ids missing from cases.json: \(missing)")
        XCTAssertEqual(Set(selectedIDs), Set(runnable), "manifest ids must equal executable-subset runnable")
        XCTAssertEqual(selectedIDs.count, runnable.count, "runnable list has duplicates or missing cases")
        XCTAssertEqual(results.count, runnable.count, "manifest must cover every runnable case")
        XCTAssertTrue(failures.isEmpty, failures.joined(separator: "; "))
    }

    private func parseNode(_ object: [String: Any]) -> FormulaNode {
        let kind = object["kind"] as? String ?? ""
        switch kind {
        case "number":
            return .number(object["text"] as? String ?? "")
        case "variable", "constant":
            return .variable(object["name"] as? String ?? "")
        case "operator":
            return .operatorSymbol(object["text"] as? String ?? "")
        case "fraction":
            let numerator = ((object["numerator"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            let denominator = ((object["denominator"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            return .fraction(numerator.map(parseNode), denominator.map(parseNode))
        case "power":
            let base = ((object["base"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            let exponent = ((object["exponent"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            return .power(base.map(parseNode), exponent.map(parseNode))
        case "radical":
            let indexObject = object["index"] as? [String: Any]
            let index = indexObject?["items"] as? [[String: Any]]
            let radicand = ((object["radicand"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            return .radical(index: index?.map(parseNode), radicand: radicand.map(parseNode))
        case "log":
            let baseObject = object["base"] as? [String: Any]
            let base = baseObject?["items"] as? [[String: Any]]
            let argument = ((object["argument"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            return .log(base: base?.map(parseNode), argument: argument.map(parseNode))
        case "integral":
            let lower = ((object["lower"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            let upper = ((object["upper"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            let body = ((object["body"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            return .integral(lower: lower.map(parseNode), upper: upper.map(parseNode), body: body.map(parseNode), variable: object["variable"] as? String ?? "x")
        case "sum":
            let lower = ((object["lower"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            let upper = ((object["upper"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            let body = ((object["body"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            return .sum(lower: lower.map(parseNode), upper: upper.map(parseNode), body: body.map(parseNode))
        case "derivative":
            let body = ((object["body"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            return .derivative(variable: object["variable"] as? String ?? "x", body: body.map(parseNode))
        case "abs":
            let content = ((object["content"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            let close = CloseState(rawValue: object["close"] as? String ?? "") ?? .ghost
            return .abs(content.map(parseNode), close: close)
        case "function":
            let argument = ((object["argument"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            let close = CloseState(rawValue: object["close"] as? String ?? "") ?? .ghost
            return .function(object["name"] as? String ?? "", argument.map(parseNode), close: close)
        case "paren":
            let content = ((object["content"] as? [String: Any])?["items"] as? [[String: Any]]) ?? []
            let close = CloseState(rawValue: object["close"] as? String ?? "") ?? .ghost
            return .paren(content.map(parseNode), close: close)
        default:
            return .number("<unsupported:\(kind)>")
        }
    }
}
