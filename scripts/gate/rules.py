import io
import json
import re
import subprocess
import sys
import tokenize
from pathlib import Path, PurePosixPath

CORE_MODULES = ("Sources/MathEditorCore", "Sources/MathSolverCore")
SOURCE_ROOTS = ("Sources", "ios")
BASELINE_REFS = ("main", "origin/main")
UI_TEST_MARKER = "UITests/"
FORMULA_VIEWS = ("MathFormula(", "ResultValue(")
FORMULA_WRAPPER_FILES = (
    "Sources/PaperCalcUI/Components/MathFormula.swift",
    "Sources/PaperCalcUI/Components/ResultValue.swift",
)
OVERFLOW_CONTAINERS = ("ScrollIfTooWide", "TruncateIfTooWide", "ScrollView(.horizontal)")
DIRECT_EDITOR_ALLOWED = (
    "Sources/PaperCalcUI/App/CalculatorScreen.swift",
    "Sources/PaperCalcUI/Components/ToolTemplate.swift",
    "Sources/PaperCalcUI/Editor/MathEditorView.swift",
)
LEFTOVER_NAME = re.compile(r"Demo|Prototype")
FIXED_FONT = re.compile(r"\.system\s*\(\s*size\s*:")
FIXED_FONT_ALLOWED = ("Sources/PaperCalcUI/Keyboard/", "Sources/PaperCalcUI/Editor/")
MODULE_COLOR = re.compile(r'Color\s*\(\s*"([^"]+)"\s*,\s*bundle\s*:\s*\.module\s*\)')
COLORS_CATALOG = "Sources/PaperCalcUI/Resources/Colors.xcassets"
BRAND_SCRIPT = "scripts/brand/make_icons.py"
BRAND_CATALOG = "ios/PaperCalcApp/Assets.xcassets"
QUERIES = frozenset(
    "buttons staticTexts textFields searchFields textViews otherElements images switches scrollViews collectionViews windows".split()
)
IDENTIFIER_SHAPE = re.compile(r"[a-z][a-z0-9]*-.*")
HUNK = re.compile(r"^@@ -\S+ \+(\d+)(?:,(\d+))? @@")
WORD = re.compile(r"\w+")
SWIFT_QUOTE = re.compile(r'(#*)("""|")')
HEREDOC = re.compile(r"<<(-?)[ \t]*\\?(['\"]?)([A-Za-z_][\w.-]*)\2")
POWERSHELL_HERE = re.compile(r"@([\"'])[ \t]*\n")
HTML_PART = re.compile(r"<!--|<(script|style)\b[^>]*>", re.IGNORECASE)
YAML_PREFIX = re.compile(r"^(\s*(?:-\s+)*)")
YAML_BLOCK = re.compile(r"(?:^|[:\-])\s*[|>][-+0-9]*\s*$")
YAML_RUN = re.compile(r"^\s*(?:-\s+)*run\s*:\s*[|>]")
REGEX_MAY_FOLLOW = frozenset(["", "(", ",", "=", ":", "[", "!", "&", "|", "?", "{", "}", ";", "+", "-", "*", "%", "<", ">", "^", "~"])


class GateError(Exception):
    pass


def line_end(text, start):
    end = text.find("\n", start)
    return len(text) if end < 0 else end


def after(text, start, marker):
    end = text.find(marker, start)
    return len(text) if end < 0 else end + len(marker)


def skip_quoted(text, start, quote, escape="\\"):
    index = start
    while index < len(text):
        if text[index] == escape:
            index += 2
        elif text[index] == quote:
            return index + 1
        else:
            index += 1
    return index


def lines_of(text, spans):
    found = {}
    for start, end in spans:
        first = text.count("\n", 0, start) + 1
        for offset, part in enumerate(text[start:end].rstrip("\n").split("\n")):
            found.setdefault(first + offset, []).append(part.strip())
    return [(number, " ".join(part for part in parts if part)) for number, parts in sorted(found.items())]


