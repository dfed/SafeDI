#!/usr/bin/env python3
"""Usage: mock-speed-check.py [--rounds N] [--memory-rounds N] [--shapes NAME,…] [--cpu-limit R] [--wall-limit R]
                             [--memory-limit R] [--size-limit R] [--compile SWIFTC]
                             [--compile-rounds N] [--compile-limit R] [--instructions] [--json FILE] BASE_TOOL HEAD_TOOL DIRECTORY
       mock-speed-check.py --write-shape NAME DIRECTORY

Says whether HEAD_TOOL generates the mocks of ordinary apps no slower, and in no more memory, than BASE_TOOL, the
`SafeDITool` of the newest release, and whether what it generates is no larger and compiles as fast. The last line is one of

  ANSWER: YES        every shape is within its limits: exit 0
  ANSWER: NO         something is slower, or needs more memory, or is larger, than its limit: exit 1
  ANSWER: UNDECIDED  the machine was too noisy to say, BASE_TOOL did not come out equal to itself, or the options left a
                     measurement out: exit 2

A tool that fails on a shape, or that cannot be run, exits 3.

How it measures. A round runs three tools once each: BASE_TOOL, BASE_TOOL again (`same`), and HEAD_TOOL, in an order
that rotates from round to round, so a slow stretch of the machine falls on all three. Each round gives one ratio
head / base and one ratio same / base. What is judged is the median ratio, with the range that holds the true median
about 98% of the time (read from the sorted ratios themselves, with no assumption about how the noise is shaped):

  slower     the whole range is over the limit, and over the whole range of same / base: noise does not explain it
  no slower  the whole range is at or under the limit, and so is same / base in both directions; or the whole range is
             under the whole range of same / base, so that HEAD_TOOL is faster than noise explains
  undecided  anything else: run again with more `--rounds`, on a quieter machine

So a machine on which BASE_TOOL does not come out equal to itself can still show a large difference, but not equality.

CPU time decides, and wall time is printed and judged with a wider limit, since other work on the machine moves it more.
Peak memory is measured in rounds of its own with one allocator arena (`MALLOC_ARENA_MAX=1`): with glibc's default
arenas it moves about 5% between runs of one tool. On Linux it is the peak of the memory the tool allocates (`RssAnon`,
read every half millisecond), not the maximum resident set size: that one also holds however much of the 97 MB binary
the page cache maps, 45 MB of the 60 MB of a small app, and once read 17% more for one of two tools that allocate the
same. On macOS it is the maximum resident set size.

With `--instructions` it also counts, under valgrind (Linux), the instructions each tool executes (callgrind) and the
most its heap holds at once (massif). One tool's counts on one graph are the same on every run to within a thousandth or
two, whatever else the machine does, so these are the measures to read in a cloud container, also beside a build
(`--rounds 0 --memory-rounds 0` runs them alone). They are judged by the CPU and the memory limit, from one run of each
of the three. They answer for a time or a peak that is undecided, and only then: they never overrule a "slower".

Build both tools alike. The compiler moves the CPU time of one source by a tenth or more, so the script prints the
compiler each Linux binary names and gives no YES or NO when they differ (`--allow-other-compiler` overrules it). How
the static libraries are linked is part of that: it moved the resident set by 7 MB for one source. Use release
builds: `swift build -c release --product SafeDITool --static-swift-stdlib`, stripped, as publish.yml does.
Run nothing beside it, no build above all.

The shapes (invented names; every screen, and every second view model, has a mock):
  ordinary-50, -100, -200, -400  That many screens in features of ten. A feature's entry screen opens three screens,
                 and each of those two more, through `Instantiator`s; each screen forwards `id` and builds its view
                 model, which builds its repository and formatter. Services, a catalog of twelve types without mocks
                 and an avatar are shared by the features. Every third view model and the shared player take
                 initializer defaults, so mocks can configure them. A mock's tree is the same size in every shape, so work per
                 mock should be level from one size to the next. There is no app root, so nothing but mocks is generated and
                 a change of production code neither hides nor causes a difference here. The same files as
                 `SafeDIToolOrdinaryMockWorkTests` counts the work of.
  loop-100       ordinary-100 where one feature's last screen opens its entry screen again: one small loop.
  layered-200    Two hundred screens in five layers of forty, each opening two or three screens of the next layer drawn
                 from a fixed seed, and an app root: how one ordinary app was first measured slower than 2.4.6.

The generated code itself is judged on the repository's lifelike app (`Scripts/lifeapp/lifeapp.py`, ten modules), since
its size and compile time are what an adopter pays on every build. Each module's generated size is printed, base beside
head, and a module more than 10% larger (`--size-limit`) is over the limit. F2 to F6 hold nothing but mocks; F0 and F1
also hold a seam, and App the root, so there other parts of the generator count too. With `--compile SWIFTC`, a Swift
6.2 compiler since 2.x is built with that, each module is also compiled (debug, whole module) in the same three
alternating arms, and the CPU time of each module that takes at least half a second, and of their sum, is judged by
`--compile-limit`. The types are compiled as they read after SafeDI's macros have run, with this checkout's
`Sources/SafeDI`, so the macros' own time, equal for both tools, is not in it. `--shapes none` runs this part alone. It
takes about 25 minutes and needs a quiet machine: in a cloud container the ranges come out 5 to 20% wide. On macOS, set
`SDKROOT` to what `xcrun --show-sdk-path` prints and pass what `xcrun -f swiftc` prints.

DIRECTORY, which must not exist, receives the sources and outputs. Keep it out of the system temporary directory.
"""

