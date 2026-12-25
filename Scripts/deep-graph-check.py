#!/usr/bin/env python3
"""Generates deep dependency graphs with a built SafeDITool whose every thread has a stack of half a megabyte.

Usage: deep-graph-check.py TOOL DIRECTORY [--depth N] [--stack-kilobytes N] [--seconds N] [--only NAME]…
       deep-graph-check.py TOOL DIRECTORY --headroom [--depth N] [--seconds N] [--only NAME]…
       deep-graph-check.py --list

`generate` runs on concurrency threads, whose stack is half a megabyte on Apple platforms and eight megabytes on Linux,
so a walk that recurses once per level of a graph passes every Linux check at a depth that crashes the tool in an Xcode
build. This script gives each graph below, one for each way a graph can be deep, to TOOL in a process whose stack
limit is half a megabyte: on Linux a thread's stack is the limit its process started with, so every thread of the tool
gets the stack a Mac's has. It generates whole graphs, so it reaches recursions nobody listed, in the tool as it is
built for a release, whose frames differ from a debug build's.

`SafeDIToolDeepGraphTests` generates the same graphs in the tests' build, on one thread of half a megabyte. Keep the
two lists in step: a new way for a graph to be deep joins both.

`--headroom` reports instead of checking: for each graph, the smallest stack, in steps of sixteen kilobytes, on which
TOOL generates it, and how much of the limit that leaves. It is for a debug build of the tool, which a package that
builds SafeDITool from source runs in an Xcode build and whose frames are several times a release build's. A graph the
tool cannot generate on the whole limit is reported as such. It fails nothing.

Exit 0 when the tool generates every graph, 1 when it crashes or fails on one, 2 on a usage error or when the stack
limit could not be shown to apply. On macOS it sets no limit, since every thread but the main one has half a megabyte
already, so there it checks only that stack and `--headroom` cannot search below it.
"""
import argparse
import importlib.util
import os
import resource
import shutil
import subprocess
import sys
import time

# Deep enough that a frame of a few hundred bytes per level overflows: the tool crashed at 400 levels on the first
# graph before its walk kept its own stack. All of them together take about ten seconds on a 4-core Linux machine.
DEFAULT_DEPTH = 1_000
DEFAULT_STACK_KILOBYTES = 512
# A tree whose release takes the next level's inside its own costs some four hundred bytes of stack a level, less than a
# walk's frame, so the graph that shows one is deeper: a thousand levels of it fit half a megabyte.
DEPTHS = {"place beneath a chain": 3_000}
# A module's `generate` still running after this long is stopped and counts as a graph that does not generate: on a
# stack too small the tool is meant to crash, and one that hangs instead once held this script until its job's six hours.
# All the graphs together take about ten seconds, so this is no measure of speed.
DEFAULT_SECONDS = 300


def load_shapes():
    """`Scripts/generate-time-check.py`, whose shapes and `generate` this script reuses."""
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "generate-time-check.py")
    specification = importlib.util.spec_from_file_location("generate_time_check", path)
    module = importlib.util.module_from_spec(specification)
    specification.loader.exec_module(module)
    return module


SHAPES = load_shapes()
declaration = SHAPES.declaration


def graph_chain_of_callers(depth):
    """A mock of `Screen0`, which declares `mark` and which a cycle builds again, above a chain of `depth` links between
    `Screen3` and `Screen6`: each link's tree reads `mark`, which the function of the link above it takes, so what a
    link's function takes is asked of the link that calls it, up the whole chain."""
    def sendable(name, properties, attribute="@Instantiable", conformance="Sendable"):
        return declaration(attribute, name, properties, conformances=f"Instantiable, {conformance}")
    instantiated = "@Instantiated"
    source = "import SafeDI\n\n"
    source += sendable("Screen0", [(instantiated, "screen5", "Screen5"), (instantiated, "screen7", "Screen7"), (instantiated, "mark", "Mark"), (instantiated, "rootReader", "MarkReader")], attribute="@Instantiable(generateMock: true)")
    source += sendable("Screen2", [(instantiated, "screen6Builder", "SendableInstantiator<Screen6>"), (instantiated, "mark", "Mark")])
    source += sendable("Screen3", [(instantiated, "link0", "Link0")])
    for link in range(depth):
        following = (instantiated, f"link{link + 1}", f"Link{link + 1}") if link + 1 < depth else (instantiated, "screen6", "Screen6")
        source += sendable(f"Link{link}", [following])
    source += sendable("Screen4", [(instantiated, "screen2", "Screen2"), (instantiated, "screen7", "Screen7")])
    source += sendable("Screen5", [(instantiated, "context", "Context"), (instantiated, "screen3", "Screen3")])
    source += sendable("Screen6", [("@Received", "context", "Context"), (instantiated, "screen4", "Screen4"), (instantiated, "markReader", "MarkReader")])
    source += sendable("Screen7", [(instantiated, "screen0Builder", "SendableInstantiator<Screen0>"), (instantiated, "screen4Builder", "SendableInstantiator<Screen4>")])
    source += sendable("Context", [])
    source += sendable("Mark", [], conformance="@unchecked Sendable")
    source += sendable("MarkReader", [("@Received", "mark", "Mark")], conformance="@unchecked Sendable")
    return [("App", [], source)]