def lex_swift(text):
    tokens = []
    comments = []

    def block_comment_end(start):
        depth = 0
        index = start
        while index < len(text):
            if text.startswith("/*", index):
                depth += 1
                index += 2
            elif text.startswith("*/", index):
                depth -= 1
                index += 2
                if depth == 0:
                    return index
            else:
                index += 1
        return index

    def string(start, pounds, quote):
        closing = quote + "#" * pounds
        escape = "\\" + "#" * pounds
        parts = []
        index = start
        while index < len(text):
            if text.startswith(closing, index):
                return index + len(closing), "".join(parts)
            if text.startswith(escape, index):
                following = index + len(escape)
                if text.startswith("(", following):
                    index = code(following + 1, True)
                    parts.append("\\()")
                else:
                    parts.append(text[index : following + 1])
                    index = following + 1
            elif quote == '"' and text[index] == "\n":
                break
            else:
                parts.append(text[index])
                index += 1
        return index, "".join(parts)

    def code(start, interpolated):
        depth = 0
        index = start
        while index < len(text):
            if text.startswith("//", index):
                end = line_end(text, index)
                comments.append((index, end))
                index = end
                continue
            if text.startswith("/*", index):
                end = block_comment_end(index)
                comments.append((index, end))
                index = end
                continue
            if text.startswith("#/", index):
                index = after(text, index + 2, "/#")
                continue
            opening = SWIFT_QUOTE.match(text, index)
            if opening:
                index, value = string(opening.end(), len(opening[1]), opening[2])
                if not interpolated:
                    tokens.append(("string", value))
                continue
            character = text[index]
            if interpolated:
                if character == "(":
                    depth += 1
                elif character == ")":
                    if depth == 0:
                        return index + 1
                    depth -= 1
            else:
                word = WORD.match(text, index)
                if word:
                    tokens.append(("word", word[0]))
                    index = word.end()
                    continue
                if not character.isspace():
                    tokens.append(("symbol", character))
            index += 1
        return index

    code(0, False)
    return tokens, comments


def swift_comments(text):
    return lines_of(text, lex_swift(text)[1])


def python_comments(text):
    found = []
    try:
        for token in tokenize.generate_tokens(io.StringIO(text).readline):
            shebang = token.start == (1, 0) and token.string.startswith("#!")
            if token.type == tokenize.COMMENT and not shebang:
                found.append((token.start[0], token.string))
    except (SyntaxError, tokenize.TokenError):
        pass
    return found


def heredoc_end(text, start, word, indented):
    index = start
    while index < len(text):
        end = line_end(text, index)
        line = text[index:end]
        index = end + 1
        if (line.lstrip("\t") if indented else line) == word:
            break
    return index


def shell_spans(text):
    spans = []
    waiting = []
    braces = 0
    index = 0
    while index < len(text):
        character = text[index]
        if character == "\n":
            index += 1
            for indented, word in waiting:
                index = heredoc_end(text, index, word, indented)
            waiting = []
        elif character == "\\":
            index += 2
        elif character == "'":
            index = after(text, index + 1, "'")
        elif text.startswith("$'", index):
            index = skip_quoted(text, index + 2, "'")
        elif character == '"':
            index = skip_quoted(text, index + 1, '"')
        elif text.startswith("${", index):
            braces += 1
            index += 2
        elif character == "}" and braces:
            braces -= 1
            index += 1
        elif text.startswith("<<<", index):
            index += 3
        elif text.startswith("<<", index):
            heredoc = HEREDOC.match(text, index)
            if heredoc:
                waiting.append((heredoc[1] == "-", heredoc[3]))
            index = heredoc.end() if heredoc else index + 2
        elif character == "#" and not braces and (index == 0 or text[index - 1] in " \t\n;|&()<>"):
            end = line_end(text, index)
            if not (index == 0 and text.startswith("#!")):
                spans.append((index, end))
            index = end
        else:
            index += 1
    return spans


def shell_comments(text):
    return lines_of(text, shell_spans(text))