import argparse
import concurrent.futures
import json
import math
import os
import random
import re
import statistics
import subprocess
import sys
import time

SCRIPTS = os.path.dirname(os.path.abspath(__file__))


# MARK: Shapes


class Declaration:
    def __init__(self, name, properties, mock=False, defaults=(), root=False):
        self.name = name
        self.properties = properties
        self.mock = mock
        self.defaults = defaults
        self.root = root

    def source(self):
        arguments = [argument for argument, holds in (("isRoot: true", self.root), ("generateMock: true", self.mock)) if holds]
        parameters = [f"{label}: {type_}" for _, label, type_ in self.properties]
        parameters += [f"{label}: {type_} = {value}" for label, type_, value in self.defaults]
        lines = [f"@Instantiable({', '.join(arguments)})" if arguments else "@Instantiable"]
        lines += [f"public final class {self.name}: Instantiable {{", f"\tpublic init({', '.join(parameters)}) {{"]
        lines += [f"\t\tself.{label} = {label}" for _, label, _ in self.properties]
        lines += [f"\t\tself.{label} = {label}" for label, _, _ in self.defaults]
        lines += ["\t}", ""]
        lines += [f"\t{macro} public let {label}: {type_}" for macro, label, type_ in self.properties]
        lines += [f"\tpublic let {label}: {type_}" for label, type_, _ in self.defaults]
        return "\n".join(lines + ["}", ""])


def instantiated(label, type_):
    return ("@Instantiated", label, type_)


def received(label, type_):
    return ("@Received", label, type_)


def opened(screen):
    return instantiated(f"screen{screen:03}Builder", f"Instantiator<Screen{screen:03}>")


def shared_types():
    """What every feature shares: three services, the avatar, the player with a configuration, and a catalog of twelve
    types that have no mock of their own."""
    types = [Declaration(service, []) for service in ("Network", "Database", "ImageCache")]
    types.append(Declaration("ImageLoader", [received("imageCache", "ImageCache")]))
    types.append(Declaration("Avatar", [instantiated("imageLoader", "ImageLoader")]))
    types.append(Declaration("Player", [received("network", "Network")], mock=True, defaults=[("volume", "Double", "0.5"), ("isMuted", "Bool", "false")]))
    services = [("network", "Network"), ("database", "Database"), ("imageCache", "ImageCache")]
    for index in range(12):
        children = [child for child in (3 * index + 1, 3 * index + 2, 3 * index + 3) if child < 12]
        properties = [instantiated(f"catalog{child}", f"Catalog{child}") for child in children]
        properties.append(received(*services[index % 3]))
        types.append(Declaration(f"Catalog{index}", properties))
    return types


