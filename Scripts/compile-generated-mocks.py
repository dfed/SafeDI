#!/usr/bin/env python3
"""Usage: compile-generated-mocks.py [--shapes NAME,…] [--jobs N] [--summary FILE] TOOL BIN_PATH DIRECTORY
       compile-generated-mocks.py --list
       compile-generated-mocks.py --self-test DIRECTORY

Generates the code of fixed dependency graphs with TOOL (a `SafeDITool`), mocks included, and compiles every module of
each with `swiftc`, as an app's debug build does. Exits 1 when a module of a graph does not generate or does not
compile, and prints the compiler's first errors. It is "Compile Generated Mocks on Linux": a change to the generator
that makes it write code the compiler refuses, in a shape an app has, fails here in minutes, where the tests compare
text and the graph fuzzer draws small graphs.

BIN_PATH is what `swift build --traits sourceBuild --show-bin-path` prints after a build of the `SafeDI` library and
its macros: the graphs' modules import `SafeDI` and expand its macros.

The graphs:
  lifelike-5, lifelike-back-edges-5, M80x80-calling-mocks
      Scripts/generate-time-check.py's lifelike chain at five features, the same with screens that open screens above
      them, and its calling-mocks shape: the shapes that check times, built here by the same functions, so the graph
      that is timed is the graph that is compiled.
  app-150-mocked-features
      That script's app shape (150 features over 1,500 leaf screens, each leaf opened by three features) with every
      feature a mock root and its properties private: 150 mock roots over one shared tree.
  a file under Scripts/compile-generated-mocks/
      One graph a release candidate's generated code did not compile for, kept as its source. A file holds one module
      (named `App`), or several, each started by a line `// module: NAME`, or `// module: NAME package: PACKAGE` for
      a module in a package of its own (the others share one); a module depends on the file's modules it imports. Add a file to add a graph: a graph found by a build that failed belongs here once it is reduced.

Each module is generated alone, reading the `.safedi` files of the modules it depends on, as the Bazel rule and the
Tuist plugin run the tool, with DEBUG set; then compiled with `-swift-version 6 -Onone -DDEBUG -enable-testing`, whole
module, against the modules before it, and with `-warnings-as-errors`: a project that treats warnings as errors does
not build generated code that warns, so a warning in it (an unused local, an `await` that awaits nothing) fails here
as an error does. Graphs run `--jobs` at a time (default one a core)."""
import importlib.util
import os
import re
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
FIXTURES = os.path.join(HERE, "compile-generated-mocks")
MODULE_LINE = re.compile(r"^// module: (\w+)(?: package: (\w+))?", re.MULTILINE)
IMPORT_LINE = re.compile(r"^(?:@testable )?import (\w+)", re.MULTILINE)
ERROR_LINE = re.compile(r"^(?:\S*/)?([^/\s]+:\d+:\d+: error: .*)$", re.MULTILINE)
COMPILER_ARGUMENTS = ["-swift-version", "6", "-Onone", "-DDEBUG", "-enable-testing", "-whole-module-optimization", "-parse-as-library", "-warnings-as-errors"]


def load_shapes():
    """Scripts/generate-time-check.py as a module: its shapes, and the `generate` that runs the tool per module."""
    specification = importlib.util.spec_from_file_location("generate_time_check", os.path.join(HERE, "generate-time-check.py"))
    module = importlib.util.module_from_spec(specification)
    specification.loader.exec_module(module)
    return module


def app_with_mocked_features(shapes, features, leaves):
    """The app shape with every feature a mock root, and its properties private as an app writes them."""
    (name, dependencies, source), = shapes.shape_app(features=features, leaves=leaves, reach=3, fan=2, values=3, root_values=60)
    source = re.sub(r"@Instantiable\n(public final class F\d+:)", r"@Instantiable(generateMock: true)\n\1", source)
    return [(name, dependencies, source.replace(" public let ", " private let "))]


