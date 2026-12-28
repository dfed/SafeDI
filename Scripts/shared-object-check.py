#!/usr/bin/env python3
"""Usage: shared-object-check.py [--threads [--in-turn]] [--jobs N] [--swift-version 5] TOOL BIN_PATH APPS OUTPUT
       shared-object-check.py --known-answers [--jobs N] TOOL BIN_PATH

Swift 6 stops an app of which an earlier SafeDITool's code compiled. Did it find a data race, or did it stop a safe app?
The compiler's words don't say, and neither does compiling the app as one hand-written module. This script generates an
app's code with TOOL (a `SafeDITool`), compiles it in Swift 5, where a race is only a warning, starts the app, opens every
builder in it and compares the objects: can one object whose type isn't `Sendable` be reached from inside an actor and
from outside it? Run it over the apps that a release candidate newly stops, before the release notes call them unsafe.

BIN_PATH is what `swift build --traits sourceBuild --show-bin-path` prints after a build. `SWIFTC` names another compiler.
APPS is a `.swift` file, a folder of them, or a `.jsonl` file whose lines hold `app` and `text`. An app starts each of its
modules with a line `// module: NAME package: PACKAGE`, an app of one module needs none, and it has a type with
`isRoot: true`. OUTPUT gets a line `app, answer, why` for each app, tab-separated:

  race       an actor and code outside it, or two actors, reach one object whose type isn't `Sendable`
  race-task  the same between the app's code and a task that opens a `Sendable` builder
  promise    one object is shared, but on one side only through a class that its author marked `Sendable`
  builder    only an `Instantiator` is shared, and what it makes on the two sides shares nothing: no run can race
  filled     only a `LazilyInstantiated` is shared, and its value was made before that: both sides only read it
  struct     only a struct or an enum that isn't `Sendable` is held on both sides, and each side has its own copy
  apart      nothing of the kind is shared. `nil: Sheet.badge` beside it names an optional property that stayed empty:
             a value that got lost can't be shared, so check the app's values too
  ask        the script can't tell, and says why. Never read it as `apart`

`--threads` also uses the object of each `race` on two threads at once, one of them inside the actor, and counts the
updates that get lost; `--in-turn` runs the two one after the other, which must lose none.

`--known-answers` checks the script itself: it judges the apps under Scripts/shared-object-check/known-answers/, each of which
names its answer in its first line, and exits 1 when an answer differs. Each `race`
among them loses updates or crashes with `--threads`, and none does with `--in-turn`. To add an app, add a file."""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
WALK = os.path.join(HERE, "shared-object-check", "Walk.swift")
KNOWN = os.path.join(HERE, "shared-object-check", "known-answers")
MODULE_LINE = re.compile(r"^// module: (\w+)(?: package: (\w+))?", re.MULTILINE)
DECLARATION = re.compile(
    r"^[ \t]*((?:@\w+(?:\([^\n]*\))?[ \t\n]+)*)"
    r"((?:(?:public|final|open|package|internal|private|fileprivate|nonisolated|indirect)[ \t]+)*)"
    r"(class|struct|enum|actor|protocol)[ \t]+(\w+)(<[^{\n]*?>)?[ \t]*(?::([^{]*))?\{",
    re.MULTILINE,
)
CONFORMING_EXTENSION = re.compile(r"^[ \t]*(?:@\w+[ \t]+)*(?:public )?extension (\w+)[ \t]*:([^{]*)\{", re.MULTILINE)
FORWARDED = re.compile(
    r"@Forwarded(?:\([^\n]*?\))?\s+(?:(?:public|private|package|internal|nonisolated)(?:\(set\))?\s+)*(?:let|var)\s+"
    r"(\w+)\s*:\s*([^\n{=]+?)\s*(?=[\n{=;])"
)
HANDED_ON = re.compile(r"@(?:Received|Forwarded)\b([^\n]*(?:\n[ \t]*(?:public |internal |private )*let [^\n]*)?)")
NUMBERS = ("Int", "UInt", "Double", "Float", "Int64", "UInt64", "Int32")


