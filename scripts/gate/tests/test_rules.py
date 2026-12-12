import sys
import tokenize
import unittest
from pathlib import Path

GATE_DIR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(GATE_DIR))

import rules


def source(*lines):
    return "\n".join(lines) + "\n"


class CommentCase(unittest.TestCase):
    path = "Sample.swift"

    def comment_lines(self, text, path=None):
        found = rules.find_comments(path or self.path, text)
        self.assertIsInstance(found, list)
        for entry in found:
            self.assertEqual(len(entry), 2, entry)
            self.assertIsInstance(entry[0], int, entry)
            self.assertIsInstance(entry[1], str, entry)
        return sorted({number for number, _ in found})

    def assert_clean(self, *lines):
        self.assertEqual(self.comment_lines(source(*lines)), [], "\n" + source(*lines))

    def assert_comment_lines(self, expected, *lines):
        self.assertEqual(self.comment_lines(source(*lines)), expected, "\n" + source(*lines))


class SwiftCommentTests(CommentCase):
    path = "Sample.swift"

    def test_brief_case_1_trailing_comment_reports_line_one(self):
        found = rules.find_comments("Sample.swift", "let a = 1 // note")
        self.assertEqual([number for number, _ in found], [1])
        self.assertIn("note", found[0][1])

    def test_brief_case_2_url_inside_string_is_not_a_comment(self):
        self.assertEqual(rules.find_comments("Sample.swift", 'let u = "https://example.com"'), [])

    def test_line_numbers_start_at_one(self):
        self.assert_comment_lines([3], "import Foundation", "", "// header")

    def test_doc_comments_and_marks_are_comments(self):
        self.assert_comment_lines([1, 3], "/// doc", "func f() {}", "// MARK: - Layout")

    def test_comment_on_a_conditional_compilation_line(self):
        self.assert_comment_lines([1], "#if os(iOS) // phone only", "#endif")

    def test_division_is_not_a_comment(self):
        self.assert_clean("var a = total / count / 2", "a /= 2")

    def test_inline_block_comment(self):
        self.assert_comment_lines([1], "let a = 1 /* inline */ + 2")

    def test_block_comment_reports_every_line_it_covers(self):
        self.assert_comment_lines([2, 3, 4], "let a = 1", "/* first", "second", "third */", "let b = 2")

    def test_nested_block_comment_stays_open_until_the_outer_close(self):
        self.assert_comment_lines([1, 2, 3], "/* outer /* inner */", "let hidden = 1", "*/", "let visible = 2")

    def test_scanning_resumes_after_a_block_comment(self):
        self.assert_comment_lines([1, 2], '/* a */ let u = "//x"', "let b = 1 // real")

    def test_unterminated_block_comment_is_reported(self):
        self.assertIn(2, self.comment_lines(source("let a = 1", "/* never closed")))

    def test_comment_markers_inside_plain_strings(self):
        self.assert_clean(
            'let a = "/* not a comment */"',
            'let b = "// not one either"',
            'let c = URL(string: "file:///tmp/a")',
            'let d = "https://example.com/a//b"',
        )

    def test_escaped_quotes_keep_the_string_open(self):
        self.assert_clean(r'let a = "say \"//hi\" now"')

    def test_comment_after_an_escaped_backslash(self):
        self.assert_comment_lines([1], r'let a = "\\" // real')

    def test_comment_after_a_url_string(self):
        self.assert_comment_lines([1], 'let u = "https://example.com" // real')

    def test_quote_inside_a_line_comment_does_not_open_a_string(self):
        self.assert_comment_lines([1, 3], "// it's \"quoted", 'let a = "ok"', "let b = 1 // real")

    def test_quote_inside_a_block_comment_does_not_open_a_string(self):
        self.assert_comment_lines([2], "let a = 1", '/* " */ let b = "//x"')

    def test_interpolation_with_nested_strings(self):
        self.assert_clean(r'let a = "x \(dict["//key"] ?? "https://example.com") y // z"')

    def test_interpolation_with_parenthesis_inside_a_nested_string(self):
        self.assert_clean(r'let a = "\(parts.joined(separator: ")"))//still string"')

    def test_comment_after_an_interpolated_string(self):
        self.assert_comment_lines([1], r'let a = "\(f("x"))" // real')

    def test_multiline_string_content_is_not_a_comment(self):
        self.assert_clean(
            'let s = """',
            "    https://example.com",
            "    // not a comment",
            "    /* nor this */",
            '    "quoted" // still inside',
            '    """',
            "let t = 1",
        )

    def test_comments_after_a_multiline_string_closes(self):
        self.assert_comment_lines(
            [3, 4], 'let s = """', "    // inside", '    """ // after close', "let t = 1 // real"
        )

    def test_escaped_triple_quote_does_not_close_a_multiline_string(self):
        self.assert_comment_lines(
            [4], 'let s = """', r'    \""" // inside', "    // inside too", '    """ // outside'
        )

    def test_interpolation_inside_a_multiline_string(self):
        self.assert_clean('let s = """', r'    \(name ?? "//x") // inside', '    """')

    def test_raw_string_with_inner_quotes_and_slashes(self):
        self.assert_clean('let r = #"say "//hi" // still"#')

    def test_comment_after_a_raw_string(self):
        self.assert_comment_lines([1], 'let r = #"a"b"# // real')

    def test_double_pound_raw_string(self):
        self.assert_clean('let r = ##"x"# // inside"##')

    def test_backslash_is_literal_in_a_raw_string(self):
        self.assert_comment_lines([1], r'let r = #"\"# // real')

    def test_interpolation_inside_a_raw_string(self):
        self.assert_clean(r'let r = #"\#(x ?? "//a") //b"#')

    def test_raw_multiline_string(self):
        self.assert_comment_lines(
            [5], 'let r = #"""', "// inside", '""" // still inside', '"""#', "let a = 1 // out"
        )

    def test_crlf_line_endings_keep_line_numbers(self):
        text = 'let a = 1\r\nlet u = "https://x"\r\nlet b = 2 // real\r\n'
        self.assertEqual(self.comment_lines(text), [3])

    def test_crlf_multiline_string(self):
        text = 'let s = """\r\n    // inside\r\n    """\r\nlet t = 1\r\n'
        self.assertEqual(self.comment_lines(text), [])

    def test_tools_version_line_in_a_package_manifest_is_a_directive(self):
        manifest = source("// swift-tools-version: 6.0", "import PackageDescription")
        self.assertEqual(self.comment_lines(manifest, "Package.swift"), [])

    def test_other_comments_in_a_package_manifest_are_still_reported(self):
        manifest = source("// swift-tools-version: 6.0", "// explain")
        self.assertEqual(self.comment_lines(manifest, "scripts/gate/Package.swift"), [2])


