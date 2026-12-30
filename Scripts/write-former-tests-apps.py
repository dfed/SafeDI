#!/usr/bin/env python3
"""Writes the listed set `former-tests` of release acceptance, and which test each of its apps comes from.

Usage: write-former-tests-apps.py RECORDING.jsonl [--check | --append]

The set holds the apps that only tests of the former generator used, the one that built a tree for each root. Each line of
RECORDING.jsonl is one app those tests generated code for: `id`, `tests` (`Suite/test` of each that used it), `types` (how
many `@Instantiable` declarations it has) and `text`, its sources with a line `// module: NAME package: NAME` before each
module's. A line with `"later": true` holds an app found after the others had their seeds: its seed comes after theirs. It writes

- `Tests/SafeDIToolTestSupport/GraphFuzzerCrossModuleFormerTestsGraphs.swift`, the apps, in which a line's index is its seed;
- `Scripts/former-tests-apps.tsv`, each seed with each test it comes from, and below them each app left out, with the reason.

With `--check` it writes nothing and fails if either file differs from what it would write. With `--append` RECORDING.jsonl holds
new apps alone: the two files keep the apps and rows they have, and each app they don't hold yet follows with the next seed.
"""

import collections
import itertools
import json
import pathlib
import re
import sys

REPOSITORY = pathlib.Path(__file__).resolve().parent.parent
GRAPHS = REPOSITORY / "Tests/SafeDIToolTestSupport/GraphFuzzerCrossModuleFormerTestsGraphs.swift"
TESTS = REPOSITORY / "Scripts/former-tests-apps.tsv"
# How many of the apps a pull request judges, and how many declarations an app may have.
PULL_REQUEST_APPS = 150
MOST_TYPES = 50
# The apps no comparison of values can be made of: an app the macro rejects, or whose own text doesn't compile.
NOT_COMPILABLE = frozenset("""
old-15 old-53 old-61 old-65 old-68 old-72 old-86 old-89 old-91 old-241 old-244 old-251 old-252
old-253 old-277 old-330 old-423 old-668
""".split())
# The larger sizes of an app whose layers each build the layer above again: its values double with each layer, and the comparison
# of the second size already takes gigabytes. The smallest size, `read-168`, is in the list. The
# app of `mock_answersFilledCallInWorkLinearInLayers_whenEveryLayerHoldsTwoSelfCycles` holds two of its layers for that reason.
LARGER_SIZES = frozenset("read-166 read-167 read-169 read-170".split())
# Apps that 2.4.6 refuses, a library beside a form of the app it doesn't belong to.
REFUSED_BY_LAST_RELEASE = frozenset("read-79 read-86 read-90".split())
# What an app says otherwise than its test did, by the app's `id`: a type whose `instantiate(…)` throws a value away hides from
# the comparison what generated code passed for it, and a type that requires an optional value (`@Received let x: X?`) is a
# shape SafeDI makes no promise about.
CHANGES = {
    "old-46": [
        ("        Client()\n", "        Client(retryCount: retryCount, pollInterval: pollInterval())\n"),
        (
            "public struct Client {\n    public init() {}\n",
            "public struct Client {\n    public init(retryCount: Int, pollInterval: Int) {\n        self.retryCount = retryCount\n"
            "        self.pollInterval = pollInterval\n    }\n\n    public let retryCount: Int\n    public let pollInterval: Int\n",
        ),
    ],
    "old-51": [
        ("    let leaf: Leaf\n}", "    let leaf: Leaf\n    let name: String\n}"),
        ("Feature(token: token, leaf: leaf)", "Feature(token: token, leaf: leaf, name: name)"),
    ],
    "read-117": [
        ("        Poller()\n", "        Poller(pollInterval: pollInterval())\n"),
        (
            "    public init() {}\n",
            "    public init(pollInterval: Int) {\n        self.pollInterval = pollInterval\n    }\n\n    public let pollInterval: Int\n",
        ),
    ],
    "read-123": [("@Received let leafAlias: Leaf?", "@Received(onlyIfAvailable: true) let leafAlias: Leaf?")],
    "read-124": [("@Received let tokenBuilder: Instantiator<Token>?", "@Received(onlyIfAvailable: true) let tokenBuilder: Instantiator<Token>?")],
}
SEPARATOR = "\x01"
SAFEDI_ATTRIBUTES = ("@Instantiated", "@Received", "@Forwarded")


