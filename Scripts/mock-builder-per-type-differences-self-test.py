#!/usr/bin/env python3
"""Checks mock-builder-per-type-differences.py against its fixture pair (the prototype's text of one module): the pair
is equal after the rewrite, and each must-differ edit of the after text (or of the before text) makes it unclassified."""
import os, re, subprocess, sys, tempfile

here = os.path.dirname(os.path.abspath(__file__))
script = os.path.join(here, "mock-builder-per-type-differences.py")
fixtures = os.path.join(here, "mock-builder-per-type-differences-fixtures")
before, after = open(f"{fixtures}/before.txt").read(), open(f"{fixtures}/after.txt").read()


def once(text, old, new):
    assert text.count(old) >= 1, old
    return text.replace(old, new, 1)


def substitute(text, pattern, replacement):
    result, count = re.subn(pattern, replacement, text, count=1, flags=re.M)
    assert count == 1, pattern
    return result


builder = re.search(r"\n#if DEBUG\nextension Screen3_5 \{\n(    static func __safeDI_mockBuilder\((?:.|\n)*?\n    \}\n)\}\n#endif", after)
stale = re.search(r"        func __safeDI_avatar\(safeDIOverrides: Avatar\.SafeDIMockConfiguration\) -> Avatar \{\n(?:.*\n)*?        \}\n", before).group(0)
EDITS = [
    ("1 a sibling's configuration", "after", lambda t: once(t, "safeDIOverrides: safeDIOverrides.avatar)", "safeDIOverrides: safeDIOverrides.screen3Builder.avatar)")),
    ("2 two capture arguments swapped", "after", lambda t: once(t, "Screen3_5.__safeDI_mockBuilder(database: database, imageCache: imageCache,", "Screen3_5.__safeDI_mockBuilder(database: imageCache, imageCache: database,")),
    ("2 a capture argument that is not the binding", "after", lambda t: once(t, "Screen3_5.__safeDI_mockBuilder(database: database,", "Screen3_5.__safeDI_mockBuilder(database: Database(),")),
    ("3 an attribute the type's mock() does not spell", "after", lambda t: once(t, "    static func __safeDI_mockBuilder(", "    @MainActor static func __safeDI_mockBuilder(")),
    ("4 a builder in another type's extension", "after", lambda t: once(t, "extension Screen3_5 {\n    static func __safeDI_mockBuilder(", "extension Screen3_4 {\n    static func __safeDI_mockBuilder(")),
    ("4 a builder outside the mock condition", "after", lambda t: once(t, "#if DEBUG\nextension Screen3_5 {\n    static func __safeDI_mockBuilder(", "extension Screen3_5 {\n    static func __safeDI_mockBuilder(").replace(builder.group(1) + "}\n#endif", builder.group(1) + "}", 1)),
    ("5 one token of a builder's body", "after", lambda t: once(t, builder.group(1), builder.group(1).replace("Avatar(imageLoader: imageLoader)", "Avatar(imageLoader: ImageLoader(network: network, imageCache: imageCache))", 1))),
    ("5 one token of one mock()'s local function", "before", lambda t: once(t, "Screen3_5(viewModel: viewModel, avatar: avatar) }", "Screen3_5(viewModel: viewModel, avatar: avatar ) }")),
    ("7 a stale local function", "after", lambda t: substitute(t, r"^(        let session = .*\n)(?=        let screen3Builder)", lambda m: m.group(1) + stale)),
    ("8 a builder written twice", "after", lambda t: once(once(t, builder.group(1), builder.group(1) + builder.group(1).replace("__safeDI_mockBuilder(", "__safeDI_mockBuilder_2(", 1)), "Screen3_5.__safeDI_mockBuilder(database", "Screen3_5.__safeDI_mockBuilder_2(database")),
    ("8 a builder nothing calls", "after", lambda t: once(t, builder.group(1), builder.group(1) + builder.group(1).replace("__safeDI_mockBuilder(", "__safeDI_mockBuilder_2(", 1).replace("Avatar(", "Avatar( "))),
    ("a statement of a mock() body", "after", lambda t: once(t, "        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }\n", "")),
    ("text outside every mock()", "after", lambda t: once(t, "import SafeDI", "import SafeDI\nimport Foundation")),
]