class PythonCommentTests(CommentCase):
    path = "tool.py"

    def test_brief_case_3_shebang_and_hash_in_string(self):
        self.assert_clean("#!/usr/bin/env python3", 'x = "#1"')

    def test_trailing_and_indented_comments(self):
        self.assert_comment_lines([1, 3], "x = 1  # why", "if x:", "    # indented", "    pass")

    def test_hash_in_every_kind_of_string(self):
        self.assert_clean(
            "a = '#'",
            'b = "a # b"',
            'c = f"{x}#{y}"',
            r'd = r"\" # still raw"',
            "e = b'#'",
            r'f = "he said \"#\""',
        )

    def test_triple_quoted_string_content(self):
        self.assert_comment_lines([4], 'x = """', "# not a comment", '"quoted" # still"""', "y = 1  # real")

    def test_docstrings_are_not_comments(self):
        self.assert_clean(
            '"""Module docstring. # not a comment"""',
            "",
            "class A:",
            "    '''",
            "    # heading inside a docstring",
            "    '''",
            "",
            "    def f(self):",
            '        """Return one."""',
            "        return 1",
        )

    def test_shebang_is_only_a_shebang_on_the_first_line(self):
        self.assert_comment_lines([2], "x = 1", "#!/usr/bin/env python3")

    def test_tool_pragmas_are_still_comments(self):
        self.assert_comment_lines([1, 2], "import os  # noqa", "x = os  # type: ignore")

    def test_comment_inside_brackets(self):
        self.assert_comment_lines([2], "items = [", "    1,  # one", "]")

    def test_apostrophe_in_a_comment_does_not_open_a_string(self):
        self.assert_comment_lines([1, 3], "# it's here", "x = '#'", "y = 2  # real")