# MARK: What a test wrote, in the form the listed sets hold


def with_changes(app):
    """The app's text with its `CHANGES`, each of which it holds once."""
    text = app["text"]
    for original, replacement in CHANGES.get(app["id"], []):
        if text.count(original) != 1:
            sys.exit(f"{app['id']} doesn't hold this once: {original}")
        text = text.replace(original, replacement)
    return text


def with_declarations_at_margin(text):
    """The app with each indented top-level declaration moved to the margin: the fixture gives a type its seed's prefix only there."""
    lines = []
    depth = 0
    margin = 0
    for line in text.split("\n"):
        if depth == 0 and line.strip():
            margin = len(line) - len(line.lstrip(" "))
        lines.append(line[min(margin, len(line) - len(line.lstrip(" "))) :])
        depth += len(re.findall(r"[{(]", line)) - len(re.findall(r"[)}]", line))
    return "\n".join(lines)


def formatted(text):
    """The app with spaces for tabs, each attribute and each class body on lines of its own, and `public let` for the SafeDI properties of a public type
    whose types are public, which the probes read."""
    text = re.sub(r"(?m)^\t+", lambda tabs: "    " * len(tabs[0]), text)
    text = with_declarations_at_margin(text)
    text = re.sub(
        r"(?m)^@Instantiable\(\n((?:    [^\n]*\n)+)\)$",
        lambda attribute: "@Instantiable(" + " ".join(line.strip() for line in attribute[1].split("\n")).strip().rstrip(",") + ")",
        text,
    )
    text = re.sub(r"(?m)^(@Instantiable(?:\([^\n]*?\))?) ((?:public |package |open )?(?:final )?(?:class|struct|actor) )", r"\1\n\2", text)
    text = re.sub(r"(?m)^(@Instantiable.*\n.*) \{ (.*) \}$", r"\1 {\n    \2\n}", text)
    hidden_names = set(re.findall(r"(?m)^(?:@\w+ )?(?:package )?(?:final )?(?:class|struct|enum|protocol|actor|typealias) (\w+)", text))
    lines = []
    is_in_public_type = False
    for line in text.split("\n"):
        if line and not line[0].isspace():
            is_in_public_type = bool(re.match(r"(@\w+ )?(public|open) (final )?(class|struct)", line))
        if is_in_public_type and re.match(r"    @(Instantiated|Received|Forwarded)(\(.*\))? (let|var) ", line) and not hidden_names & set(re.findall(r"\w+", line)):
            line = re.sub(r" (let|var) ", r" public \1 ", line, count=1)
        lines.append(line)
    return "\n".join(lines)


def with_sorted_imports(text):
    """The app with each module's imports at its top, the first module's added where a module it imports has it; and without a
    creation stamp of the test's own, since the fuzzer gives each class one."""
    text = re.sub(r"(?m)^    let differentialValueCreationStamp = \w+\.next\(\)\n", "", text)
    text = re.sub(r"(?m)^public enum ApartStamp \{\n(?:[^}\n].*\n|\n|\t.*\n)*?\}\n", "", text)
    sections = re.split(r"(?m)^(?=// module: )", text)
    module_names = [re.match(r"// module: (\w+)", section)[1] for section in sections[1:]]
    imports_by_module = {}
    for index, section in enumerate(sections[1:], 1):
        module_name = module_names[index - 1]
        imports = list(dict.fromkeys(re.findall(r"(?m)^import (\w+)$", section)))
        if imports and module_names[0] not in (module_name, *imports) and any(module_names[0] in imports_by_module.get(name, ()) for name in imports):
            imports.insert(0, module_names[0])
        imports_by_module[module_name] = imports
        header, _, body = re.sub(r"(?m)^import \w+\n", "", section).partition("\n")
        sections[index] = header + "\n" + "".join(f"import {name}\n" for name in imports) + body
    return "".join(sections)