def attribute_names(attributes):
    return set(re.findall(r"@(\w+)", re.sub(r"\([^\n]*\)", "", attributes)))


class Declarations:
    """What an app's text says about its types: which are `Sendable`, and on which global actor each lives."""

    def __init__(self, text):
        self.types = {}
        self.ambiguous = set()
        global_actors = {"MainActor"} | {found[4] for found in DECLARATION.finditer(text) if "globalActor" in attribute_names(found[1])}
        for found in DECLARATION.finditer(text):
            declaration = {
                "kind": found[3],
                "parents": set(re.findall(r"\w+", re.sub(r"\bwhere\b.*", "", found[6] or "", flags=re.DOTALL))),
                "actor": min(attribute_names(found[1]) & global_actors, default=None),
                "root": "isRoot: true" in found[1],
            }
            earlier = self.types.setdefault(found[4], declaration)
            if (earlier["parents"], earlier["actor"]) != (declaration["parents"], declaration["actor"]):
                self.ambiguous.add(found[4])
        for found in CONFORMING_EXTENSION.finditer(text):
            if found[1] in self.types:
                self.types[found[1]]["parents"] |= set(re.findall(r"\w+", found[2]))
        self.roots = [name for name, declaration in self.types.items() if declaration["root"]]
        self.isolated = {name: actor for name in self.types if (actor := self.global_actor(name))}
        self.sendable = {name for name in self.types if self.is_sendable(name)}
        # Only a value that a type receives or is handed copies another's; two places can also each make a struct.
        handed = set(re.findall(r"\w+", " ".join(HANDED_ON.findall(text))))
        self.copied = {name for name, declaration in self.types.items() if declaration["kind"] in ("struct", "enum") and name in handed} - self.sendable

    def global_actor(self, name, seen=()):
        declaration = self.types.get(name)
        if declaration is None or name in seen or declaration["kind"] == "actor":
            return None
        inherited = (self.global_actor(parent, (*seen, name)) for parent in sorted(declaration["parents"]))
        return declaration["actor"] or next(filter(None, inherited), None)

    def is_sendable(self, name, seen=()):
        if name in ("Sendable", "Actor", "Error", "GlobalActor"):
            return True
        declaration = self.types.get(name)
        if declaration is None or name in seen:
            return False
        return declaration["kind"] == "actor" or self.global_actor(name) is not None or any(self.is_sendable(parent, (*seen, name)) for parent in declaration["parents"])


def body(text, start):
    depth = 0
    for index in range(start, len(text)):
        depth += (text[index] == "{") - (text[index] == "}")
        if depth == 0:
            return text[start:index]
    return text[start:]