def run(before_text, after_text):
    with tempfile.TemporaryDirectory(dir=os.environ.get("SAFEDI_TEST_TEMPORARY_DIRECTORY") or os.path.expanduser("~/cache")) as directory:
        open(f"{directory}/before.txt", "w").write(before_text); open(f"{directory}/after.txt", "w").write(after_text)
        result = subprocess.run([sys.executable, script, "--ignore-holds", f"{directory}/before.txt", f"{directory}/after.txt"], capture_output=True, text=True)
        return result.returncode, result.stdout


HEADER = "        func __safeDI_viewModel(safeDIOverrides: ViewModel3_0.SafeDIMockConfiguration) -> ViewModel3_0 {\n"
LOCAL_CALL = "            _ = __safeDI_screen5Builder(safeDIOverrides: .init())\n"
BUILDER_CALL = "            _ = Screen3_5.__safeDI_mockBuilder(database: database, imageCache: imageCache, network: network, safeDIOverrides: .init())\n"


def in_screen0(text, header, added):
    """Screen3_0's mock() with `added` as the first lines of its local function, declared by `header`."""
    start = text.index("\n    ) -> Screen3_0 {\n")
    position = text.index(HEADER, start)
    return text[:position] + header + added + text[position + len(HEADER):]


# A call written inside a local function of a mock(): (name, header, lines before the call, must pass).
INSIDE = [
    ("a call inside a local function", HEADER, "", True),
    ("6 a call beneath a @Sendable function", HEADER.replace("        func", "        @Sendable nonisolated func"), "", False),
    ("a capture the calling function binds itself", HEADER, "            let database = Database()\n", False),
]

failed = 0
for name, header, lines, passes in INSIDE:
    code, output = run(in_screen0(before, header, lines + LOCAL_CALL), in_screen0(after, header, lines + BUILDER_CALL))
    if (code == 0) != passes:
        failed += 1; print(f"FAILED: '{name}' should {'pass' if passes else 'fail'}\n{output}")
    else:
        print(f"ok: {name}: " + output.split("\n")[0 if passes else 1].strip()[:150])