def with_stored_parameters(text):
    """The app with each initializer that ends in `fatalError`, or whose body is empty, storing its parameters instead, so that
    a probe can build the type; and with a property for each parameter no property holds, which shows what generated code
    passes for it."""
    declarations = []
    for declaration in re.split(r"(?m)(?<=^\}\n)", text):
        declaration = with_property_for_each_parameter(with_erased_value(declaration))
        stored_names = set(re.findall(r"(?m)^    .*\b(?:let|var) (\w+):", declaration))

        def storing_initializer(initializer):
            names = [parameter.split(":")[0].strip().split(" ")[-1] for parameter in split_arguments(initializer[2]) if parameter.strip()]
            names = [name for name in names if name in stored_names]
            if not names:
                return initializer[0]
            return f"{initializer[1]}init({initializer[2]}) {{\n" + "".join(f"        self.{name} = {name}\n" for name in names) + "    }"

        declaration = re.sub(r"(?m)^(    (?:public )?)init\((.*)\) \{\n        fatalError\([^\n]*\)\n    \}", storing_initializer, declaration)
        declaration = re.sub(r"(?m)^(    (?:public )?)init\((.+)\) \{\}$", storing_initializer, declaration)
        declarations.append(with_returned_text(declaration))
    return "".join(declarations)


def with_erased_value(declaration):
    """The type with the value its unlabeled initializer erases in a property, where it throws the value away: nothing beneath it would be compared."""
    return re.sub(
        r"(?m)^    (public )?init\(_ (\w+): (?:some |any )?(\w+)\) \{\}$",
        lambda initializer: f"    {initializer[1] or ''}let {initializer[2]}: any {initializer[3]}\n\n    {initializer[1] or ''}init(_ {initializer[2]}: any {initializer[3]}) {{\n        self.{initializer[2]} = {initializer[2]}\n    }}",
        declaration,
    )


def with_returned_text(declaration):
    """The type with the text each closure it holds returns, since two closures can't be told apart."""
    for name, is_optional in re.findall(r"(?m)^    [^\n]*\blet (\w+): \(?(?:@Sendable )?\(\) -> String(\)\?)?$", declaration):
        text_property = f"    let {name}Text: String{'?' if is_optional else ''}\n"
        declaration = re.sub(rf"(?m)^(        self\.{name} = {name}\n)", rf"\1        self.{name}Text = {name}{'?' if is_optional else ''}()\n", declaration)
        declaration = re.sub(r"(?m)^(    (?:public )?init\()", lambda match: text_property + match[1], declaration, count=1)
    return declaration


def with_property_for_each_parameter(declaration):
    """The type with a property for each labelled parameter of its initializers that none of its properties holds, and with each
    initializer that has a body of its own storing it."""
    held_names = set(re.findall(r"(?m)^    .*\b(?:let|var) (\w+)\b", declaration))
    added = {}

    def storing_initializer(initializer):
        names = []
        for parameter in split_arguments(initializer[2]):
            label, _, parameter_type = parameter.partition(": ")
            if not re.fullmatch(r"\w+", label) or label in held_names or parameter_type.startswith("some "):
                continue
            added[label] = parameter_type.split(" = ")[0].removeprefix("@escaping ")
            names.append(label)
        if not names or initializer[3] == "}" or initializer[4].startswith("        fatalError("):
            return initializer[0]
        return f"{initializer[1]}init({initializer[2]}) {{\n" + "".join(f"        self.{name} = {name}\n" for name in names) + initializer[4]

    declaration = re.sub(r"(?m)^(    (?:public )?)init\((.+)\) \{(\}?)\n(.*)", storing_initializer, declaration)
    properties = "".join(f"    let {name}: {property_type}\n" for name, property_type in added.items())
    return re.sub(r"(?m)^(    (?:public )?init\()", lambda match: properties + match[1], declaration, count=1)