def graph_received_chain(depth):
    """A root, with a mock, that instantiates `depth` siblings, each receiving the next, above a chain of `depth`
    screens built by value, each receiving the root's first sibling."""
    source = "import SafeDI\n\n"
    for sibling in range(depth):
        source += declaration("@Instantiable", f"Sibling{sibling}", [("@Received", f"sibling{sibling + 1}", f"Sibling{sibling + 1}")] if sibling + 1 < depth else [])
    for screen in range(depth):
        following = [("@Instantiated", f"screen{screen + 1}", f"Screen{screen + 1}")] if screen + 1 < depth else []
        source += declaration("@Instantiable", f"Screen{screen}", [("@Received", "sibling0", "Sibling0")] + following)
    properties = [("@Instantiated", f"sibling{sibling}", f"Sibling{sibling}") for sibling in range(depth)] + [("@Instantiated", "screen0", "Screen0")]
    source += declaration("@Instantiable(isRoot: true, generateMock: true)", "Root", properties)
    return [("App", [], source)]


def graph_nested_builders(depth):
    """A root, with a mock, above a chain of `depth` features, each building the next through an `Instantiator`, so
    each feature's builder function is declared inside the one before it."""
    service = ("@Received", "service", "Service")
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Service", [])
    source += declaration("@Instantiable(isRoot: true, generateMock: true)", "Root", [("@Instantiated", "service", "Service"), ("@Instantiated", "feature0", "Instantiator<Feature0>")])
    for feature in range(depth):
        following = [("@Instantiated", f"feature{feature + 1}", f"Instantiator<Feature{feature + 1}>")] if feature + 1 < depth else []
        source += declaration("@Instantiable", f"Feature{feature}", [service] + following)
    return [("App", [], source)]


def graph_nested_loops_with_actors(depth):
    """A root above `depth` pages, each declaring a loop of its own and opened from the loop of the page before it, with
    an `actor` that takes that loop's builder, so each page's functions are declared inside the function of the one
    before it."""
    return SHAPES.shape_nested_loops_with_actors(depth)


def graph_long_cycle(depth):
    """A root, with a mock, that holds an `Instantiator` of the first of `depth` screens on one cycle of `Instantiator`s,
    and of the first of `depth` features built by value, the last of which declares the root's `mark` again and holds an
    `Instantiator` of the first, which closes a lazy cycle through every feature."""
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Service", []) + declaration("@Instantiable", "Mark", [])
    for screen in range(depth):
        source += declaration("@Instantiable", f"Screen{screen}", [("@Received", "service", "Service"), SHAPES.builder((screen + 1) % depth)])
    lazy_cycle = [("@Instantiated", "mark", "Mark"), ("@Instantiated", "feature0Builder", "Instantiator<Feature0>")]
    source += declaration("@Instantiable", "Feature0", [("@Received", "mark", "Mark"), ("@Instantiated", "feature1", "Feature1")])
    for feature in range(1, depth - 1):
        source += declaration("@Instantiable", f"Feature{feature}", [("@Instantiated", f"feature{feature + 1}", f"Feature{feature + 1}")])
    source += declaration("@Instantiable", f"Feature{depth - 1}", lazy_cycle)
    source += declaration("@Instantiable(isRoot: true, generateMock: true)", "Root", [("@Instantiated", "service", "Service"), SHAPES.builder(0)] + lazy_cycle)
    return [("App", [], source)]