class ShellCommentTests(CommentCase):
    path = "run.sh"

    def test_shebang_is_not_a_comment(self):
        self.assert_clean("#!/usr/bin/env bash", "set -euo pipefail")

    def test_full_line_trailing_and_after_semicolon_comments(self):
        self.assert_comment_lines([2, 3, 4], "set -e", "# setup", "echo hi # greet", "echo a;# bye")

    def test_argument_count_is_not_a_comment(self):
        self.assert_clean('if [ $# -eq 0 ]; then echo "$#"; fi', "count=$#")

    def test_length_and_trimming_expansions_are_not_comments(self):
        self.assert_clean("echo ${#name} ${#items[@]}", 'echo "${path##*/}" ${value#prefix}')

    def test_hash_inside_quotes(self):
        self.assert_clean('echo "# heading"', "echo '# heading'", r'echo "a \" # b"')

    def test_hash_in_the_middle_of_a_word(self):
        self.assert_clean(
            "curl https://example.com/page#section",
            "echo a#b",
            "n=$((16#ff))",
            r"echo \# literal",
        )

    def test_heredoc_body_is_data(self):
        self.assert_comment_lines([4], "cat <<'EOF'", "# markdown title", "EOF", "echo done # real")

    def test_multiline_double_quoted_string_is_data(self):
        self.assert_comment_lines(
            [4], 'message="line one', "# still inside the string", '"', "echo done # real"
        )


class YamlCommentTests(CommentCase):
    path = "ci.yml"

    def test_brief_case_4_trailing_comment(self):
        self.assertEqual(self.comment_lines("name: x  # why"), [1])

    def test_yaml_extension_is_also_supported(self):
        self.assertEqual(self.comment_lines("name: x  # why", ".github/workflows/demo.yaml"), [1])

    def test_full_line_and_indented_comments(self):
        self.assert_comment_lines([1, 3], "# top", "jobs:", "  # nested", "  gate: {}")

    def test_hash_inside_quoted_scalars(self):
        self.assert_clean(
            'a: "x # y"',
            "b: 'x # y'",
            "c: 'it''s # fine'",
            r'd: "say \"# hi\""',
            "e: [\"a # b\", 'c # d']",
            "f:",
            '  - "x # y"',
        )

    def test_hash_without_a_leading_space_is_not_a_comment(self):
        self.assert_clean("url: https://example.com/#anchor", "key: a#b")

    def test_apostrophe_in_a_plain_scalar_does_not_hide_a_comment(self):
        self.assert_comment_lines([1], "name: it's here  # why")

    def test_comment_after_a_workflow_expression(self):
        self.assert_comment_lines([1], "if: ${{ github.event_name == 'push' }}  # only on push")

    def test_block_scalar_outside_run_is_plain_text(self):
        self.assert_comment_lines([4], "description: |", "  # Heading", "  text # more", "name: x  # real")

    def test_shell_comment_inside_a_run_block_is_reported(self):
        self.assert_comment_lines([3], "steps:", "  - run: |", "      # build first", "      swift build")

    def test_run_block_follows_shell_quoting_rules(self):
        self.assert_clean(
            "steps:",
            "  - run: |",
            '      echo "$#" ${#VAR} https://example.com/#a',
            '      echo "# header"',
        )

    def test_comment_after_a_run_block_ends(self):
        self.assert_comment_lines([4], "a:", "  run: |", "    echo hi", "# top level")