def modules_of_file(text):
    """A fixture's modules as (name, the file's modules it imports, source), each after the modules it depends on."""
    starts = list(MODULE_LINE.finditer(text))
    if starts:
        sources = {found.group(1): text[found.start():(starts[index + 1].start() if index + 1 < len(starts) else len(text))] for index, found in enumerate(starts)}
    else:
        sources = {"App": text}
    dependencies = {name: sorted(set(IMPORT_LINE.findall(source)) & set(sources) - {name}) for name, source in sources.items()}
    ordered = []
    while len(ordered) < len(sources):
        ready = [name for name in sources if name not in ordered and all(dependency in ordered for dependency in dependencies[name])]
        if not ready:
            raise ValueError(f"modules {sorted(set(sources) - set(ordered))} import each other in a ring")
        ordered += ready
    return [(name, dependencies[name], sources[name]) for name in ordered]


def packages_of_file(text):
    """The package of each module of a fixture whose line names one (`// module: NAME package: PACKAGE`): two modules
    in two packages see only each other's public declarations, which changes what a mock may call."""
    return {found.group(1): found.group(2) for found in MODULE_LINE.finditer(text) if found.group(2)}


def graphs(shapes, fixtures=FIXTURES):
    """Every graph by name: a function that returns its modules."""
    found = {
        "lifelike-5": lambda: shapes.shape_lifelike_chain(5),
        "lifelike-back-edges-5": lambda: shapes.shape_lifelike_chain(5, back_edges=True),
        "M80x80-calling-mocks": shapes.SHAPES["M80x80-calling-mocks"],
        "app-150-mocked-features": lambda: app_with_mocked_features(shapes, 150, 1500),
    }
    for file in sorted(os.listdir(fixtures)) if os.path.isdir(fixtures) else []:
        if file.endswith(".swift"):
            def read(path=os.path.join(fixtures, file)):
                with open(path) as handle:
                    return modules_of_file(handle.read())

            def packages(path=os.path.join(fixtures, file)):
                with open(path) as handle:
                    return packages_of_file(handle.read())
            read.packages = packages
            found[file[:-len(".swift")]] = read
    return found


def build_products(bin_path):
    """(the macros' executable, the directory that holds SafeDI's module), found as Scripts/multi-module-repro.sh does:
    SwiftPM's native build names the executable `SafeDIMacros-tool`, Swift Build names it `SafeDIMacros`."""
    macros = next((path for path in (f"{bin_path}/SafeDIMacros-tool", f"{bin_path}/SafeDIMacros-tool.exe", f"{bin_path}/SafeDIMacros") if os.path.isfile(path)), None)
    if not macros:
        raise ValueError(f"no SafeDIMacros executable in {bin_path}: build with `swift build --traits sourceBuild` first")
    modules = f"{bin_path}/Modules" if os.path.exists(f"{bin_path}/Modules/SafeDI.swiftmodule") else bin_path
    if not os.path.exists(f"{modules}/SafeDI.swiftmodule"):
        raise ValueError(f"no SafeDI.swiftmodule in {bin_path}: build with `swift build --traits sourceBuild` first")
    return macros, modules


def compile_graph(shapes, name, modules, tool, compiler, directory, packages={}):
    """Generates and compiles one graph; returns (the failures, generate seconds, compile seconds, modules)."""
    sources, output = f"{directory}/{name}/sources", f"{directory}/{name}/output"
    for module, _, source in modules:
        shapes.write(f"{sources}/{module}/Types.swift", source)
    started = time.monotonic()
    try:
        shapes.generate(tool, modules, sources, output, packages=packages)
    except shapes.Failure as failure:
        return [f"{name}: does not generate: {str(failure).strip()[:600]}"], time.monotonic() - started, 0.0, len(modules)
    generated = time.monotonic()
    failures = []
    refused = set()
    for module, dependencies, _ in modules:
        if refused & set(dependencies):
            # A module above one the compiler refused has no module to import: its errors would only repeat the first.
            refused.add(module)
            continue
        result = subprocess.run(compiler + ["-module-name", module, "-package-name", packages.get(module, "GenerateTimeCheck"), "-emit-module", "-emit-module-path", f"{output}/{module}.swiftmodule",
                                            "-c", "-o", f"{output}/{module}.o", "-I", output, f"{sources}/{module}/Types.swift", f"{output}/{module}.generated.swift"],
                                capture_output=True, text=True, errors="replace")
        if result.returncode != 0:
            refused.add(module)
            text = result.stderr + result.stdout
            errors = ERROR_LINE.findall(text) or [line for line in text.splitlines() if "error" in line] or [text.strip()[-300:]]
            failures.append(f"{name}: module {module} does not compile ({len(errors)} error line(s)): " + "; ".join(error[:300] for error in errors[:3]))
    return failures, generated - started, time.monotonic() - generated, len(modules)