def graph_seam_under_seam(depth):
    """A root above a chain of `depth` seams, each instantiating the next and receiving the root's `service`, which
    every seam above it passes through."""
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Service", [])
    for seam in range(depth):
        following = [("@Instantiated", f"seam{seam + 1}", f"Seam{seam + 1}")] if seam + 1 < depth else []
        source += declaration("@Instantiable(generateDependencyTree: true)", f"Seam{seam}", [("@Received", "service", "Service")] + following)
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "service", "Service"), ("@Instantiated", "seam0", "Seam0")])
    return [("App", [], source)]


def graph_place_beneath_chain(depth):
    """A seam above a chain of `depth` features built by value, the last of which holds a place no declaration fills."""
    source = "import SafeDI\n\npublic protocol Place {}\n" + declaration("@Instantiable(generateDependencyTree: true)", "Hub", [("@Instantiated", "feature0", "Feature0")])
    for feature in range(depth):
        following = ("@Instantiated", f"feature{feature + 1}", f"Feature{feature + 1}") if feature + 1 < depth else ("@Instantiated", "place", "any Place")
        source += declaration("@Instantiable", f"Feature{feature}", [following])
    return [("App", [], source)]


def graph_mock_of_mock(depth):
    """A chain of `depth` features that each have a generated mock and instantiate the next, so each mock's tree is the
    mocked types beneath it."""
    source = "import SafeDI\n\n"
    for feature in range(depth):
        following = [("@Instantiated", f"feature{feature + 1}", f"Feature{feature + 1}")] if feature + 1 < depth else []
        source += declaration("@Instantiable(generateMock: true)", f"Feature{feature}", following)
    return [("App", [], source)]


def graph_chain_beneath_sendable_builder(depth):
    """A root, with a mock, that holds a `SendableInstantiator` of the first of `depth` `Sendable` features, each
    building the next by value, so each feature's override is read as its field of its parent's, a path as deep as the
    feature."""
    source = "import SafeDI\n\n"
    source += declaration("@Instantiable(generateMock: true)", "Root", [("@Instantiated", "feature0Builder", "SendableInstantiator<Feature0>")])
    for feature in range(depth):
        following = [("@Instantiated", f"feature{feature + 1}", f"Feature{feature + 1}")] if feature + 1 < depth else []
        source += declaration("@Instantiable", f"Feature{feature}", following, conformances="Instantiable, Sendable")
    return [("App", [], source)]


# The deepest a type nests in a `.safedi` file, which `generate` refuses to write for a deeper one
# (`BinaryReader.maximumNestingDepth`).
MAXIMUM_NESTING_DEPTH = 32


def graph_nested_types(depth):
    """A feature, with a mock, and the service it instantiates, both declared in the innermost of `depth` enums, each
    declared in an extension of the one before it, so each spelling of either type names every enum. At most
    thirty-one enums, so that the two types nest as deep as a type nests in the `.safedi` file each run here writes,
    whatever `--depth` says."""
    depth = min(depth, MAXIMUM_NESTING_DEPTH - 1)
    source = "import SafeDI\n\npublic enum Level0 {}\n"
    for level in range(1, depth):
        source += f"extension {'.'.join(f'Level{index}' for index in range(level))} {{\n\tpublic enum Level{level} {{}}\n}}\n"
    enclosing_types = ".".join(f"Level{index}" for index in range(depth))
    source += f"extension {enclosing_types} {{\n" + declaration("@Instantiable(generateMock: true)", "Feature", [("@Instantiated", "service", "Service")]) + "}\n"
    source += f"extension {enclosing_types} {{\n" + declaration("@Instantiable", "Service", []) + "}\n"
    return [("App", [], source)]