class PowerShellCommentTests(CommentCase):
    path = "run.ps1"

    def test_line_comments(self):
        self.assert_comment_lines([1, 2], "$a = 1 # why", "# full line")

    def test_block_comment_reports_every_line(self):
        self.assert_comment_lines([1, 2, 3], "<#", "help text", "#>", "$a = 1")

    def test_hash_inside_strings(self):
        self.assert_clean(
            'Write-Host "# not"',
            "Write-Host '# not'",
            "$b = 'it''s # fine'",
            'Write-Host "say `"# hi`""',
            '$u = "https://example.com/#a"',
        )

    def test_here_strings_are_data(self):
        self.assert_comment_lines(
            [8],
            '$x = @"',
            "# not a comment",
            '"quoted" # still',
            '"@',
            "$y = @'",
            "# not either",
            "'@",
            "$z = 1 # real",
        )


class HtmlCommentTests(CommentCase):
    path = "page.html"

    def test_html_comment(self):
        self.assert_comment_lines([2], "<body>", "<!-- note -->", "</body>")

    def test_multiline_html_comment(self):
        self.assert_comment_lines([1, 2, 3], "<!--", "note", "-->", "<p>x</p>")

    def test_urls_and_visible_text_are_not_comments(self):
        self.assert_clean(
            '<a href="https://example.com/#top">https://example.com</a>',
            "<p>use // or # for notes</p>",
        )

    def test_script_element_follows_javascript_rules(self):
        self.assert_comment_lines(
            [3], "<script>", 'const u = "https://example.com";', "const a = 1; // note", "</script>"
        )

    def test_style_element_follows_css_rules(self):
        self.assert_comment_lines([2], "<style>", ".a { color: #fff; } /* note */", "</style>")


class CssCommentTests(CommentCase):
    path = "theme.css"

    def test_block_comment(self):
        self.assert_comment_lines([1, 2], "/* first", "   second */", ".a { color: red; }")

    def test_urls_strings_and_hex_colors_are_not_comments(self):
        self.assert_clean(
            ".a { background: url(https://example.com/a.png); }",
            ".b { background: url(//cdn.example.com/b.png); }",
            '.c::after { content: "/* not */"; }',
            ".d { color: #fff; }",
        )


class JavaScriptCommentTests(CommentCase):
    path = "app.js"

    def test_line_and_block_comments(self):
        self.assert_comment_lines([1, 2, 3], "const a = 1; // why", "/* block", "end */", "const b = 2;")

    def test_markers_inside_strings_and_templates(self):
        self.assert_clean(
            'const a = "https://example.com";',
            "const b = '//x /* y */';",
            "const c = `https://${host}//path`;",
            "const d = `${'//'} //`;",
        )

    def test_multiline_template_literal(self):
        self.assert_comment_lines([4], "const t = `", "// inside the template", "`;", "t(); // real")


class UnsupportedFileTests(CommentCase):
    def test_markdown_and_json_are_not_scanned(self):
        self.assertEqual(rules.find_comments("README.md", "# Title\n<!-- x -->\n// y\n"), [])
        self.assertEqual(rules.find_comments("data.json", '{"url": "//x"}\n'), [])