def split_yaml_line(line, quote):
    index = 0
    while index < len(line):
        character = line[index]
        if quote:
            if quote == '"' and character == "\\":
                index += 1
            elif character == quote:
                if quote == "'" and line.startswith("''", index):
                    index += 1
                else:
                    quote = None
        elif character in "\"'" and (not line[:index].rstrip() or line[:index].rstrip()[-1] in ":-[{,?"):
            quote = character
        elif character == "#" and (index == 0 or line[index - 1] in " \t"):
            return line[:index].rstrip(), line[index:], quote
        index += 1
    return line.rstrip(), "", quote


def indentation(line):
    return len(line) - len(line.lstrip())


def run_block_comments(lines, offset):
    margin = min((indentation(line) for line in lines if line.strip()), default=0)
    body = "\n".join(line[margin:] for line in lines)
    return [(offset + number, comment) for number, comment in shell_comments(body)]


def yaml_comments(text):
    found = []
    lines = text.split("\n")
    quote = None
    index = 0
    while index < len(lines):
        line = lines[index]
        code, comment, quote = split_yaml_line(line, quote)
        index += 1
        if comment:
            found.append((index, comment))
        if quote is None and YAML_BLOCK.search(code):
            prefix = YAML_PREFIX.match(line)[1]
            bare = code[len(prefix) :].startswith(("|", ">"))
            column = indentation(line) if bare else len(prefix)
            start = index
            while index < len(lines) and (not lines[index].strip() or indentation(lines[index]) > column):
                index += 1
            if YAML_RUN.match(line):
                found += run_block_comments(lines[start:index], start)
    return found


def powershell_comments(text):
    spans = []
    index = 0
    while index < len(text):
        if text.startswith("<#", index):
            end = after(text, index + 2, "#>")
            spans.append((index, end))
            index = end
            continue
        here = POWERSHELL_HERE.match(text, index)
        if here:
            index = after(text, here.end() - 1, "\n" + here[1] + "@")
            continue
        character = text[index]
        if character == "`":
            index += 2
        elif character == "'":
            index = after(text, index + 1, "'")
        elif character == '"':
            index = skip_quoted(text, index + 1, '"', escape="`")
        elif character == "#" and (index == 0 or text[index - 1] in " \t\n;|(){}=,&"):
            end = line_end(text, index)
            spans.append((index, end))
            index = end
        else:
            index += 1
    return lines_of(text, spans)


def css_spans(text):
    spans = []
    index = 0
    while index < len(text):
        if text.startswith("/*", index):
            end = after(text, index + 2, "*/")
            spans.append((index, end))
            index = end
        elif text[index] in "\"'":
            index = skip_quoted(text, index + 1, text[index])
        else:
            index += 1
    return spans


def regex_end(text, start):
    index = start
    inside_class = False
    while index < len(text) and text[index] != "\n":
        if text[index] == "\\":
            index += 2
            continue
        if text[index] == "[":
            inside_class = True
        elif text[index] == "]":
            inside_class = False
        elif text[index] == "/" and not inside_class:
            return index + 1
        index += 1
    return index


def javascript_spans(text):
    spans = []

    def code(start, interpolated):
        depth = 0
        previous = ""
        index = start
        while index < len(text):
            character = text[index]
            if text.startswith("//", index):
                end = line_end(text, index)
                spans.append((index, end))
                index = end
            elif text.startswith("/*", index):
                end = after(text, index + 2, "*/")
                spans.append((index, end))
                index = end
            elif character in "\"'":
                index = skip_quoted(text, index + 1, character)
                previous = character
            elif character == "`":
                index = template(index + 1)
                previous = character
            elif character == "/" and previous in REGEX_MAY_FOLLOW:
                index = regex_end(text, index + 1)
                previous = ")"
            else:
                if interpolated and character == "{":
                    depth += 1
                elif interpolated and character == "}":
                    if depth == 0:
                        return index + 1
                    depth -= 1
                if not character.isspace():
                    previous = character
                index += 1
        return index

    def template(start):
        index = start
        while index < len(text):
            if text[index] == "\\":
                index += 2
            elif text[index] == "`":
                return index + 1
            elif text.startswith("${", index):
                index = code(index + 2, True)
            else:
                index += 1
        return index

    code(0, False)
    return spans