def forwarded_values(text, types):
    """A Swift closure for each type's forwarded properties that makes values for them; a kind it can't make is left out,
    and the app then answers `ask`."""
    bodies = {found[4]: body(text, found.end() - 1) for found in DECLARATION.finditer(text) if found[3] in ("class", "struct", "actor")}
    without_arguments = [name for name, source in bodies.items() if re.search(r"\binit\(\)", source)]
    aliases = {found[1]: found[2].strip() for found in re.finditer(r"^[ \t]*(?:public )?typealias (\w+) = ([^\n]+)$", text, re.MULTILINE)}

    def expression(kind):
        kind = kind.strip().rstrip("?")
        kind = aliases.get(kind, kind).strip().rstrip("?").strip()
        if kind.startswith("(") and kind.endswith(")") and "->" not in kind and "," not in kind:
            kind = kind[1:-1].strip()
        if kind in ("String", "Substring"):
            return '"x"'
        elif kind in NUMBERS:
            return "1"
        elif kind == "Bool":
            return "true"
        elif kind in ("Void", "()", ""):
            return "()"
        elif "->" in kind:
            function = re.match(r"^\(?((?:@\w+ )*)\(([^()]*)\)[^>]*->\s*(.+?)\)?$", kind)
            result = function and ("" if function[3] in ("Void", "()", "(") else expression(function[3]))
            if result is None:
                return None
            arguments = " " + ", ".join("_" for _ in function[2].split(",")) + " in" if function[2].strip() else ""
            return f"{{{arguments} {result} }}"
        elif made := re.match(r"^(?:Sendable)?(?:LazilyInstantiated|Instantiator)<(.+)>$", kind):
            value = expression(made[1])
            return value and f"{kind} {{ {value} }}"
        name = re.sub(r"^(any|some) ", "", kind)
        if name in types and types[name]["kind"] == "protocol":
            name = next((candidate for candidate in without_arguments if name in types[candidate]["parents"]), None)
        return f"{name}()" if name in without_arguments else None

    makers = set()
    for source in bodies.values():
        # The macro lists forwarded properties by label.
        values = sorted((label, kind, expression(kind)) for label, kind in FORWARDED.findall(source))
        if not values or any(value is None for _, _, value in values):
            continue
        elif len(values) == 1:
            _, kind, value = values[0]
        else:
            kind = "(" + ", ".join(f"{label}: {kind}" for label, kind, _ in values) + ")"
            value = "(" + ", ".join(f"{label}: {value}" for label, _, value in values) + ")"
        makers.add(f"\t{{ let value: {kind} = {value}; return value }},")
    return "\n".join(sorted(makers))


def swift_strings(names):
    return ", ".join(json.dumps(name) for name in sorted(names))