def screen_types(screen, children):
    """A screen, its view model, and what the view model builds."""
    # A feature is like every other: what a screen holds follows from its position among its feature's ten.
    position = screen % 10
    view_model = [received("id", "Int"), instantiated("repository", f"Repository{screen:03}"), instantiated("formatter", f"Formatter{screen:03}")]
    if position % 5 == 0:
        view_model.append(instantiated("catalog0", "Catalog0"))
    properties = [("@Forwarded", "id", "Int"), instantiated("viewModel", f"ViewModel{screen:03}")]
    if position % 3 == 0:
        properties.append(instantiated("avatar", "Avatar"))
    if position % 4 == 0:
        properties.append(instantiated("player", "Player"))
    return [
        Declaration(f"Repository{screen:03}", [received("database", "Database"), received("network", "Network")]),
        Declaration(f"Formatter{screen:03}", []),
        Declaration(f"ViewModel{screen:03}", view_model, mock=position % 2 == 0, defaults=[("title", "String", '"Untitled"'), ("pageSize", "Int", "20")] if position % 3 == 0 else []),
        Declaration(f"Screen{screen:03}", properties + [opened(child) for child in children], mock=True),
    ]


def root_type(screens):
    return Declaration("Root", [instantiated("network", "Network"), instantiated("database", "Database"), instantiated("imageCache", "ImageCache")] + [opened(screen) for screen in screens], root=True)


def shape_ordinary(screens, loop=False):
    files = {"Shared": shared_types()}
    for entry in range(0, screens, 10):
        opens = {0: [1, 2, 3], 1: [4, 5], 2: [6, 7], 3: [8, 9]}
        if loop and entry == 0:
            opens[9] = [0]
        for position in range(10):
            files[f"Screen{entry + position:03}"] = screen_types(entry + position, [entry + child for child in opens.get(position, [])])
    return files