class ExtractIdentifierTests(unittest.TestCase):
    def extract(self, *lines):
        found = rules.extract_identifiers(source(*lines))
        self.assertIsInstance(found, set)
        return found

    def test_brief_case_5_interpolation_is_normalised(self):
        found = self.extract(r'.accessibilityIdentifier("matrix-\(name)-\(row)")')
        self.assertEqual(found, {r"matrix-\()-\()"})

    def test_literal_identifier_next_to_other_strings(self):
        found = self.extract(
            'TextField("次数", text: $n).textFieldStyle(.roundedBorder).accessibilityIdentifier("binomial-trials")'
        )
        self.assertEqual(found, {"binomial-trials"})

    def test_all_declarations_are_collected_once(self):
        found = self.extract(
            '.accessibilityIdentifier("a-result")',
            '.accessibilityIdentifier("b-open")',
            '.accessibilityIdentifier("a-result")',
        )
        self.assertEqual(found, {"a-result", "b-open"})

    def test_interpolation_with_nested_parentheses(self):
        found = self.extract(r'.accessibilityIdentifier("row-\(rows.firstIndex(of: key(row)) ?? 0)")')
        self.assertEqual(found, {r"row-\()"})

    def test_interpolation_with_quotes_and_parentheses_inside(self):
        found = self.extract(
            r'.accessibilityIdentifier("unit-\(name.replacingOccurrences(of: ")", with: "-"))-end")'
        )
        self.assertEqual(found, {r"unit-\()-end"})

    def test_non_ascii_identifiers(self):
        found = self.extract(
            '.accessibilityIdentifier("key-▭/▭")',
            r'.accessibilityIdentifier("tab-\(page.title)")',
        )
        self.assertEqual(found, {"key-▭/▭", r"tab-\()"})

    def test_both_branches_of_a_ternary(self):
        found = self.extract('.accessibilityIdentifier(isWide ? "history-sidebar" : "history-sheet")')
        self.assertEqual(found, {"history-sidebar", "history-sheet"})

    def test_call_split_across_lines(self):
        found = self.extract(".accessibilityIdentifier(", '    "graph-reset-button"', ")")
        self.assertEqual(found, {"graph-reset-button"})

    def test_crlf_source(self):
        found = rules.extract_identifiers('.accessibilityIdentifier(\r\n    "a-result"\r\n)\r\n')
        self.assertEqual(found, {"a-result"})

    def test_commented_out_declarations_do_not_count(self):
        found = self.extract(
            '// .accessibilityIdentifier("old-one")',
            '/* .accessibilityIdentifier("old-two") */',
            '.accessibilityIdentifier("live")',
        )
        self.assertEqual(found, {"live"})

    def test_declaration_text_inside_a_string_does_not_count(self):
        self.assertEqual(self.extract(r'let sample = ".accessibilityIdentifier(\"fake\")"'), set())

    def test_labels_and_values_are_not_identifiers(self):
        found = self.extract('Text("结果").accessibilityLabel("计算结果").accessibilityValue("3")')
        self.assertEqual(found, set())

    def test_ui_test_queries_are_not_declarations(self):
        self.assertEqual(self.extract('app.buttons["history-open"].tap()'), set())

    def test_variable_argument_yields_nothing(self):
        self.assertEqual(self.extract(".accessibilityIdentifier(identifier)"), set())


class GateSourcesHaveNoCommentsTests(unittest.TestCase):
    def test_no_python_file_under_the_gate_directory_has_a_comment(self):
        offenders = []
        for path in sorted(GATE_DIR.rglob("*.py")):
            with tokenize.open(path) as handle:
                for token in tokenize.generate_tokens(handle.readline):
                    shebang = token.start[0] == 1 and token.string.startswith("#!")
                    if token.type == tokenize.COMMENT and not shebang:
                        offenders.append(f"{path.relative_to(GATE_DIR).as_posix()}:{token.start[0]}")
        self.assertEqual(offenders, [])