def html_spans(text):
    spans = []
    index = 0
    while True:
        part = HTML_PART.search(text, index)
        if not part:
            return spans
        if part[1] is None:
            index = after(text, part.end(), "-->")
            spans.append((part.start(), index))
            continue
        closing = re.compile(rf"</{part[1]}\s*>", re.IGNORECASE).search(text, part.end())
        stop = closing.start() if closing else len(text)
        inner = javascript_spans if part[1].lower() == "script" else css_spans
        spans += [(part.end() + start, part.end() + end) for start, end in inner(text[part.end() : stop])]
        index = closing.end() if closing else len(text)


SCANNERS = {
    ".swift": swift_comments,
    ".py": python_comments,
    ".sh": shell_comments,
    ".yml": yaml_comments,
    ".yaml": yaml_comments,
    ".ps1": powershell_comments,
    ".html": lambda text: lines_of(text, html_spans(text)),
    ".css": lambda text: lines_of(text, css_spans(text)),
    ".js": lambda text: lines_of(text, javascript_spans(text)),
}


def find_comments(path, text):
    name = PurePosixPath(str(path).replace("\\", "/"))
    scanner = SCANNERS.get(name.suffix.lower())
    if scanner is None:
        return []
    found = scanner(text.replace("\r\n", "\n"))
    if name.name == "Package.swift":
        found = [(n, comment) for n, comment in found if not (n == 1 and comment.startswith("// swift-tools-version"))]
    return found


def extract_identifiers(text):
    tokens = lex_swift(text.replace("\r\n", "\n"))[0]
    found = set()
    for index, token in enumerate(tokens):
        if token != ("word", "accessibilityIdentifier") or tokens[index + 1 : index + 2] != [("symbol", "(")]:
            continue
        depth = 0
        for kind, value in tokens[index + 1 :]:
            if kind == "symbol" and value in ("(", ")"):
                depth += 1 if value == "(" else -1
                if depth == 0:
                    break
            elif kind == "string":
                found.add(value)
    return found


def queried_identifiers(text):
    tokens = lex_swift(text)[0]
    found = set()
    for index in range(1, len(tokens) - 2):
        opening, argument, closing = tokens[index : index + 3]
        if opening != ("symbol", "[") or argument[0] != "string" or closing != ("symbol", "]"):
            continue
        kind, value = tokens[index - 1]
        if (kind, value) == ("symbol", ")") or (kind == "word" and value in QUERIES):
            found.add(argument[1])
    return {name for name in found if IDENTIFIER_SHAPE.fullmatch(name)}


def run_git(repo, *arguments, data=None):
    try:
        return subprocess.run(
            ["git", "-c", "core.quotepath=false", *arguments], cwd=repo, input=data, capture_output=True
        )
    except FileNotFoundError:
        raise GateError("git was not found on PATH") from None


def git(repo, *arguments, data=None):
    completed = run_git(repo, *arguments, data=data)
    if completed.returncode != 0:
        raise GateError(f"git {arguments[0]} failed: {completed.stderr.decode('utf-8', 'replace').strip()}")
    return completed.stdout


def listed(repo, *arguments):
    return [name for name in git(repo, *arguments).decode("utf-8", "replace").split("\0") if name]


def baseline(repo):
    bases = [
        git(repo, "merge-base", ref, "HEAD").decode().strip()
        for ref in BASELINE_REFS
        if run_git(repo, "rev-parse", "--verify", "--quiet", f"{ref}^{{commit}}").returncode == 0
    ]
    if not bases:
        raise GateError("neither main nor origin/main exists, so there is nothing to compare against")
    newest = bases[0]
    for base in bases[1:]:
        if run_git(repo, "merge-base", "--is-ancestor", newest, base).returncode == 0:
            newest = base
    return newest