class Check:
    def __init__(self, options, directory):
        self.options = options
        self.directory = directory
        self.tool = os.path.abspath(options.tool)
        path = os.path.abspath(options.bin_path)
        self.library = path if os.path.exists(f"{path}/SafeDI.swiftmodule") else f"{path}/Modules"
        macros = next((file for file in (f"{path}/SafeDIMacros-tool", f"{path}/SafeDIMacros") if os.path.isfile(file)), None)
        objects = [f"{path}/SafeDI.build/{file}" for file in sorted(os.listdir(f"{path}/SafeDI.build")) if file.endswith(".o")] if os.path.isdir(f"{path}/SafeDI.build") else [f"{path}/SafeDI.o"]
        if macros is None or not os.path.exists(f"{self.library}/SafeDI.swiftmodule"):
            raise SystemExit(f"No SafeDI library and macros in {path}: build with `swift build --traits sourceBuild` first.")
        self.compiler = [os.environ.get("SWIFTC", "swiftc"), "-suppress-warnings", "-I", self.library, "-I", directory, "-module-cache-path", directory, "-load-plugin-executable", f"{macros}#SafeDIMacros"]
        subprocess.run(
            [*self.compiler, "-swift-version", "5", "-O", "-module-name", "SharedObjectWalk", *self.module_arguments(f"{directory}/SharedObjectWalk"), WALK],
            check=True,
        )
        self.objects = [f"{directory}/SharedObjectWalk.o", *objects]

    @staticmethod
    def module_arguments(path):
        return ["-parse-as-library", "-emit-module", "-emit-module-path", f"{path}.swiftmodule", "-emit-object", "-whole-module-optimization", "-o", f"{path}.o"]

    @staticmethod
    def first_error(output):
        return next((line.split("error: ", 1)[1] for line in output.split("\n") if "error: " in line), output[-200:]).strip()[:200]

    def judge(self, text):
        # What follows such a line in a stored app is a program of its own, not a module.
        text = re.split(r"^// (?:main(?:\.swift)?|PROBE)[ \t]*$", text, flags=re.MULTILINE)[0].rstrip("\n") + "\n"
        first = MODULE_LINE.search(text)
        text = text[first.start():] if first else f"// module: App package: shop\n{text}"
        text = re.sub(r"^import SafeDI\n", "", text, flags=re.MULTILINE)
        declarations = Declarations(text)
        if not declarations.roots:
            return "ask", "no root"
        elif declarations.ambiguous:
            return "ask", "two types of one name: " + ", ".join(sorted(declarations.ambiguous))
        modules = re.split(r"^(?=// module: )", text, flags=re.MULTILINE)[1:]
        counted = []
        if self.options.threads:
            def counts(found):
                return found[3] == "class" and found[4] not in declarations.sendable and "public" in found[2] and not found[5]

            candidates = [found[4] for found in DECLARATION.finditer(text) if counts(found)]
            counted = [name for name in candidates if not declarations.types[name]["parents"] & set(candidates)]
            modules = [DECLARATION.sub(lambda found: found[0] + ("\n\tpublic var raceTally = 0\n" if counts(found) and found[4] in counted else ""), module) for module in modules]
        with tempfile.TemporaryDirectory(dir=self.directory) as folder:
            return self.build_and_walk(text, modules, declarations, counted, folder)

    def build_and_walk(self, text, modules, declarations, counted, folder):
        names = []
        compiler = [*self.compiler, "-I", folder]
        for module in modules:
            name, package = MODULE_LINE.match(module).groups(default="shop")
            path = f"{folder}/{name}"
            imports = [other for other in names if not re.search(rf"^(@\w+ )?(public |internal )?import {other}$", module, re.MULTILINE)]
            with open(f"{path}.swift", "w") as file:
                file.write("import SafeDI\n" + "".join(f"import {other}\n" for other in imports) + module)
            with open(f"{path}.csv", "w") as file:
                file.write(f"{path}.swift")
            generate = [self.tool, "generate", f"{path}.csv", "--combined-output", f"{path}.generated.swift", "--module-info-output", f"{path}.safedi", "--module-name", name, "--package-name", package]
            # A stored app can name the modules that a module sees, and those only beneath them; else it sees them all.
            seen = re.findall(r"^// sees: (\w+)$", module, re.MULTILINE) or names
            beneath = re.findall(r"^// beneath: (\w+)$", module, re.MULTILINE)
            for option, others in (("--dependent-module-info-file-path", seen), ("--transitive-module-info-file-path", beneath)):
                if others:
                    with open(f"{path}{option}.csv", "w") as file:
                        file.write(",".join(f"{folder}/{other}.safedi" for other in others))
                    generate += [option, f"{path}{option}.csv"]
            try:
                generated = subprocess.run(generate, capture_output=True, text=True, timeout=60)
            except subprocess.TimeoutExpired:
                return "ask", "SafeDI took over 60 s"
            if generated.returncode != 0:
                return "ask", "SafeDI refuses it: " + self.first_error(generated.stderr)
            compiled = subprocess.run(
                [*compiler, "-swift-version", self.options.swift_version, "-module-name", name, "-package-name", package, *self.module_arguments(path), f"{path}.swift", f"{path}.generated.swift"],
                capture_output=True,
                text=True,
            )
            if compiled.returncode != 0:
                return "ask", f"{name} doesn’t compile: {self.first_error(compiled.stderr)}"
            names.append(name)
        with open(f"{folder}/main.swift", "w") as file:
            file.write(self.main(text, names, declarations, counted))
        objects = [f"{folder}/{name}.o" for name in names]
        compiled = subprocess.run(
            [*compiler, "-swift-version", "5", "-module-name", "Runner", "-package-name", MODULE_LINE.match(modules[-1])[2] or "shop", "-o", f"{folder}/run", f"{folder}/main.swift", *objects, *self.objects],
            capture_output=True,
            text=True,
        )
        if compiled.returncode != 0:
            return "ask", f"the walk doesn’t compile: {self.first_error(compiled.stderr)}"
        try:
            walk = subprocess.run([f"{folder}/run"], capture_output=True, text=True, timeout=60, env={**os.environ, "SWIFT_BACKTRACE": "enable=no"})
        except subprocess.TimeoutExpired:
            return "ask", "the walk took over 60 s"
        lines = [line.split("\t") for line in walk.stdout.split("\n")]
        answer = next((line[1:] for line in lines if line[0] == "ANSWER"), None)
        if answer is None:
            return "ask", f"the app ended with {walk.returncode}: {walk.stderr[-150:]}"
        elif self.options.threads and answer[0] == "race":
            answer[1] += "; on two threads: " + next((line[1] for line in lines if line[0] == "THREADS"), f"the app crashed ({walk.returncode})")
        return tuple(answer)

    def main(self, text, names, declarations, counted):
        """The program that starts the app and hands its roots to the walk."""
        others = sorted(set(declarations.isolated.values()) - {"MainActor"})
        # The main actor is where the app's own code runs, so it is the place outside every actor.
        places = ", ".join(f'"{name}": {0 if actor == "MainActor" else -10 - others.index(actor)}' for name, actor in sorted(declarations.isolated.items()))
        imports = "".join(f"import {name}\n" for name in ["SafeDI", "SharedObjectWalk", *names])
        conformances = "".join(f"extension {name}: Counted {{}}\n" for name in counted)
        return f"""{imports}{conformances}
forwardedValues = [
{forwarded_values(text, declarations.types)}
]
sendableTypes = [{swift_strings(declarations.sendable)}]
copiedTypes = [{swift_strings(declarations.copied)}]
globalActorPlaces = [{places or ":"}]
usesThreads = {str(self.options.threads).lower()}
usesThreadsInTurn = {str(self.options.in_turn).lower()}
makeRoots = {{ [{", ".join(f"{root}()" for root in declarations.roots)}] }}
MainActor.assumeIsolated {{ walk() }}
"""

    def answers(self, apps):
        def answer(app):
            try:
                return [re.sub(r"[\t\n]", " ", part) for part in (app[0], *self.judge(app[1]))]
            except Exception as error:  # One app that the script can't read must not end a run over thousands.
                return [app[0], "ask", f"the script failed: {error!r}"[:150]]

        with ThreadPoolExecutor(self.options.jobs) as pool:
            yield from pool.map(answer, apps)