def run(shapes, selected, tool, compiler, directory, jobs, summary):
    def one(name):
        try:
            return compile_graph(shapes, name, selected[name](), tool, compiler, directory, getattr(selected[name], "packages", dict)())
        except (OSError, ValueError) as error:
            return [f"{name}: {error}"], 0.0, 0.0, 0
    started = time.monotonic()
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        results = dict(zip(selected, pool.map(one, selected)))
    failures = [failure for found, _, _, _ in results.values() for failure in found]
    lines = [f"**Generated code of {len(selected)} graph(s) compiled, mocks included: {len(failures)} failure(s), in {time.monotonic() - started:.0f} s with {jobs} at a time.**", ""]
    lines += [f"- {failure}" for failure in failures] + ([""] if failures else [])
    lines += ["| Graph | Modules | Generate | Compile | Verdict |", "|---|---|---|---|---|"]
    lines += [f"| {name} | {count} | {generate_seconds:.1f} s | {compile_seconds:.1f} s | {'**fails**' if found else 'compiles'} |" for name, (found, generate_seconds, compile_seconds, count) in results.items()]
    text = "\n".join(lines) + "\n"
    print(text)
    if summary:
        with open(summary, "a") as handle:
            handle.write(text)
    if os.environ.get("GITHUB_ACTIONS") == "true":
        for failure in failures:
            print(f"::error::{failure.splitlines()[0][:900]}")
    return 1 if failures else 0


# A stand-in for the tool: writes each module's generated file and `.safedi`, and refuses a module that says so.
STAND_IN_TOOL = """#!/usr/bin/env python3
import sys
arguments = sys.argv[1:]
source = open(open(arguments[1]).read().strip()).read()
if "REFUSE-TO-GENERATE" in source:
    sys.exit("stand-in tool: refused")
open(arguments[arguments.index("--combined-output") + 1], "w").write("// generated\\n" + ("BROKEN\\n" if "GENERATE-BROKEN" in source else ""))
open(arguments[arguments.index("--module-info-output") + 1], "w").write("info")
"""
# A stand-in for swiftc: writes the module, and refuses a generated file that holds BROKEN as the compiler words it,
# and any call that does not ask for warnings as errors.
STAND_IN_COMPILER = """#!/usr/bin/env python3
import sys
arguments = sys.argv[1:]
generated = arguments[-1]
if "-warnings-as-errors" not in arguments:
    sys.exit(generated + ":1:1: error: the compiler was not asked to treat warnings as errors")
if "BROKEN" in open(generated).read():
    sys.exit(generated + ":2:1: error: cannot find 'BROKEN' in scope")
for imported in __import__("re").findall(r"^import (\\w+)", open(arguments[-2]).read(), __import__("re").M):
    if imported != "SafeDI":
        open(arguments[arguments.index("-I") + 1] + "/" + imported + ".swiftmodule")
open(arguments[arguments.index("-emit-module-path") + 1], "w").write("module")
"""