class UnreachableMenuTests(unittest.TestCase):
    def test_menu_on_a_formula_view_without_a_hit_area_is_reported(self):
        text = source("VStack {", "    MathFormula(latex: value)", "}", ".contextMenu {", "}")
        self.assertEqual(rules.unreachable_menus(text), [4])

    def test_hit_area_anywhere_in_the_same_modifier_chain_is_enough(self):
        text = source(
            "VStack {",
            "    ResultValue(text: value)",
            "}",
            ".contentShape(Rectangle())",
            ".accessibilityLabel(value)",
            ".contextMenu {",
            "}",
        )
        self.assertEqual(rules.unreachable_menus(text), [])

    def test_hit_area_of_an_earlier_view_does_not_count(self):
        text = source("Text(a)", ".contentShape(Rectangle())", "MathFormula(latex: value)", ".contextMenu {", "}")
        self.assertEqual(rules.unreachable_menus(text), [4])

    def test_every_unreachable_menu_is_reported_once(self):
        text = source("MathFormula(latex: a)", ".contextMenu {", "}", "MathFormula(latex: b)", ".contextMenu {", "}")
        self.assertEqual(rules.unreachable_menus(text), [2, 5])

    def test_views_without_formulas_are_left_alone(self):
        self.assertEqual(rules.unreachable_menus(source("button", ".contextMenu {", "}")), [])


class LeftoverNameTests(unittest.TestCase):
    def test_a_demo_type_name_is_reported_with_its_line(self):
        text = source("import SwiftUI", "struct FooDemoView: View {}")
        self.assertEqual(rules.leftover_name_lines(text), [(2, "Demo")])

    def test_a_prototype_title_is_reported(self):
        self.assertEqual(rules.leftover_name_lines(source('#Preview("PaperCalc Prototype") {')), [(1, "Prototype")])

    def test_identifiers_and_launch_arguments_stay(self):
        text = source('.accessibilityIdentifier("open-graph-demo-button")', 'CommandLine.arguments.contains("--engine-demo")')
        self.assertEqual(rules.leftover_name_lines(text), [])

    def test_the_rules_stage_runs_the_check(self):
        self.assertIn(rules.leftover_name_problems, rules.CHECKS)


class FirstScrollViewTests(unittest.TestCase):
    def test_taking_whichever_scroll_view_comes_first_is_reported(self):
        self.assertEqual(rules.first_scroll_view_lines(source("app.scrollViews.firstMatch.swipeUp()")), [1])

    def test_asking_for_a_scroll_view_by_identifier_is_fine(self):
        self.assertEqual(rules.first_scroll_view_lines(source('app.scrollViews["tools-scroll"].swipeUp()')), [])

    def test_the_rules_stage_runs_the_check(self):
        self.assertIn(rules.first_scroll_view_problems, rules.CHECKS)


class ClippedFormulaTests(unittest.TestCase):
    def test_clipping_a_formula_is_reported(self):
        text = source("ResultValue(text: value)", "    .frame(maxWidth: .infinity)", "    .clipped()")
        self.assertEqual(rules.clipped_formula_lines(text), [3])

    def test_clipping_a_chart_is_fine(self):
        self.assertEqual(rules.clipped_formula_lines(source("Chart(points)", "    .clipped()")), [])

    def test_the_rules_stage_runs_the_check(self):
        self.assertIn(rules.clipped_formula_problems, rules.CHECKS)


class OuterColorSchemeTests(unittest.TestCase):
    def test_a_color_scheme_around_the_calculator_is_reported(self):
        text = source("WindowGroup {", "    CalculatorScreen()", "        .preferredColorScheme(forceDark ? .dark : nil)", "}")
        self.assertEqual(rules.color_scheme_lines(text), [3])

    def test_passing_the_choice_into_the_screen_is_fine(self):
        self.assertEqual(rules.color_scheme_lines(source("CalculatorScreen(forcesDarkAppearance: forceDark)")), [])

    def test_the_rules_stage_runs_the_check(self):
        self.assertIn(rules.outer_color_scheme_problems, rules.CHECKS)