def review_cases():
    """The mutations of the review of the first version (each passed then), and its two correct pairs that were refused:
    (name, before, after, must pass)."""
    tail_start = after.index("#if DEBUG\nextension Home3 {\n    static func __safeDI_mockBuilder")
    head, tail = after[:tail_start], after[tail_start:]
    block = re.search(r"#if DEBUG\nextension Screen3_5 \{\n    static func __safeDI_mockBuilder\(.*?\n\}\n#endif\n", tail, re.S).group(0)
    call = "Screen3_5.__safeDI_mockBuilder(database: database, imageCache: imageCache, network: network, safeDIOverrides: safeDIOverrides.screen5Builder)"
    opening = "extension Screen3_5 {\n    static func __safeDI_mockBuilder("
    signature = "    static func mock(\n        safeDIOverrides: SafeDIOverrides = .init()\n    ) -> Screen3_5 {"
    first = after.index(call)
    cases = [
        ("a builder under another condition", before, head + once(tail, "#if DEBUG\nextension Screen3_5 {", "#if RELEASE\nextension Screen3_5 {"), False),
        ("a builder under the opposite condition", before, head + once(tail, "#if DEBUG\nextension Screen3_5 {", "#if !DEBUG\nextension Screen3_5 {"), False),
        ("a public builder", before, head + once(tail, opening, opening.replace("static", "public static")), False),
        ("a capture parameter marked sending", before, head + once(tail, opening + "database: Database", opening + "database: sending Database"), False),
        ("a capture parameter marked isolated", before, head + once(tail, opening + "database: Database", opening + "database: isolated Database"), False),
        ("a capture parameter with a default value", before, head + once(tail, opening + "database: Database", opening + "database: Database = Database()"), False),
        ("a builder that only calls itself", before, after.rstrip("\n") + "\n\n#if DEBUG\nextension Home3 {\n    static func __safeDI_mockBuilderDead(safeDIOverrides: Home3.SafeDIMockConfiguration) -> Home3 {\n            Home3.__safeDI_mockBuilderDead(safeDIOverrides: safeDIOverrides)\n    }\n}\n#endif\n", False),
        ("a local function of a builder that nothing reaches", before, head + once(tail, "        func __safeDI_avatar(", "        func __safeDI_deadThing() -> Int {\n            fatalError()\n        }\n        func __safeDI_avatar("), False),
        ("an empty extension that held no builder", before, after.rstrip("\n") + "\n\nextension Home3 {\n}\n", False),
        ("a second copy of a builder with its captures in another order", before,
         (after[:first] + call.replace("mockBuilder(database: database, imageCache: imageCache,", "mockBuilderB(imageCache: imageCache, database: database,") + after[first + len(call):]).rstrip("\n") + "\n\n"
         + block.replace("__safeDI_mockBuilder(database: Database, imageCache: ImageCache,", "__safeDI_mockBuilderB(imageCache: ImageCache, database: Database,"), False),
        ("a second copy of a builder with an inner function renamed", before,
         (after[:first] + call.replace("mockBuilder(", "mockBuilderC(") + after[first + len(call):]).rstrip("\n") + "\n\n"
         + block.replace("__safeDI_mockBuilder(", "__safeDI_mockBuilderC(").replace("__safeDI_avatar(", "__safeDI_avatarX("), False),
        ("a builder that hands on a capture it does not take", before,
         once(after, "logger: Logger, network: Network, session: Session, safeDIOverrides: Screen3_1.SafeDIMockConfiguration", "logger: Logger, network: Network, safeDIOverrides: Screen3_1.SafeDIMockConfiguration")
         .replace("Screen3_1.__safeDI_mockBuilder(analytics: analytics, database: database, imageCache: imageCache, logger: logger, network: network, session: session, ", "Screen3_1.__safeDI_mockBuilder(analytics: analytics, database: database, imageCache: imageCache, logger: logger, network: network, "), False),
        ("a mock() attribute on its own line that the builder does not spell", once(before, signature, "    @MainActor\n" + signature), once(after, signature, "    @MainActor\n" + signature), False),
        ("a mock() attribute on its own line that the builder spells", once(before, signature, "    @MainActor\n" + signature),
         once(once(after, signature, "    @MainActor\n" + signature), opening, opening.replace("    static", "    @MainActor static")), False),
        ("a capture the builder never reads", before,
         after.replace("Screen3_6.__safeDI_mockBuilder(", "Screen3_6.__safeDI_mockBuilder(logger: logger, ").replace("extension Screen3_6 {\n    static func __safeDI_mockBuilder(", "extension Screen3_6 {\n    static func __safeDI_mockBuilder(logger: Logger, "), False),
        ("mocks under a compound condition", before.replace("#if DEBUG\n", "#if DEBUG || PREVIEWS\n"), after.replace("#if DEBUG\n", "#if DEBUG || PREVIEWS\n"), True),
        ("mocks under no condition", re.sub(r"(?m)^\}\n#endif\n", "}\n", re.sub(r"(?m)^#if DEBUG\n", "", before)), re.sub(r"(?m)^\}\n#endif\n", "}\n", re.sub(r"(?m)^#if DEBUG\n", "", after)), True),
    ]
    return cases


for name, before_text, after_text, passes in review_cases():
    code, output = run(before_text, after_text)
    if (code == 0) != passes:
        failed += 1; print(f"FAILED: '{name}' should {'pass' if passes else 'fail'}\n{output}")
    else:
        print(f"ok: {name}: " + output.split("\n")[0 if passes else 1].strip()[:150])
code, output = run(before, after)
if code != 0 or "equal after rewrite 1" not in output:
    failed += 1; print("FAILED: the fixture pair is not equal after the rewrite\n" + output)
held = subprocess.run([sys.executable, script, f"{fixtures}/before.txt", f"{fixtures}/after.txt"], capture_output=True, text=True)
if "held" in held.stdout and held.returncode == 0:
    failed += 1; print("FAILED: a held entry exits 0")
for name, side, edit in EDITS:
    edited = edit(before if side == "before" else after)
    assert edited != (before if side == "before" else after), name
    code, output = run(edited if side == "before" else before, edited if side == "after" else after)
    if code == 0 or "unclassified 1" not in output:
        failed += 1; print(f"FAILED: edit '{name}' still passes\n{output}")
    else:
        print(f"ok: {name}: " + output.split("\n")[1].strip()[:150])
print(f"{failed} FAILED")
sys.exit(1 if failed else 0)