def self_test(directory):
    shapes = load_shapes()
    failures = []
    tool, compiler = f"{directory}/tools/tool", f"{directory}/tools/compiler"
    for path, text in ((tool, STAND_IN_TOOL), (compiler, STAND_IN_COMPILER)):
        shapes.write(path, text)
        os.chmod(path, 0o755)
    two = "// module: Lib\nimport SafeDI\npublic struct A {}\n// module: App\nimport SafeDI\nimport Lib\nstruct B {}\n"
    if [(name, dependencies) for name, dependencies, _ in modules_of_file(two.replace("// module: Lib", "// module: Zed").replace("import Lib", "import Zed"))] != [("Zed", []), ("App", ["Zed"])]:
        failures.append("a file's modules are not ordered by what they import")
    if [(name, dependencies) for name, dependencies, _ in modules_of_file("import SafeDI\nstruct A {}\n")] != [("App", [])]:
        failures.append("a file with no module line is not one module named App")
    if packages_of_file(two.replace("// module: Lib", "// module: Lib package: libpkg")) != {"Lib": "libpkg"} or packages_of_file(two):
        failures.append("a module line's package is not read")
    try:
        modules_of_file("// module: A\nimport B\n// module: B\nimport A\n")
        failures.append("two modules that import each other were ordered")
    except ValueError:
        pass
    cases = {
        "compiles": (two, 0, "| compiles | 2 |"),
        "does-not-generate": (two.replace("struct B", "// REFUSE-TO-GENERATE\nstruct B"), 1, "does-not-generate: does not generate"),
        "does-not-compile": (two.replace("struct B", "// GENERATE-BROKEN\nstruct B"), 1, "module App does not compile (1 error line(s)): App.generated.swift:2:1: error: cannot find 'BROKEN' in scope"),
        # The module above a refused one is not compiled, so one defect is one failure.
        "first-module-does-not-compile": (two.replace("struct A", "// GENERATE-BROKEN\npublic struct A"), 1, "module Lib does not compile"),
    }
    for name, (text, expected, line) in cases.items():
        shapes.write(f"{directory}/{name}.md", "")
        status = run(shapes, {name: lambda text=text: modules_of_file(text)}, tool, [compiler] + COMPILER_ARGUMENTS, f"{directory}/runs", 2, f"{directory}/{name}.md")
        with open(f"{directory}/{name}.md") as handle:
            written = handle.read()
        if status != expected or line not in written or written.count("does not compile") > 1:
            failures.append(f"{name}: expected exit {expected} and {line!r}, got exit {status} and {written!r}")
    found = graphs(shapes)
    for name in ("lifelike-5", "lifelike-back-edges-5", "M80x80-calling-mocks", "app-150-mocked-features"):
        if name not in found:
            failures.append(f"graph {name} is not listed")
    mocked = app_with_mocked_features(shapes, 5, 10)[0][2]
    if mocked.count("@Instantiable(generateMock: true)") != 5 or " public let " in mocked or " private let " not in mocked:
        failures.append("the app shape's features are not each a mock root with private properties")
    for name, read in found.items():
        try:
            modules = read()
            if not modules or any("import SafeDI" not in source for _, _, source in modules):
                failures.append(f"graph {name} has a module that does not import SafeDI")
        except (OSError, ValueError) as error:
            failures.append(f"graph {name}: {error}")
    for failure in failures:
        print(f"- {failure}")
    print("self-test " + ("failed" if failures else "passed"))
    return 1 if failures else 0


def main(arguments):
    options = {"--shapes": None, "--jobs": str(os.cpu_count() or 1), "--summary": None}
    positional = []
    self_testing = listing = False
    while arguments:
        argument = arguments.pop(0)
        if argument == "--self-test":
            self_testing = True
        elif argument == "--list":
            listing = True
        elif argument in options and arguments:
            options[argument] = arguments.pop(0)
        else:
            positional.append(argument)
    if listing and not positional:
        print("\n".join(graphs(load_shapes())))
        return 0
    if len(positional) != (1 if self_testing else 3) or any(argument.startswith("--") for argument in positional) or not options["--jobs"].isdigit() or int(options["--jobs"]) < 1:
        print(__doc__.split("\n\n")[0], file=sys.stderr)
        return 2
    directory = os.path.abspath(positional[-1])
    if self_testing:
        return self_test(directory)
    shapes = load_shapes()
    every = graphs(shapes)
    names = options["--shapes"].split(",") if options["--shapes"] else list(every)
    unknown = [name for name in names if name not in every]
    if unknown:
        print(f"unknown graph(s): {', '.join(unknown)}; the graphs are {', '.join(every)}", file=sys.stderr)
        return 2
    try:
        macros, modules = build_products(os.path.abspath(positional[1]))
    except ValueError as error:
        print(f"compile-generated-mocks.py: {error}", file=sys.stderr)
        return 2
    swiftc = ["xcrun", "swiftc"] if sys.platform == "darwin" else ["swiftc"]
    compiler = swiftc + COMPILER_ARGUMENTS + ["-I", modules, "-load-plugin-executable", f"{macros}#SafeDIMacros"]
    return run(shapes, {name: every[name] for name in names}, os.path.abspath(positional[0]), compiler, directory, int(options["--jobs"]), options["--summary"])


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