def shape_layered(screens, layers):
    draw = random.Random(7)
    width = screens // layers
    files = {"Shared": shared_types(), "Root": [root_type(range(width))]}
    for screen in range(screens):
        following = range((screen // width + 1) * width, min((screen // width + 2) * width, screens))
        children = sorted(draw.sample(following, draw.choice((2, 3)))) if following else []
        files[f"Screen{screen:03}"] = screen_types(screen, children)
    return files


# `--write-shape` also takes `ordinary-N` and `loop-N` for any number of screens N that is a multiple of ten.
SHAPES = {
    "ordinary-50": lambda: shape_ordinary(50),
    "ordinary-100": lambda: shape_ordinary(100),
    "ordinary-200": lambda: shape_ordinary(200),
    "ordinary-400": lambda: shape_ordinary(400),
    "loop-100": lambda: shape_ordinary(100, loop=True),
    "layered-200": lambda: shape_layered(200, 5),
}


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as handle:
        handle.write(text)


def write_shape(name, directory):
    """Writes the shape's files; returns how many mocks it has."""
    kind, screens = name.split("-")
    files = SHAPES[name]() if name in SHAPES else shape_ordinary(int(screens), loop=kind == "loop")
    for file, types in files.items():
        write(f"{directory}/Sources/{file}.swift", "import SafeDI\n\n" + "\n".join(type_.source() for type_ in types))
    write(f"{directory}/Sources.csv", ",".join(f"{directory}/Sources/{file}.swift" for file in files))
    return sum(type_.mock for types in files.values() for type_ in types)


# MARK: Measuring


class Failure(Exception):
    pass


def allocated_peak(process):
    """Waits for `process`; returns (its exit status, its usage, the most anonymous memory it was seen to hold)."""
    peak = 0
    with open(f"/proc/{process.pid}/status") as handle:
        while True:
            finished, status, usage = os.wait4(process.pid, os.WNOHANG)
            if finished:
                return status, usage, peak
            try:
                handle.seek(0)
                if found := re.search(r"RssAnon:\s+(\d+) kB", handle.read()):
                    peak = max(peak, int(found[1]) * 1024)
            except ProcessLookupError:
                pass  # It ended since the wait above, which the next one sees.
            time.sleep(0.0005)


def run(command, log, environment, reads_memory=False):
    """(wall seconds, CPU seconds, peak bytes) of one run of `command`; the peak is None unless `reads_memory`."""
    peak = None
    with open(log, "wb") as handle:
        started = time.perf_counter()
        process = subprocess.Popen(command, stdout=handle, stderr=subprocess.STDOUT, env=environment)
        if reads_memory and sys.platform == "linux":
            status, usage, peak = allocated_peak(process)
        else:
            _, status, usage = os.wait4(process.pid, 0)
            if reads_memory:
                peak = usage.ru_maxrss
        wall = time.perf_counter() - started
        process.returncode = os.waitstatus_to_exitcode(status)
    if process.returncode != 0:
        with open(log, errors="replace") as handle:
            raise Failure(f"{' '.join(command[:2])} … exited {process.returncode}: {handle.read().strip()[-800:]}")
    return wall, usage.ru_utime + usage.ru_stime, peak


def count_instructions(command, output, environment):
    run(["valgrind", "--tool=callgrind", f"--callgrind-out-file={output}"] + command, f"{output}.log", environment)
    with open(output) as handle:
        for line in handle:
            if line.startswith(("summary:", "totals:")):
                return int(line.split()[1])
    raise Failure(f"callgrind wrote no total to {output}")


def heap_peak(command, output, environment):
    run(["valgrind", "--tool=massif", f"--massif-out-file={output}"] + command, f"{output}.log", dict(environment, MALLOC_ARENA_MAX="1"))
    with open(output) as handle:
        return max(int(line.split("=")[1]) for line in handle if line.startswith("mem_heap_B="))


def compare_counts(name, tools, shape, arguments, environment, findings, rows):
    kinds = {"instructions": (count_instructions, arguments.cpu_limit, "M"), "heap": (heap_peak, arguments.memory_limit, "MB")}
    # Side by side, since what else runs does not change a count. Each writes its own output, which nothing reads.
    with concurrent.futures.ThreadPoolExecutor(max_workers=os.cpu_count()) as pool:
        counted = {(kind, key): pool.submit(count, generate_command(tools[key], shape, f"{shape}/{kind}-{key}.swift"), f"{shape}/{kind}-{key}.valgrind", environment)
                   for kind, (count, _, _) in kinds.items() for key in tools}
        counts = {key: count.result() for key, count in counted.items()}
    for kind, (_, limit, unit) in kinds.items():
        base, same, head = (counts[kind, key] for key in ("base", "same", "head"))
        ratio, control = head / base, same / base
        if max(control, 1 / control) > 1 + (limit - 1) / 3:
            verdict = "undecided (base is not equal to itself)"
        else:
            verdict = "slower" if ratio > limit else "no slower"
        findings.append((f"{name} {kind}", verdict))
        rows.append({"measure": f"{name} {kind}", "base": base / 1e6, "head": head / 1e6, "unit": unit, "ratio": ratio, "same": control, "limit": limit, "verdict": verdict})
        print(f"  {kind:14} {base / 1e6:9.1f} {head / 1e6:9.1f} {unit:3} {ratio:6.3f}                 base/base {control:.4f}                 limit {limit:.2f}  {verdict}", flush=True)


def generate_command(tool, directory, output):
    return [tool, "generate", f"{directory}/Sources.csv", "--combined-output", output, "--active-compilation-conditions", "DEBUG", "--module-name", "App"]


def rounds_of(arms, rounds):
    """`arms` maps a name to a function that runs it once; returns each arm's list of measurements, a round at a time."""
    names = list(arms)
    measured = {name: [] for name in names}
    for index in range(-1, rounds):
        # Round -1 warms the caches and is thrown away. The order goes through all six permutations of the three.
        order = names[index % 3:] + names[:index % 3]
        if index // 3 % 2:
            order.reverse()
        for name in order:
            result = arms[name]()
            if index >= 0:
                measured[name].append(result)
    return measured


def median_range(values):
    """The median and the range between two of the sorted values that holds the true median at least 98% of the time."""
    values = sorted(values)
    count = len(values)
    outside = 0.0
    cut = 0
    while True:
        outside += math.comb(count, cut) / 2**count
        if 2 * outside > 0.02:
            break
        cut += 1
    if cut == 0:
        raise Failure(f"{count} rounds are too few for a range: use 7 or more")
    return statistics.median(values), values[cut - 1], values[count - cut]


def judge(ratios, control, limit):
    """The verdict on head / base, given the ratios of same / base in the same rounds."""
    _, low, high = median_range(ratios)
    _, control_low, control_high = median_range(control)
    if low > limit and low > control_high:
        return "slower"
    elif high <= limit and high < control_low:
        return "no slower"
    elif control_high > limit or 1 / control_low > limit:
        return "undecided (base is not equal to itself)"
    elif high <= limit:
        return "no slower"
    else:
        return "undecided"


def compare(label, measured, field, limit, unit, scale, findings, rows):
    base, same, head = ([result[field] for result in measured[name]] for name in ("base", "same", "head"))
    # Judged against both runs of the base in its round, so that the base's own noise counts once, not twice.
    ratios = [h / ((b + s) / 2) for h, b, s in zip(head, base, same)]
    control = [s / b for s, b in zip(same, base)]
    verdict = judge(ratios, control, limit)
    median, low, high = median_range(ratios)
    control_median, control_low, control_high = median_range(control)
    findings.append((label, verdict))
    rows.append({"measure": label, "base": statistics.median(base) * scale, "head": statistics.median(head) * scale, "unit": unit, "ratio": median, "low": low, "high": high,
                 "same": control_median, "same_low": control_low, "same_high": control_high, "limit": limit, "verdict": verdict, "rounds": len(ratios)})
    print(f"  {label.split(' ', 1)[1]:14} {statistics.median(base) * scale:9.1f} {statistics.median(head) * scale:9.1f} {unit:3} {median:6.3f} [{low:.3f}-{high:.3f}]"
          f"   base/base {control_median:.3f} [{control_low:.3f}-{control_high:.3f}]   limit {limit:.2f}  {verdict}", flush=True)


def named_compiler(tool):
    """The Swift toolchain's clang that a Linux binary names in its `.comment`; None where the binary names none."""
    found = None
    carried = b""
    # A piece at a time: a child's peak memory starts at what this process holds when it starts the child, so the binary
    # held here whole would become the floor of every later measurement.
    with open(tool, "rb") as handle:
        while piece := handle.read(1 << 20):
            for match in re.finditer(rb"clang version [0-9.]+ \(https://github.com/swiftlang/llvm-project.git ([0-9a-f]{40})\)", carried + piece):
                found = match[1].decode()[:12]
            carried = piece[-200:]
    return found


# MARK: The lifelike app


def expanded(source):
    """`source` as it reads after SafeDI's macros have run: its attributes gone, `ForwardedProperties` declared."""
    lines = []
    forwarded = []
    for line in source.split("\n"):
        if line.startswith(("@Instantiable", "#SafeDIConfiguration")):
            continue
        if property_ := re.match(r"(\s*)@(Forwarded|Received|Instantiated)(?:\(.*?\))? (public let (\w+): (.*))", line):
            if property_[2] == "Forwarded":
                forwarded.append((property_[4], property_[5]))
            line = property_[1] + property_[3]
        elif line == "}" and forwarded:
            alias = forwarded[0][1] if len(forwarded) == 1 else f"({', '.join(f'{label}: {type_}' for label, type_ in forwarded)})"
            lines.append(f"    public typealias ForwardedProperties = {alias}")
            forwarded = []
        lines.append(line)
    return "\n".join(lines)


class LifelikeApp:
    def __init__(self, directory, environment):
        self.directory = directory
        self.environment = environment
        run([sys.executable, f"{SCRIPTS}/lifeapp/lifeapp.py", f"{directory}/app"], f"{directory}/app.log", environment)
        with open(f"{directory}/app/modules.txt") as handle:
            self.modules = handle.read().split()
        self.direct = {}
        self.beneath = {}
        self.files = {}
        for module in self.modules:
            with open(f"{directory}/app/{module}/dependencies.txt") as handle:
                self.direct[module] = handle.read().split()
            self.beneath[module] = sorted(set(self.direct[module]).union(*(self.beneath[dependency] for dependency in self.direct[module])))
            self.files[module] = sorted(os.listdir(f"{directory}/app/{module}/Sources"))
            for file in self.files[module]:
                with open(f"{directory}/app/{module}/Sources/{file}") as handle:
                    write(f"{directory}/expanded/{module}/{file}", expanded(handle.read()))

    def generate(self, tool, arm):
        """Generates each module as Bazel and Tuist do; returns each module's generated size in bytes."""
        output = f"{self.directory}/{arm}"
        for module in self.modules:
            write(f"{output}/{module}.csv", ",".join(f"{self.directory}/app/{module}/Sources/{file}" for file in self.files[module]))
            command = [tool, "generate", f"{output}/{module}.csv", "--combined-output", f"{output}/{module}.generated.swift", "--module-info-output", f"{output}/{module}.safedi",
                       "--active-compilation-conditions", "DEBUG", "--module-name", module, "--package-name", "LifelikeApp"]
            if self.direct[module]:
                for option, modules in (("dependent", self.direct[module]), ("transitive", self.beneath[module])):
                    write(f"{output}/{module}.{option}.csv", "".join(f"{output}/{dependency}.safedi\n" for dependency in modules))
                    command += [f"--{option}-module-info-file-path", f"{output}/{module}.{option}.csv"]
            run(command, f"{output}/{module}.log", self.environment)
        return {module: os.path.getsize(f"{output}/{module}.generated.swift") for module in self.modules}

    def build_runtime(self, swiftc):
        os.makedirs(f"{self.directory}/runtime")
        sources = [os.path.join(folder, name) for folder, _, names in os.walk(f"{SCRIPTS}/../Sources/SafeDI") for name in names if name.endswith(".swift")]
        run([swiftc, "-swift-version", "6", "-parse-as-library", "-emit-module", "-module-name", "SafeDI", "-emit-module-path", f"{self.directory}/runtime/SafeDI.swiftmodule"] + sorted(sources),
            f"{self.directory}/runtime/build.log", self.environment)

    def compile(self, swiftc, arm):
        """Compiles every module in build order; returns each module's CPU seconds."""
        output = f"{self.directory}/{arm}"
        seconds = {}
        for module in self.modules:
            command = [swiftc, "-swift-version", "6", "-D", "DEBUG", "-Onone", "-wmo", "-parse-as-library", "-module-name", module, "-package-name", "LifelikeApp",
                       "-I", f"{self.directory}/runtime", "-I", output, "-emit-module", "-emit-module-path", f"{output}/{module}.swiftmodule",
                       "-c", f"{output}/{module}.generated.swift", "-o", f"{output}/{module}.o"]
            command += [f"{self.directory}/expanded/{module}/{file}" for file in self.files[module]]
            seconds[module] = run(command, f"{output}/{module}.compile.log", self.environment)[1]
        seconds["all"] = sum(seconds.values())
        return seconds


def judge_lifelike_app(arguments, base, head, directory, environment, findings, rows):
    os.makedirs(directory)
    app = LifelikeApp(directory, environment)
    tools = {"base": base, "same": base, "head": head}
    sizes = {arm: app.generate(tool, arm) for arm, tool in tools.items()}
    print("lifelike app: generated bytes per module")
    for module in app.modules + ["all"]:
        before, after = (sum(sizes[arm].values()) if module == "all" else sizes[arm][module] for arm in ("base", "head"))
        verdict = "larger" if after > before * arguments.size_limit else "no larger"
        findings.append((f"{module} size", verdict))
        rows.append({"measure": f"{module} size", "base": before, "head": after, "unit": "bytes", "ratio": after / before, "limit": arguments.size_limit, "verdict": verdict})
        print(f"  {module:14} {before:11,} {after:11,}     {after / before:6.3f}   limit {arguments.size_limit:.2f}  {verdict}", flush=True)
    if arguments.compile:
        with open(f"{directory}/swift-version.log", "wb") as handle:
            subprocess.run([arguments.compile, "--version"], stdout=handle, stderr=subprocess.DEVNULL, check=True)
        with open(f"{directory}/swift-version.log") as handle:
            version = handle.readline().strip()
        print(f"lifelike app: CPU time to compile each module, {version}")
        if " 6.2" not in version:
            print("  NOTE: this is not Swift 6.2, which the release is judged with")
        app.build_runtime(arguments.compile)
        measured = rounds_of({arm: (lambda arm=arm: app.compile(arguments.compile, arm)) for arm in tools}, arguments.compile_rounds)
        for module in app.modules + ["all"]:
            if statistics.median(result[module] for result in measured["base"]) >= 0.5:
                compare(f"compile {module}", measured, module, arguments.compile_limit, "ms", 1e3, findings, rows)


# MARK: Main


def unmeasured_kinds(labels):
    """What the findings of `labels` say nothing about: `generate`'s time, its memory, or both."""
    kinds = {label.split(" ")[1] for label in labels if label.split(" ")[0] in SHAPES}
    return [kind for kind, findings in (("time", {"cpu", "wall", "instructions"}), ("memory", {"memory", "heap"})) if not kinds & findings]


def main():
    parser = argparse.ArgumentParser(usage=__doc__, add_help=True)
    parser.add_argument("paths", nargs="+")
    parser.add_argument("--rounds", type=int, default=24)
    parser.add_argument("--memory-rounds", type=int, default=15)
    parser.add_argument("--shapes", default=",".join(SHAPES))
    parser.add_argument("--cpu-limit", type=float, default=1.03)
    parser.add_argument("--wall-limit", type=float, default=1.05)
    parser.add_argument("--memory-limit", type=float, default=1.05)
    parser.add_argument("--compile")
    parser.add_argument("--compile-rounds", type=int, default=7)
    parser.add_argument("--compile-limit", type=float, default=1.05)
    parser.add_argument("--size-limit", type=float, default=1.10)
    parser.add_argument("--allow-other-compiler", action="store_true")
    parser.add_argument("--instructions", action="store_true")
    parser.add_argument("--json")
    parser.add_argument("--write-shape")
    arguments = parser.parse_args()
    if arguments.write_shape:
        print(write_shape(arguments.write_shape, os.path.abspath(arguments.paths[0])), "mocks")
        return 0
    if len(arguments.paths) != 3:
        parser.error("BASE_TOOL HEAD_TOOL DIRECTORY")
    base, head, directory = (os.path.abspath(path) for path in arguments.paths)
    names = [] if arguments.shapes == "none" else arguments.shapes.split(",")
    if unknown := [name for name in names if name not in SHAPES]:
        parser.error(f"no shape {', '.join(unknown)}")
    os.makedirs(directory)
    environment = dict(os.environ, TMPDIR=directory)
    compilers = [named_compiler(tool) for tool in (base, head)]
    same_compiler = compilers[0] == compilers[1] or arguments.allow_other_compiler
    print(f"base {base}\n  compiler {compilers[0] or 'not named'}\nhead {head}\n  compiler {compilers[1] or 'not named'}")
    print(f"load before: {os.getloadavg()[0]:.2f} on {os.cpu_count()} cores")
    findings = []
    rows = []
    texts = {}
    for name in names:
        shape = f"{directory}/{name}"
        mocks = write_shape(name, shape)
        tools = {"base": base, "same": base, "head": head}

        def arm(key, reads_memory=False):
            variables = {"MALLOC_ARENA_MAX": "1"} if reads_memory else {}
            return lambda: run(generate_command(tools[key], shape, f"{shape}/{key}.swift"), f"{shape}/{key}.log", dict(environment, **variables), reads_memory)

        measured = rounds_of({key: arm(key) for key in tools}, arguments.rounds)
        # `rounds_of` has run each tool at least once, also with `--rounds 0`.
        for key in ("base", "head"):
            with open(f"{shape}/{key}.swift") as handle:
                text = handle.read()
            texts[name, key] = (len(text.encode()), text.count("\n"), text.count("static func __safeDI_mockBuilder"), len(re.findall(r"(?<!static )func __safeDI_", text)))
        print(f"{name}: {mocks} mocks; generated " + "; ".join(
            f"{key} {texts[name, key][0]:,} bytes, {texts[name, key][1]:,} lines, {texts[name, key][2]} shared and {texts[name, key][3]} local functions" for key in ("base", "head")))
        if arguments.rounds:
            compare(f"{name} cpu", measured, 1, arguments.cpu_limit, "ms", 1e3, findings, rows)
            compare(f"{name} wall", measured, 0, arguments.wall_limit, "ms", 1e3, findings, rows)
        if arguments.memory_rounds:
            measured = rounds_of({key: arm(key, reads_memory=True) for key in tools}, arguments.memory_rounds)
            compare(f"{name} memory", measured, 2, arguments.memory_limit, "MB", 1e-6, findings, rows)
        if arguments.instructions:
            compare_counts(name, tools, shape, arguments, environment, findings, rows)
    judge_lifelike_app(arguments, base, head, f"{directory}/lifelike", environment, findings, rows)
    print(f"load after: {os.getloadavg()[0]:.2f}")
    if arguments.json:
        write(os.path.abspath(arguments.json), json.dumps({"base": base, "head": head, "compilers": compilers, "rows": rows, "texts": {f"{shape} {key}": value for (shape, key), value in texts.items()}}, indent=1))
    slower = [label for label, verdict in findings if verdict in ("slower", "larger")]
    counted = {label for label, verdict in findings if verdict == "no slower"}
    # A time or a peak the machine was too noisy to judge is answered by the shape's count, where there is one.
    counts = {"cpu": "instructions", "wall": "instructions", "memory": "heap"}
    undecided = [label for label, verdict in findings
                 if verdict.startswith("undecided") and f"{label.split(' ')[0]} {counts.get(label.split(' ')[1])}" not in counted]
    if not same_compiler:
        print("ANSWER: UNDECIDED: the tools were built by different compilers, which alone moves CPU time. Build both alike.")
        return 2
    elif slower:
        print(f"ANSWER: NO: over the limit on {', '.join(slower)}")
        return 1
    elif undecided:
        print(f"ANSWER: UNDECIDED: {', '.join(undecided)}")
        return 2
    # A run may leave measurements out (`--shapes none`, `--rounds 0`), and then answers for what it measured alone.
    elif unmeasured := unmeasured_kinds([label for label, _ in findings]):
        print(f"ANSWER: UNDECIDED: over no limit, but the run measured no {' and no '.join(unmeasured)}")
        return 2
    else:
        print("ANSWER: YES: no slower, no more memory and no larger, on every shape and module measured")
        return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Failure as failure:
        print(f"NOT RUN: {failure}")
        sys.exit(3)