def untracked(repo, *roots):
    return listed(repo, "ls-files", "--others", "--exclude-standard", "-z", "--", *roots)


def current_files(repo, *roots):
    names = listed(repo, "ls-files", "--cached", "--others", "--exclude-standard", "-z", "--", *roots)
    return sorted({name for name in names if (repo / name).is_file()})


def read(repo, name):
    return (repo / name).read_text(encoding="utf-8", errors="replace")


def added_lines(repo, base):
    diff = git(
        repo, "diff", "--no-color", "--no-ext-diff", "--unified=0", "--find-renames", "--ignore-cr-at-eol",
        "--src-prefix=a/", "--dst-prefix=b/", base, "--",
    ).decode("utf-8", "replace")
    added = {}
    path = None
    in_header = False
    for line in diff.split("\n"):
        if line.startswith("diff --git "):
            path, in_header = None, True
        elif in_header and line.startswith("+++ b/"):
            path = line[6:].rstrip("\t\r")
        elif line.startswith("@@"):
            in_header = False
            hunk = HUNK.match(line)
            if path and hunk:
                start = int(hunk[1])
                added.setdefault(path, set()).update(range(start, start + int(hunk[2] or 1)))
    return added


def comment_problems(repo, base):
    added = added_lines(repo, base)
    added.update({name: None for name in untracked(repo)})
    problems = []
    for name, lines in sorted(added.items()):
        if PurePosixPath(name).suffix.lower() not in SCANNERS or not (repo / name).is_file():
            continue
        for number, comment in find_comments(name, read(repo, name)):
            if lines is None or number in lines:
                problems.append(f"{name}:{number}: new comment: {comment}")
    return problems


def core_module_problems(repo, base):
    changed = listed(repo, "diff", "--name-only", "--no-renames", "-z", base, "--", *CORE_MODULES)
    changed += untracked(repo, *CORE_MODULES)
    return [f"{name}: core modules must not change in this redesign" for name in sorted(set(changed))]


def is_app_source(name):
    return name.endswith(".swift") and UI_TEST_MARKER not in name


def blobs(repo, base, names):
    output = git(repo, "cat-file", "--batch", data="".join(f"{base}:{name}\n" for name in names).encode("utf-8"))
    offset = 0
    for _ in names:
        newline = output.index(b"\n", offset)
        size = int(output[offset:newline].split()[-1])
        yield output[newline + 1 : newline + 1 + size].decode("utf-8", "replace")
        offset = newline + size + 2


def declared_now(repo):
    found = set()
    for name in current_files(repo, *SOURCE_ROOTS):
        if is_app_source(name):
            found |= extract_identifiers(read(repo, name))
    return found


def removed_identifier_problems(repo, base):
    names = [n for n in listed(repo, "ls-tree", "-r", "--name-only", "-z", base, "--", *SOURCE_ROOTS) if is_app_source(n)]
    before = set()
    for text in blobs(repo, base, names):
        before |= extract_identifiers(text)
    return [f"accessibility identifier removed since the baseline: {name}" for name in sorted(before - declared_now(repo))]


def unknown_query_problems(repo, base):
    patterns = [
        re.compile(".+".join(re.escape(part) for part in name.split("\\()")))
        for name in declared_now(repo)
        if name.replace("\\()", "")
    ]
    problems = []
    for name in current_files(repo, "ios"):
        if UI_TEST_MARKER not in name or not name.endswith(".swift"):
            continue
        for query in sorted(queried_identifiers(read(repo, name))):
            if not any(pattern.fullmatch(query.replace("\\()", "0")) for pattern in patterns):
                problems.append(f"{name}: UI test asks for an identifier that no source declares: {query}")
    return problems


def unreachable_menus(text):
    if not any(view in text for view in FORMULA_VIEWS):
        return []
    lines = [line.strip() for line in text.replace("\r\n", "\n").split("\n")]
    found = []
    for index, line in enumerate(lines):
        if not line.startswith(".contextMenu"):
            continue
        above = index - 1
        while above >= 0 and lines[above].startswith(".") and not lines[above].startswith(".contentShape("):
            above -= 1
        if above < 0 or not lines[above].startswith(".contentShape("):
            found.append(index + 1)
    return found