def with_declarations_apart(text):
    """The app with a blank line between two declarations, each of which is listed on its own."""
    lines = text.split("\n")
    spaced = []
    condition_depth = 0
    for index, line in enumerate(lines):
        condition_depth += line.startswith("#if") - line.startswith("#endif")
        spaced.append(line)
        is_followed = condition_depth == 0 and index + 1 < len(lines) and lines[index + 1].strip()
        ends_declaration = line and not line.startswith(("import ", "//")) and not line[0].isspace() and (line in ("}", "#endif") or (line.endswith("}") and "{" in line))
        if is_followed and ends_declaration:
            spaced.append("")
    return "\n".join(spaced)


# MARK: The listed sets' lines


def split_arguments(text):
    """The arguments of a list, split at each comma outside brackets."""
    arguments = []
    depth = 0
    current = ""
    for index, character in enumerate(text):
        if character in "<([":
            depth += 1
        elif character in ")]" or (character == ">" and text[index - 1 : index] != "-"):
            depth -= 1
        if character == "," and depth == 0:
            arguments.append(current.strip())
            current = ""
        else:
            current += character
    if current.strip():
        arguments.append(current.strip())
    return arguments


def encoded_class(declaration):
    """The `C~` line of an `@Instantiable` final class that only stores what its initializer takes, or `None`."""
    lines = declaration.split("\n")
    if len(lines) < 3:
        return None
    header = re.match(r"^@Instantiable(?:\((?P<arguments>.*)\))?\npublic final class (?P<name>\w+): (?P<conformances>[^{]*) \{$", "\n".join(lines[:2]))
    initializer = re.match(r"^    (?P<access>public |)init\((?P<parameters>.*)\) \{(?P<body>.*)$", lines[2])
    if not header or not initializer:
        return None
    parameters = [parameter.split(": ", 1) for parameter in split_arguments(initializer["parameters"])]
    if any(len(parameter) != 2 for parameter in parameters):
        return None
    body = initializer["body"].strip()
    index = 3
    if body:
        if not body.endswith("}"):
            return None
        assignments = [assignment.strip() for assignment in body[:-1].split(";") if assignment.strip()]
    else:
        assignments = []
        while index < len(lines) and lines[index] != "    }":
            assignments.append(lines[index].strip())
            index += 1
        if index == len(lines):
            return None
        index += 1
    if assignments != [f"self.{label} = {label}" for label, _ in parameters]:
        return None
    properties = [re.match(r"^    (@\w+(?:\(.*\))?) public let (\w+): (.*)$", line) for line in lines[index:-1] if line]
    if not all(properties) or lines[-1] != "}" or [found[2] for found in properties] != [label for label, _ in parameters]:
        return None
    encoded = []
    for found, (_, parameter_type) in zip(properties, parameters):
        attribute, label, property_type = found.groups()
        if "#" in attribute + label + property_type + parameter_type:
            return None
        encoded.append(f"{attribute}#{label}#{property_type}" + ("" if parameter_type == property_type else f"#{parameter_type}"))
    return f"C~{header['arguments'] or ''}~{header['name']}~{header['conformances']}~{initializer['access'].strip()}~{'^'.join(encoded)}"