def graph_cycles_nested_in_seam(depth):
    """A root that instantiates a seam, which builds `A`, which builds `X`, which forwards `count` and builds the first
    of `depth` types: each builds the next and builds the one before it again, the first builds `A` again, and each
    reads `count` only if available, so `count` is a parameter of `depth` cycles nested one inside the next. The last
    builds `D`, which forwards `count` and builds the last again."""
    def instantiator(name):
        return ("@Instantiated", f"{name[0].lower()}{name[1:]}Builder", f"Instantiator<{name}>")
    count = ("@Received(onlyIfAvailable: true)", "count", "Int?")
    source = "import SafeDI\n\n" + declaration("@Instantiable", "A", [instantiator("X")])
    source += declaration("@Instantiable", "X", [("@Forwarded", "count", "Int"), instantiator("B1")])
    for level in range(1, depth + 1):
        following = instantiator(f"B{level + 1}") if level < depth else instantiator("D")
        again = instantiator("A") if level == 1 else instantiator(f"B{level - 1}")
        source += declaration("@Instantiable", f"B{level}", [count, following, again])
    source += declaration("@Instantiable", "D", [("@Forwarded", "count", "Int"), instantiator(f"B{depth}")])
    source += declaration("@Instantiable(generateDependencyTree: true)", "Hub", [instantiator("A")])
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "hub", "Hub")])
    return [("App", [], source)]


# `generate`'s own work over the loop below grows faster than the loop, so a thousand steps take minutes.
MAXIMUM_STEPS = 400


def graph_loop_entered_at_two_types(depth):
    """A library type above a loop of `depth` steps that each hold an `Instantiator` of the next. The library's `Shelf`
    enters the loop at the first step and at the last, and the step before the last builds that one lazily and holds an
    engine only the library's caller can build, so `Shelf` makes a level for the last step, with one in it for each step
    on the way. At most four hundred steps, whatever `--depth` says."""
    depth = min(depth, MAXIMUM_STEPS)
    source = "import SafeDI\n\npublic protocol Engine {}\n\n"
    for step in range(depth):
        following = (step + 1) % depth
        properties = [("@Instantiated", f"step{following}Builder", f"Instantiator<Step{following}>")]
        if step == depth - 2:
            properties = [("@Instantiated", f"step{following}", f"LazilyInstantiated<Step{following}>"), ("@Instantiated", "engine", "any Engine")]
        source += declaration("@Instantiable", f"Step{step}", properties)
    entries = [("@Instantiated", f"step{step}Builder", f"Instantiator<Step{step}>") for step in (0, depth - 1)]
    source += declaration("@Instantiable", "Shelf", entries)
    source += declaration("@Instantiable(generateDependencyTree: true)", "Library", [("@Instantiated", "shelf", "LazilyInstantiated<Shelf>")])
    return [("Feature", [], source)]


GRAPHS = {
    "chain of callers": graph_chain_of_callers,
    "received chain": graph_received_chain,
    "nested builders": graph_nested_builders,
    "nested loops with actors": graph_nested_loops_with_actors,
    "long cycle": graph_long_cycle,
    "seam under a seam": graph_seam_under_seam,
    "place beneath a chain": graph_place_beneath_chain,
    "mock of a mock": graph_mock_of_mock,
    "chain beneath a Sendable builder": graph_chain_beneath_sendable_builder,
    "nested types": graph_nested_types,
    "cycles nested in a seam": graph_cycles_nested_in_seam,
    "loop entered at two types": graph_loop_entered_at_two_types,
}


def stack_limit_applies(kilobytes):
    """Whether a process this one starts has the stack limit this one set."""
    shown = subprocess.run(["sh", "-c", "ulimit -s"], capture_output=True, text=True)
    return shown.returncode == 0 and shown.stdout.strip() == str(kilobytes)