def unreachable_menu_problems(repo, base):
    return [
        f"{name}:{number}: a long press menu in a view that draws formulas needs .contentShape(...) before it"
        for name in current_files(repo, *SOURCE_ROOTS)
        if is_app_source(name)
        for number in unreachable_menus(read(repo, name))
    ]


def leftover_name_lines(text):
    searched = ((number, LEFTOVER_NAME.search(line)) for number, line in enumerate(text.split("\n"), 1))
    return [(number, found[0]) for number, found in searched if found]


def leftover_name_problems(repo, base):
    problems = []
    for name in current_files(repo, "Sources", "ios", "Tests"):
        if not name.endswith(".swift") or name.startswith(CORE_MODULES):
            continue
        if LEFTOVER_NAME.search(PurePosixPath(name).name):
            problems.append(f"{name}: the file name still says demo or prototype")
        problems += [f"{name}:{number}: leftover name: {word}" for number, word in leftover_name_lines(read(repo, name))]
    return problems


def first_scroll_view_lines(text):
    return [number for number, line in enumerate(text.split("\n"), 1) if "scrollViews.firstMatch" in line]


def first_scroll_view_problems(repo, base):
    return [
        f"{name}:{number}: the first scroll view can be the page under a sheet; query it by identifier"
        for name in current_files(repo, "ios")
        if name.endswith(".swift") and UI_TEST_MARKER in name
        for number in first_scroll_view_lines(read(repo, name))
    ]


def clipped_formula_lines(text):
    if not any(view in text for view in FORMULA_VIEWS + ("HistoryFormula(",)):
        return []
    return [number for number, line in enumerate(text.split("\n"), 1) if line.strip().startswith(".clipped(")]


def clipped_formula_problems(repo, base):
    return [
        f"{name}:{number}: clipping cuts digits off a formula without any sign; use TruncateIfTooWide or ScrollIfTooWide"
        for name in current_files(repo, *SOURCE_ROOTS)
        if is_app_source(name)
        for number in clipped_formula_lines(read(repo, name))
    ]


def color_scheme_lines(text):
    return [number for number, line in enumerate(text.split("\n"), 1) if ".preferredColorScheme(" in line]


def outer_color_scheme_problems(repo, base):
    return [
        f"{name}:{number}: a color scheme set around the calculator hides the appearance setting; pass it into CalculatorScreen"
        for name in current_files(repo, "ios")
        if is_app_source(name)
        for number in color_scheme_lines(read(repo, name))
    ]


def fixed_font_lines(text):
    return [number for number, line in enumerate(text.split("\n"), 1) if FIXED_FONT.search(line)]


def fixed_font_problems(repo, base):
    return [
        f"{name}:{number}: fixed font size outside formula and keyboard views; use a Dynamic Type style"
        for name in current_files(repo, *SOURCE_ROOTS)
        if is_app_source(name) and not name.startswith(CORE_MODULES + FIXED_FONT_ALLOWED)
        for number in fixed_font_lines(read(repo, name))
    ]


def parse_color_component(value):
    text = str(value).strip()
    return int(text, 16) / 255.0 if text.lower().startswith("0x") else float(text)


def relative_luminance(rgb):
    channels = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb[:3]]
    return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]


def contrast_ratio(first, second):
    high, low = sorted((relative_luminance(first), relative_luminance(second)), reverse=True)
    return (high + 0.05) / (low + 0.05)


def load_colorsets(catalog):
    found = {}
    problems = []
    if not catalog.is_dir():
        return found, problems
    for entry in sorted(catalog.glob("*.colorset")):
        contents = entry / "Contents.json"
        if not contents.is_file():
            problems.append(f"{entry.name}: missing Contents.json")
            continue
        data = json.loads(contents.read_text(encoding="utf-8"))
        modes = {}
        for item in data.get("colors", ()):
            mode = "dark" if item.get("appearances") else "light"
            components = item.get("color", {}).get("components", {})
            if {"red", "green", "blue"} <= set(components):
                modes[mode] = tuple(parse_color_component(components[k]) for k in ("red", "green", "blue"))
        for required in ("light", "dark"):
            if required not in modes:
                problems.append(f"{entry.stem}: missing {required} color variant")
        found[entry.stem] = modes
    return found, problems