class FixedFontTests(unittest.TestCase):
    def test_a_fixed_system_font_size_is_reported_with_its_line(self):
        text = source("Text(title)", "    .font(.system(size: 13))")
        self.assertEqual(rules.fixed_font_lines(text), [2])

    def test_a_dynamic_type_style_passes(self):
        self.assertEqual(rules.fixed_font_lines(source("Text(title)", "    .font(.footnote)")), [])

    def test_keyboard_and_editor_directories_are_allowed(self):
        self.assertTrue("Sources/PaperCalcUI/Keyboard/KeyboardView.swift".startswith(rules.FIXED_FONT_ALLOWED))
        self.assertTrue("Sources/PaperCalcUI/Editor/CellOverlay.swift".startswith(rules.FIXED_FONT_ALLOWED))
        self.assertFalse("Sources/PaperCalcUI/Graph/GraphView.swift".startswith(rules.FIXED_FONT_ALLOWED))

    def test_the_rules_stage_runs_the_check(self):
        self.assertIn(rules.fixed_font_problems, rules.CHECKS)


class SemanticColorCatalogTests(unittest.TestCase):
    def test_contrast_ratio_identifies_high_and_low_contrast_pairs(self):
        self.assertGreaterEqual(rules.contrast_ratio((1.0, 1.0, 1.0), (0.0, 0.0, 0.0)), 21.0)
        self.assertLess(rules.contrast_ratio((0.5, 0.5, 0.5), (0.55, 0.55, 0.55)), 1.5)

    def test_the_repo_colorsets_pass_light_dark_and_contrast_checks(self):
        repo = GATE_DIR.parents[1]
        self.assertEqual(rules.semantic_color_problems(repo, "HEAD"), [])

    def test_the_rules_stage_runs_the_check(self):
        self.assertIn(rules.semantic_color_problems, rules.CHECKS)


class FormulaOverflowAndToolPreviewGuardTests(unittest.TestCase):
    def test_bare_result_value_without_scroll_or_truncate_is_flagged(self):
        self.assertTrue(rules.lacks_formula_overflow_guard(source("VStack {", "    ResultValue(text: value)", "}")))

    def test_wrapped_result_value_passes(self):
        self.assertFalse(rules.lacks_formula_overflow_guard(source("ScrollIfTooWide {", "    ResultValue(text: value)", "}")))
        self.assertFalse(rules.lacks_formula_overflow_guard(source("ScrollView(.horizontal) {", "    MathFormula(latex: x)", "}")))

    def test_form_with_text_input_must_dismiss_keyboard_on_scroll(self):
        self.assertTrue(rules.lacks_form_keyboard_dismiss(source("Form {", '    TextField("A", text: $a)', "}")))
        self.assertFalse(
            rules.lacks_form_keyboard_dismiss(
                source("Form {", '    TextField("A", text: $a)', "}", ".scrollDismissesKeyboard(.immediately)")
            )
        )
        self.assertFalse(rules.lacks_form_keyboard_dismiss(source("Form {", '    Text("About")', "}")))

    def test_repo_passes_tool_preview_overflow_and_settings_precision_guards(self):
        repo = GATE_DIR.parents[1]
        self.assertEqual(rules.tool_formula_preview_problems(repo, "HEAD"), [])
        self.assertEqual(rules.formula_overflow_problems(repo, "HEAD"), [])
        self.assertEqual(rules.settings_precision_problems(repo, "HEAD"), [])
        self.assertEqual(rules.form_keyboard_dismiss_problems(repo, "HEAD"), [])
        self.assertIn(rules.tool_formula_preview_problems, rules.CHECKS)
        self.assertIn(rules.formula_overflow_problems, rules.CHECKS)
        self.assertIn(rules.settings_precision_problems, rules.CHECKS)
        self.assertIn(rules.form_keyboard_dismiss_problems, rules.CHECKS)
        self.assertEqual(rules.single_line_formula_problems(repo, "HEAD"), [])
        self.assertIn(rules.single_line_formula_problems, rules.CHECKS)


if __name__ == "__main__":
    unittest.main()