def is_read_as_class(declaration):
    """Whether the fuzzer reads the declaration's properties from its text, and gives the class a creation stamp."""
    if "~" in declaration:
        return False
    lines = [line for line in declaration.split("\n") if line != "@MainActor"]
    return (
        len(lines) >= 3
        and lines[0].startswith("@Instantiable")
        and bool(re.match(r"(public final class|public class|open class) \w+: .* \{$", lines[1]))
        and lines[-1] == "}"
        and all(" public let " in line or " public var " in line for line in lines if re.match(r"\s+@(Instantiated|Received|Forwarded)\b", line))
    )


def encoded_app(text):
    """The declarations of the app, each on a line of its own as `declarationTable` holds them."""
    declarations = []
    for section in re.split(r"(?m)^(?=// module: )", text):
        if not section.strip():
            continue
        header, _, body = section.partition("\n")
        module_name, package_name = re.match(r"// module: (\w+) package: (\w+)$", header).groups()
        lines = body.split("\n")
        preamble = list(itertools.takewhile(lambda line: line.startswith(("// ", "import ")), lines))
        unread = [line for line in preamble if not line.startswith(("import ", "// sees: "))]
        if unread:
            sys.exit(f"A module's preamble holds a line the listed sets have no form for: {unread[0]}")
        imports = " ".join(line.removeprefix("import ") for line in preamble if line.startswith("import "))
        seen_modules = " ".join(line.removeprefix("// sees: ") for line in preamble if line.startswith("// sees: "))
        declarations.append(f"M~{module_name}~{imports}~{seen_modules}" + ("" if package_name == "shop" else f"~{package_name}"))
        for declaration in re.split(r"\n\n+(?=\S)", "\n".join(lines[len(preamble) :]).strip("\n")):
            declaration = declaration.strip("\n")
            if not declaration.strip():
                continue
            if any(character in declaration for character in SEPARATOR + "~^\\") or '"""' in declaration:
                sys.exit(f"A declaration holds a character the listed sets use themselves:\n{declaration}")
            encoded = encoded_class(declaration)
            if encoded is None:
                encoded = ("S~" if is_read_as_class(declaration) else "R~") + declaration.replace("\n", "^")
            declarations.append(with_serial(encoded))
    return SEPARATOR.join(declarations)


def with_serial(declaration):
    """An encoded declaration whose initializer only counts how often it runs, with the count it reached stored: the comparison
    reads stored properties alone, so it wouldn't notice a value that is made twice."""
    return re.sub(
        r"public init\(\) \{(?:\^        | )([\w.]+) \+= 1(?:\^    | )\}",
        r"public init() {^        \1 += 1^        serial = \1^    }^^    public let serial: Int",
        declaration,
    )


# MARK: Which apps a pull request judges


FEATURES = {
    "root": r"isRoot: true",
    "tree": r"generateDependencyTree: true",
    "public": r"generateMock: .public",
    "mock": r"generateMock: true",
    "only": r"mockOnly: true",
    "attr": r"mockAttributes",
    "extra": r"fulfillingAdditionalTypes",
    "custom": r"customMockName",
    "I": r"@\w+(\(.*\))? (public )?let \w+: Instantiator<",
    "SI": r"let .*: SendableInstantiator<",
    "E": r"let .*: ErasedInstantiator<",
    "SE": r"let .*: SendableErasedInstantiator<",
    "L": r"let .*: LazilyInstantiated<",
    "SL": r"let .*: SendableLazilyInstantiated<",
    "fwd": r"@Forwarded",
    "oia": r"onlyIfAvailable: true",
    "ren": r"fulfilledByDependencyNamed",
    "ful": r"fulfilledByType",
    "erased": r"erasedToConcreteExistential",
    "ext": r"(?m)^extension \w+: Instantiable",
    "struct": r"public struct",
    "actor": r"actor ",
    "main": r"@MainActor",
    "cond": r"#if",
    "generic": r"(class|struct) \w+<",
    "defaults": r"init\(.* = ",
    "closure": r"-> Void",
    "mockfn": r"static func mock\(",
}


