#!/usr/bin/env python3
"""Generates deep dependency graphs with a built SafeDITool whose every thread has a stack of half a megabyte.

Usage: deep-graph-check.py TOOL DIRECTORY [--depth N] [--stack-kilobytes N] [--only NAME]…
       deep-graph-check.py --list

`generate` runs on concurrency threads, whose stack is half a megabyte on Apple platforms and eight megabytes on Linux,
so a walk that recurses once per level of a graph passes every Linux check at a depth that crashes the tool in an Xcode
build. This script gives each graph below, one for each way a graph can be deep, to TOOL in a process whose stack
limit is half a megabyte: on Linux a thread's stack is the limit its process started with, so every thread of the tool
gets the stack a Mac's has. It generates whole graphs, so it reaches recursions nobody listed, in the tool as it is
built for a release, whose frames differ from a debug build's.

`SafeDIToolDeepGraphTests` generates the same graphs in the tests' build, on one thread of half a megabyte. Keep the
two lists in step: a new way for a graph to be deep joins both.

Exit 0 when the tool generates every graph, 1 when it crashes or fails on one, 2 on a usage error or when the stack
limit could not be shown to apply. Written for Linux; on macOS the limit reaches only the main thread, and the other
threads have half a megabyte already.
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


def graph_mock_of_mock(depth):
    """A chain of `depth` features that each have a generated mock and instantiate the next, so each mock's tree is the
    mocked types beneath it."""
    source = "import SafeDI\n\n"
    for feature in range(depth):
        following = [("@Instantiated", f"feature{feature + 1}", f"Feature{feature + 1}")] if feature + 1 < depth else []
        source += declaration("@Instantiable(generateMock: true)", f"Feature{feature}", following)
    return [("App", [], source)]


GRAPHS = {
    "chain of callers": graph_chain_of_callers,
    "received chain": graph_received_chain,
    "nested builders": graph_nested_builders,
    "long cycle": graph_long_cycle,
    "seam under a seam": graph_seam_under_seam,
    "mock of a mock": graph_mock_of_mock,
}


def stack_limit_applies(kilobytes):
    """Whether a process this one starts has the stack limit this one set."""
    shown = subprocess.run(["sh", "-c", "ulimit -s"], capture_output=True, text=True)
    return shown.returncode == 0 and shown.stdout.strip() == str(kilobytes)


def main(arguments):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("tool", nargs="?")
    parser.add_argument("directory", nargs="?")
    parser.add_argument("--depth", type=int, default=DEFAULT_DEPTH)
    parser.add_argument("--stack-kilobytes", type=int, default=DEFAULT_STACK_KILOBYTES)
    parser.add_argument("--only", action="append", default=[])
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
    # The soft limit only, which every process started from here inherits; this process's own stack is already mapped.
    _, hard = resource.getrlimit(resource.RLIMIT_STACK)
    resource.setrlimit(resource.RLIMIT_STACK, (options.stack_kilobytes * 1024, hard))
    if not stack_limit_applies(options.stack_kilobytes):
        print(f"deep-graph-check.py: a process started here does not report a stack limit of {options.stack_kilobytes} KB, so the check would prove nothing", file=sys.stderr)
        return 2
    failures = []
    for name, graph in GRAPHS.items():
        if options.only and name not in options.only:
            continue
        modules = graph(options.depth)
        folder = os.path.join(directory, name.replace(" ", "-"))
        shutil.rmtree(folder, ignore_errors=True)
        sources = os.path.join(folder, "sources")
        for module, _, source in modules:
            SHAPES.write(f"{sources}/{module}/Types.swift", source)
        started = time.monotonic()
        try:
            SHAPES.generate(tool, modules, sources, os.path.join(folder, "output"))
            print(f"ok      {name}: {options.depth} levels generated on a {options.stack_kilobytes} KB stack in {time.monotonic() - started:.1f} s", flush=True)
        except SHAPES.Failure as failure:
            failures.append(name)
            print(f"FAILED  {name}: {options.depth} levels on a {options.stack_kilobytes} KB stack: {failure}", flush=True)
            print(f"        A signal's exit (139 is a segmentation fault, 138 a bus error) on a graph this deep is a stack that overflowed: a walk recursed once per level. Walk with a stack of the walk's own that keeps the visiting order.", flush=True)
    if failures:
        print(f"deep-graph-check.py: {len(failures)} of the graphs failed: {', '.join(failures)}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