def main(arguments):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("tool", nargs="?")
    parser.add_argument("directory", nargs="?")
    parser.add_argument("--depth", type=int)
    parser.add_argument("--stack-kilobytes", type=int, default=DEFAULT_STACK_KILOBYTES)
    parser.add_argument("--only", action="append", default=[])
    parser.add_argument("--headroom", action="store_true")
    parser.add_argument("--seconds", type=float, default=DEFAULT_SECONDS)
    parser.add_argument("--list", action="store_true")
    options = parser.parse_args(arguments)
    if options.list:
        for name, graph in GRAPHS.items():
            print(f"{name}: {' '.join(graph.__doc__.split())}")
        return 0
    if not options.tool or not options.directory:
        parser.print_usage(sys.stderr)
        return 2
    unknown = [name for name in options.only if name not in GRAPHS]
    if unknown:
        print(f"deep-graph-check.py: no graph named {', '.join(unknown)}; --list names them", file=sys.stderr)
        return 2
    tool = os.path.abspath(options.tool)
    directory = os.path.abspath(options.directory)
    _, hard = resource.getrlimit(resource.RLIMIT_STACK)

    def depth(name):
        return options.depth if options.depth is not None else DEPTHS.get(name, DEFAULT_DEPTH)

    def generated(name, graph, kilobytes):
        """Generates `graph` with every thread of the tool on `kilobytes`: the seconds it took, or the failure."""
        # The soft limit only, which every process started from here inherits; this process's own stack is already mapped.
        if sys.platform == "darwin":
            # macOS refuses a stack limit this small, and needs none: every thread but the main one has half a megabyte.
            if kilobytes != DEFAULT_STACK_KILOBYTES:
                print(f"deep-graph-check.py: on macOS a thread's stack is {DEFAULT_STACK_KILOBYTES} KB whatever the limit, so {kilobytes} KB cannot be checked here", file=sys.stderr)
                sys.exit(2)
        else:
            resource.setrlimit(resource.RLIMIT_STACK, (kilobytes * 1024, hard))
        if sys.platform != "darwin" and not stack_limit_applies(kilobytes):
            print(f"deep-graph-check.py: a process started here does not report a stack limit of {kilobytes} KB, so the check would prove nothing", file=sys.stderr)
            sys.exit(2)
        modules = graph(depth(name))
        folder = os.path.join(directory, name.replace(" ", "-"))
        shutil.rmtree(folder, ignore_errors=True)
        sources = os.path.join(folder, "sources")
        for module, _, source in modules:
            SHAPES.write(f"{sources}/{module}/Types.swift", source)
        started = time.monotonic()
        try:
            # No backtrace: the search below crashes the tool on purpose on stacks too small, and writing a crash's
            # backtrace is what never ended in CI's container. The exit status alone says that it crashed.
            SHAPES.generate(tool, modules, sources, os.path.join(folder, "output"), variables={"SWIFT_BACKTRACE": "enable=no"}, time_limit=options.seconds)
            return time.monotonic() - started, None
        except SHAPES.Failure as failure:
            return None, failure

    chosen = [(name, graph) for name, graph in GRAPHS.items() if not options.only or name in options.only]
    if options.headroom:
        limit, step, largest = options.stack_kilobytes, 16, 0
        for name, graph in chosen:
            failure = generated(name, graph, limit)[1]
            if failure is not None:
                print(f"headroom  {name}: {depth(name)} levels do not generate on {limit} KB: {failure}", flush=True)
                largest = None
                continue
            # The smallest passing multiple of the step: stacks below it overflow and stacks from it on do not.
            low, high = 0, limit // step
            while high - low > 1:
                middle = (low + high) // 2
                if generated(name, graph, middle * step)[0] is None:
                    low = middle
                else:
                    high = middle
            needed = high * step
            largest = None if largest is None else max(largest, needed)
            print(f"headroom  {name}: {depth(name)} levels generate on {needed} KB, {100 * (limit - needed) // limit}% of {limit} KB left", flush=True)
        if largest is None:
            print(f"deep-graph-check.py: headroom: a graph does not generate on {limit} KB", flush=True)
        else:
            print(f"deep-graph-check.py: headroom: every graph generates on {largest} KB, {100 * (limit - largest) // limit}% of {limit} KB left", flush=True)
        return 0
    failures = []
    for name, graph in chosen:
        seconds, failure = generated(name, graph, options.stack_kilobytes)
        if failure is None:
            print(f"ok      {name}: {depth(name)} levels generated on a {options.stack_kilobytes} KB stack in {seconds:.1f} s", flush=True)
        else:
            failures.append(name)
            print(f"FAILED  {name}: {depth(name)} levels on a {options.stack_kilobytes} KB stack: {failure}", flush=True)
            print(f"        A signal's exit (139 is a segmentation fault, 138 a bus error) on a graph this deep is a stack that overflowed: a walk recursed once per level. Walk with a stack of the walk's own that keeps the visiting order.", flush=True)
    if failures:
        print(f"deep-graph-check.py: {len(failures)} of the graphs failed: {', '.join(failures)}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