def semantic_color_problems(repo, base):
    catalog = repo / COLORS_CATALOG
    if not catalog.is_dir():
        return []
    colors, raw_problems = load_colorsets(catalog)
    problems = [f"{COLORS_CATALOG}/{problem}" for problem in raw_problems]
    for name in current_files(repo, "Sources/PaperCalcUI"):
        if not name.endswith(".swift"):
            continue
        for number, line in enumerate(read(repo, name).split("\n"), 1):
            for match in MODULE_COLOR.finditer(line):
                color_name = match[1]
                if color_name not in colors:
                    problems.append(f"{name}:{number}: unknown semantic color in Colors.xcassets: {color_name}")
    for fg in ("ink", "inkSecondary", "accent", "error", "warning"):
        for bg in ("editorBg", "screenBg"):
            if fg in colors and bg in colors and "dark" in colors[fg] and "dark" in colors[bg]:
                ratio = contrast_ratio(colors[fg]["dark"], colors[bg]["dark"])
                if ratio < 4.5:
                    problems.append(f"{COLORS_CATALOG}: dark {fg} on {bg} contrast {ratio:.2f}:1 is below 4.5:1")
    for fg in ("ink", "error", "warning"):
        for bg in ("editorBg", "screenBg"):
            if fg in colors and bg in colors and "light" in colors[fg] and "light" in colors[bg]:
                ratio = contrast_ratio(colors[fg]["light"], colors[bg]["light"])
                if ratio < 4.5:
                    problems.append(f"{COLORS_CATALOG}: light {fg} on {bg} contrast {ratio:.2f}:1 is below 4.5:1")
    return problems


def tool_formula_preview_problems(repo, base):
    problems = []
    for name in current_files(repo, *SOURCE_ROOTS):
        if not is_app_source(name) or name.startswith(CORE_MODULES) or name in DIRECT_EDITOR_ALLOWED:
            continue
        for number, line in enumerate(read(repo, name).split("\n"), 1):
            if "MathEditorView(" in line:
                problems.append(f"{name}:{number}: tool views must use ToolFormulaPreview instead of MathEditorView directly")
    template = repo / "Sources/PaperCalcUI/Components/ToolTemplate.swift"
    if template.is_file():
        text = template.read_text(encoding="utf-8", errors="replace")
        if "MathEditorView(" in text and "minimumHeight: Self.height" not in text:
            problems.append("Sources/PaperCalcUI/Components/ToolTemplate.swift: ToolFormulaPreview must match minimumHeight to its frame height")
    return problems


def lacks_formula_overflow_guard(text):
    if not any(view in text for view in FORMULA_VIEWS):
        return False
    return not any(container in text for container in OVERFLOW_CONTAINERS)


def formula_overflow_problems(repo, base):
    return [
        f"{name}: views drawing formulas or results must wrap them in ScrollIfTooWide, TruncateIfTooWide or ScrollView(.horizontal)"
        for name in current_files(repo, *SOURCE_ROOTS)
        if is_app_source(name) and not name.startswith(CORE_MODULES) and name not in FORMULA_WRAPPER_FILES
        and lacks_formula_overflow_guard(read(repo, name))
    ]


def settings_precision_problems(repo, base):
    settings = repo / "Sources/PaperCalcUI/App/SettingsView.swift"
    if not settings.is_file():
        return []
    text = settings.read_text(encoding="utf-8", errors="replace")
    problems = []
    if '"calculation-precision"' not in text:
        problems.append("Sources/PaperCalcUI/App/SettingsView.swift: missing calculation-precision control")
    if r"\(displayPrecision) 位" not in text:
        problems.append("Sources/PaperCalcUI/App/SettingsView.swift: settings must display the current precision value")
    if 'LabeledContent("显示精度")' in text:
        problems.append("Sources/PaperCalcUI/App/SettingsView.swift: precisionMenu must own the full row hit target instead of nesting in LabeledContent")
    return problems