def features(text, suite):
    """What the app has, as `feature=count`, so that apps that share little are judged first."""
    counts = {"modules": text.count("// module: "), "types": min(text.count("@Instantiable"), 12), "suite": suite}
    counts.update((name, min(len(re.findall(pattern, text)), 3)) for name, pattern in FEATURES.items())
    return {f"{name}={count}" for name, count in counts.items()}


def seeds_in_order(apps):
    """The indices of the apps in the order of their seeds: first those that hold every feature and then the most pairs of
    features, up to `PULL_REQUEST_APPS`, and then the rest; and how many come first."""
    feature_sets = [features(app["text"], app["tests"][0].split("/")[0]) for app in apps]
    pair_sets = [set(itertools.combinations(sorted(found), 2)) for found in feature_sets]
    chosen = []
    left = set(range(len(apps)))
    for sets, limit in ((feature_sets, len(apps)), (pair_sets, PULL_REQUEST_APPS)):
        held = set().union(*(sets[index] for index in chosen))
        while left and len(chosen) < limit:
            best = max(left, key=lambda index: (len(sets[index] - held), -index))
            if not sets[best] - held:
                break
            chosen.append(best)
            left.discard(best)
            held |= sets[best]
    return sorted(chosen) + sorted(left), len(chosen)


# MARK: The files


def listed_apps():
    """The apps `GRAPHS` lists, each as `encoded_app` gives it, and how many of them a pull request judges."""
    text = GRAPHS.read_text()
    properties, declarations, lines = (
        [line[1:] for line in re.search(rf'static let {name} = """\n(.*?)\t"""', text, re.DOTALL)[1].split("\n")[:-1]]
        for name in ("propertyTable", "declarationTable", "list")
    )

    def with_properties(declaration):
        parts = declaration.split("~")
        if parts[0] == "C" and parts[5]:
            parts[5] = "^".join(properties[int(number)] for number in parts[5].split(","))
        return "~".join(parts)

    declarations = [with_properties(declaration) for declaration in declarations]
    apps = [SEPARATOR.join(with_serial(declarations[int(number)]) for number in line.split(" ")) for line in lines]
    return apps, int(re.search(r"/// The first (\d+) hold every feature", text)[1])


def graphs_file(encoded_apps, pull_request_count, license_text):
    property_numbers = {}
    declaration_numbers = {}
    app_lines = []
    for app in encoded_apps:
        numbers = []
        for declaration in app.split(SEPARATOR):
            if declaration.startswith("C~"):
                parts = declaration.split("~")
                if parts[5]:
                    parts[5] = ",".join(str(property_numbers.setdefault(found, len(property_numbers))) for found in parts[5].split("^"))
                declaration = "~".join(parts)
            numbers.append(str(declaration_numbers.setdefault(declaration, len(declaration_numbers))))
        app_lines.append(" ".join(numbers))

    def body(lines):
        return "".join(f"\t{line}\n" for line in lines)

    return f'''{license_text}
// MARK: - Cross-module matrix: former tests

extension GraphFuzzerCrossModuleFormerTests {{
	/// The properties the apps' classes declare, one a line (`attribute#label#type`, and `#` and the initializer's parameter
	/// type where it differs), numbered from 0.
	static let propertyTable = """
{body(property_numbers)}\t"""

	/// The declarations the apps hold, one a line, numbered from 0: `M~module~imports~sees`, which begins a module;
	/// `C~arguments~name~conformances~access~properties`, an `@Instantiable` final class whose properties are numbers of
	/// `propertyTable`; `S~text`, any other `@Instantiable` class whose properties
	/// the fuzzer reads from its text; `R~text`, any other declaration. A text is as the test wrote it, its line breaks spelled `^`.
	static let declarationTable = """
{body(declaration_numbers)}\t"""

	/// The apps, one a line: the numbers of their declarations in `declarationTable`, in order. A line's index is its seed.
	/// The first {pull_request_count} hold every feature the apps have, and then the most pairs of features these many apps hold; the rest follow
	/// in the recording's order. `Scripts/former-tests-apps.tsv` names the tests each seed comes from, and
	/// `Scripts/write-former-tests-apps.py` wrote both. A new app goes at the end, so that the seeds of the others stay.
	static let list = """
{body(app_lines)}\t"""
}}
'''