def read_apps(path):
    if path.endswith(".jsonl"):
        with open(path) as file:
            return [(app["app"], app["text"]) for app in map(json.loads, file)]
    files = sorted(os.path.join(path, name) for name in os.listdir(path) if name.endswith(".swift")) if os.path.isdir(path) else [path]
    apps = []
    for name in files:
        with open(name) as file:
            apps.append((os.path.basename(name)[:-len(".swift")], file.read()))
    return apps


def main():
    parser = argparse.ArgumentParser(usage=__doc__)
    parser.add_argument("--known-answers", action="store_true")
    parser.add_argument("--threads", action="store_true")
    parser.add_argument("--in-turn", action="store_true")
    parser.add_argument("--jobs", type=int, default=os.cpu_count())
    parser.add_argument("--swift-version", default="5")
    parser.add_argument("tool")
    parser.add_argument("bin_path")
    parser.add_argument("apps", nargs="?")
    parser.add_argument("output", nargs="?")
    options = parser.parse_args()
    if options.known_answers == bool(options.output):
        parser.error("name APPS and OUTPUT, or pass --known-answers")
    with tempfile.TemporaryDirectory() as directory:
        check = Check(options, directory)
        if options.known_answers:
            apps = read_apps(KNOWN)
            wrong = 0
            for (name, answer, why), (_, text) in zip(check.answers(apps), apps):
                known = re.match(r"// answer: (\S+)", text)[1]
                if answer != known:
                    wrong += 1
                    print(f"{name}: known as {known}, answered {answer}: {why}")
            print(f"{len(apps) - wrong} of {len(apps)} known answers hold.")
            sys.exit(1 if wrong else 0)
        else:
            with open(options.output, "w") as output:
                for answer in check.answers(read_apps(options.apps)):
                    output.write("\t".join(answer) + "\n")
                    output.flush()


if __name__ == "__main__":
    main()