def lacks_form_keyboard_dismiss(text):
    if "Form {" not in text:
        return False
    if "TextField(" not in text and "TextEditor(" not in text:
        return False
    return ".scrollDismissesKeyboard(.immediately)" not in text


def form_keyboard_dismiss_problems(repo, base):
    problems = [
        f"{name}: Form views with TextField or TextEditor must set .scrollDismissesKeyboard(.immediately)"
        for name in current_files(repo, "Sources/PaperCalcUI/App")
        if is_app_source(name) and lacks_form_keyboard_dismiss(read(repo, name))
    ]
    keyboard_file = repo / "Sources/PaperCalcUI/Keyboard/KeyboardView.swift"
    if keyboard_file.is_file():
        text = keyboard_file.read_text(encoding="utf-8", errors="replace")
        if "selectedPage == .functions && (dx * dx + dy * dy)" in text or "(dx * dx + dy * dy) < 25" not in text:
            problems.append("Sources/PaperCalcUI/Keyboard/KeyboardView.swift: trackpad gesture must require non-zero movement on all keyboard pages")
    return problems


def single_line_formula_problems(repo, base):
    problems = []
    formula_file = repo / "Sources/PaperCalcUI/Components/MathFormula.swift"
    if formula_file.is_file():
        text = formula_file.read_text(encoding="utf-8", errors="replace")
        if "preferredMaxLayoutWidth =" not in text:
            problems.append("Sources/PaperCalcUI/Components/MathFormula.swift: MathFormula must set preferredMaxLayoutWidth so single-line formulas never wrap on sub-pixel bounds")
        if "ceil(" not in text:
            problems.append("Sources/PaperCalcUI/Components/MathFormula.swift: MathFormula sizeThatFits must round up with ceil so UIKit never clips wrapped lines")
    keyboard_file = repo / "Sources/PaperCalcUI/Keyboard/KeyboardView.swift"
    if keyboard_file.is_file():
        text = keyboard_file.read_text(encoding="utf-8", errors="replace")
        marker = "public struct AngleUnitButton"
        if marker in text:
            tail = text.split(marker, 1)[1]
            if ".fixedSize(" not in tail:
                problems.append("Sources/PaperCalcUI/Keyboard/KeyboardView.swift: AngleUnitButton must use .fixedSize so toolbar DEG/RAD never truncates to ...")
            if ".buttonStyle(.plain)" in tail:
                problems.append("Sources/PaperCalcUI/Keyboard/KeyboardView.swift: AngleUnitButton must not use .buttonStyle(.plain) inside navigation toolbar")
    return problems


def brand_asset_problems(repo, base):
    if not (repo / BRAND_SCRIPT).is_file():
        return []
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "brand"))
    import make_icons

    return [f"{BRAND_CATALOG}: {problem}" for problem in make_icons.check_catalog(repo / BRAND_CATALOG)]


CHECKS = (
    comment_problems,
    core_module_problems,
    removed_identifier_problems,
    unknown_query_problems,
    unreachable_menu_problems,
    brand_asset_problems,
    outer_color_scheme_problems,
    clipped_formula_problems,
    first_scroll_view_problems,
    leftover_name_problems,
    fixed_font_problems,
    semantic_color_problems,
    tool_formula_preview_problems,
    formula_overflow_problems,
    settings_precision_problems,
    form_keyboard_dismiss_problems,
    single_line_formula_problems,
)


def run(repo):
    try:
        base = baseline(repo)
        problems = [problem for check in CHECKS for problem in check(repo, base)]
    except GateError as error:
        print(f"rules: {error}")
        return False
    for problem in problems:
        print(problem)
    print(f"rules: {len(problems)} problem(s) compared with {base[:12]}")
    return not problems