def main():
    arguments = [argument for argument in sys.argv[1:] if argument not in ("--check", "--append")]
    if len(arguments) != 1:
        sys.exit(__doc__)
    apps = []
    left_out = []
    seen = {}
    with open(arguments[0]) as recording:
        for app in map(json.loads, recording):
            if app["types"] > MOST_TYPES:
                left_out.append((app, f"more than {MOST_TYPES} types"))
                continue
            if app["id"] in NOT_COMPILABLE:
                left_out.append((app, "its own text doesn't compile, or the macro rejects it"))
                continue
            if app["id"] in LARGER_SIZES:
                left_out.append((app, "a larger size of an app in the list, with too many values to compare"))
                continue
            if app["id"] in REFUSED_BY_LAST_RELEASE:
                left_out.append((app, "2.4.6 refuses it"))
                continue
            if "additionalDirectoriesToInclude" in app["text"]:
                left_out.append((app, "it adds directories, which the listed sets have no form for"))
                continue
            app["text"] = with_declarations_apart(with_stored_parameters(with_sorted_imports(formatted(with_changes(app)))))
            same = seen.setdefault(re.sub(r"\s+", "", app["text"]), app)
            if same is not app:
                same["tests"] += app["tests"]
                continue
            apps.append(app)
    left_out_rows = [f"left out: {reason}\t{test}\n" for app, reason in left_out for test in sorted(set(app["tests"]))]
    if "--append" in sys.argv:
        encoded_apps, pull_request_count = listed_apps()
        former_rows = TESTS.read_text().splitlines(keepends=True)[1:]
        tests_by_seed = collections.defaultdict(set)
        for row in former_rows:
            if not row.startswith("left out: "):
                seed, test = row.rstrip("\n").split("\t")
                tests_by_seed[int(seed)].add(test)
        for app in apps:
            encoded = encoded_app(app["text"])
            if encoded not in encoded_apps:
                encoded_apps.append(encoded)
            tests_by_seed[encoded_apps.index(encoded)].update(app["tests"])
        left_out_rows = [row for row in former_rows if row.startswith("left out: ")] + left_out_rows
    else:
        first_apps = [index for index, app in enumerate(apps) if not app.get("later")]
        first_order, pull_request_count = seeds_in_order([apps[index] for index in first_apps])
        order = [first_apps[index] for index in first_order] + [index for index, app in enumerate(apps) if app.get("later")]
        encoded_apps = [encoded_app(apps[index]["text"]) for index in order]
        tests_by_seed = {seed: apps[index]["tests"] for seed, index in enumerate(order)}
    license_text = "".join(itertools.takewhile(lambda line: line.startswith("//"), GRAPHS.read_text().splitlines(keepends=True)))
    rows = [f"{seed}\t{test}\n" for seed, tests in sorted(tests_by_seed.items()) for test in sorted(set(tests))] + left_out_rows
    written = {
        GRAPHS: graphs_file(encoded_apps, pull_request_count, license_text),
        TESTS: "seed\ttest\n" + "".join(rows),
    }
    if "--check" in sys.argv:
        differing = [str(path.relative_to(REPOSITORY)) for path, text in written.items() if not path.exists() or path.read_text() != text]
        if differing:
            sys.exit(f"Not what the recording gives: {', '.join(differing)}")
    else:
        for path, text in written.items():
            path.write_text(text)
    print(f"{len(encoded_apps)} apps, {pull_request_count} of them in a pull request's part; {len(left_out)} left out")


if __name__ == "__main__":
    main()
