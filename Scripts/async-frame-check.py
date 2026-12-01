#!/usr/bin/env python3
"""Usage: async-frame-check.py [--summary FILE] BINARY [CEILINGS]
       async-frame-check.py --self-test DIRECTORY

Fails when an async function of BINARY, a Linux build of SafeDITool, starts with a larger async frame than CEILINGS
(default `async-frame-ceilings.txt` beside this script) allows. Each scope's code is planned on a task of its own, and a
task keeps the frame of each call it is suspended in until it ends, so at the peak of a wide module every root and seam
holds these frames at once: grown from 5.2 to 13.7 KB, one function's frame held 8 MB more at the peak of 1,200 seams,
which a test sees only as memory a benchmark run by hand has to notice. A frame grows when a synchronous function is
inlined into the async one, or the async one decides and spells more around its `await`; the remedy is to move that
work into a function of its own marked `@inline(never)`, which `.claude/rules/generator-design.md` describes.

A line whose name starts with `stack ` holds a synchronous function's stack frame instead: the bytes its prologue
moves the stack pointer by, in the release build. Mock lowering runs on the tasks of a task group, whose threads have
smaller stacks than the main thread's: a clean world held by value, 16 KB, gave
`nodeRecordsMockStatements(of:world:levelNames:…)` a frame that, with the calls beneath it, overflowed such a stack
(SIGBUS on a 150-root mock module). The remedy is the same: hold the large value by reference, or move the work that
copies it into a function of its own.

A line whose name starts with `budget ` holds a path of synchronous functions, separated by ` > `, each named as a
`stack ` line names it, the outermost first: the sum of their stack frames must not pass the line's number. A frame
under its own ceiling can still overflow a task's stack where it is called beneath other large frames, or two of its
calls nest: `NodeRecords.init(world:…)` grew to a 131,584-byte frame, called twice along a mock root's lowering, and a
150-root mock module overflowed a task group thread's 512 KB stack. A function named twice counts twice. The budget
is half the smallest stack the path runs on, so a path fails at half of it, long before it crashes.
Beside the listed ones, every function of the generator's modules is read (x86-64 Linux, from the first bytes of each):
none may have a stack frame over 64 KB unless a `stack ` line lists it, and a line over 64 KB fails once its function's
frame is 4 KB under it, so the listed ones only shrink. The frames differ between the plain release build and the test
bundle, which is compiled for coverage and holds frames about three times as large, so each build has its ceilings:
pass the test bundle with `stack-frame-ceilings-coverage.txt`.

A line whose name starts with `deepest ` is a budget for a path, not a function: the bytes of stack frames along the
deepest path of direct calls from any function whose name starts with the line's (a specialization, or a part of an
async function between two suspensions, stands for its function). Functions that call each other in a ring are one
step of the path, the sum of their frames, counted once: a walk that recurses holds that step once for each level of
what it walks, which no binary says, so a budget leaves room for the levels. A call through a closure or a protocol
is not a direct call and is not followed. The rows under the line are the path, outermost first.

A function's initial async frame size is the second 32-bit word of its async function pointer, the symbol whose
mangled name ends in `Tu`. This script reads every such symbol with `nm`, finds its bytes through `readelf`'s section
table, and names it with `swift-demangle --compact`, so it needs binutils and the Swift toolchain on PATH.

CEILINGS lists one function a line: a ceiling in bytes, then the start of the function's demangled name as `swift
demangle --compact` prints it after "async function pointer to " and without the prefix of a specialization the
optimizer made of it (which stands for the function), separated by a space; a `#` line is a comment. A line
fails when no function's name starts with it, when two do (it would judge only one of them), or when its function's
frame is larger than its ceiling. Each ceiling is the function's frame in the release build on Linux with Swift 6.2
when it was written, so any growth fails, and a change that shrinks a frame lowers its ceiling.
"""

import argparse
import os
import re
import shutil
import struct
import subprocess
import sys

POINTER_PREFIX = "async function pointer to "


def read_frame_sizes(binary):
    """Each async function of `binary` by its demangled name, with its initial async frame size in bytes."""
    sections = []
    for line in subprocess.run(["readelf", "-SW", binary], capture_output=True, text=True, check=True).stdout.splitlines():
        fields = line.replace("[ ", "[").split()
        if len(fields) > 6 and fields[0].startswith("[") and fields[0] != "[Nr]":
            try:
                sections.append((int(fields[3], 16), int(fields[4], 16), int(fields[5], 16)))
            except ValueError:
                continue
    symbols = []
    for line in subprocess.run(["nm", binary], capture_output=True, text=True, check=True).stdout.splitlines():
        fields = line.split()
        if len(fields) == 3 and fields[2].endswith("Tu"):
            symbols.append((int(fields[0], 16), fields[2]))
    names = subprocess.run(["swift-demangle", "--compact"], input="\n".join(name for _, name in symbols), capture_output=True, text=True, check=True).stdout.splitlines()
    sizes = {}
    with open(binary, "rb") as file:
        for (address, _), name in zip(symbols, names):
            if not name.startswith(POINTER_PREFIX):
                continue
            for start, offset, size in sections:
                if start <= address < start + size:
                    file.seek(offset + address - start)
                    _, frame = struct.unpack("<iI", file.read(8))
                    # A specialization the optimizer makes stands for the function: the larger of the two frames counts.
                    function = unspecialized(name[len(POINTER_PREFIX):])
                    sizes[function] = max(frame, sizes.get(function, 0))
                    break
    return sizes


def read_stack_frame_sizes(binary, prefixes):
    """Each synchronous function of `binary` whose demangled name starts with one of `prefixes`, with the bytes its
    prologue subtracts from the stack pointer (x86-64 `sub $N,%rsp`; AArch64 `sub sp, sp, #N`, with `lsl #12`)."""
    if not prefixes:
        return {}
    symbols = []
    for line in subprocess.run(["nm", binary], capture_output=True, text=True, check=True).stdout.splitlines():
        fields = line.split()
        if len(fields) == 3 and fields[1] in ("t", "T") and fields[2].startswith("$s"):
            symbols.append(fields[2])
    names = subprocess.run(["swift-demangle", "--compact"], input="\n".join(symbols), capture_output=True, text=True, check=True).stdout.splitlines()
    sizes = {}
    for symbol, name in zip(symbols, names):
        function = unspecialized(name)
        if not any(function.startswith(prefix) for prefix in prefixes):
            continue
        disassembly = subprocess.run(["objdump", "-d", "--no-show-raw-insn", f"--disassemble={symbol}", binary], capture_output=True, text=True, check=True).stdout
        sizes[function] = max(prologue_stack_adjustment(disassembly), sizes.get(function, 0))
    return sizes


def prologue_stack_adjustment(disassembly):
    """The bytes the first instructions of `disassembly` (objdump's) subtract from the stack pointer."""
    total = 0
    instructions = [line.split("\t", 1)[-1].strip() for line in disassembly.splitlines() if line.startswith(" ") and ":\t" in line]
    for instruction in instructions[:24]:
        x86 = re.match(r"sub\s+\$0x([0-9a-f]+),%rsp$", instruction)
        arm = re.match(r"sub\s+sp,\s*sp,\s*#(?:0x)?([0-9a-f]+)(,\s*lsl\s*#12)?$", instruction)
        if x86:
            total += int(x86.group(1), 16)
        elif arm:
            value = int(arm.group(1), 16) if "0x" in instruction else int(arm.group(1))
            total += value << 12 if arm.group(2) else value
    return total


def unspecialized(name):
    """`name` without the optimizer's prefixes for a specialization of it ("function signature specialization <…> of ")."""
    while True:
        if name.startswith("specialized "):
            name = name[len("specialized "):]
        elif name.startswith("function signature specialization <") and "> of " in name:
            name = name[name.index("> of ") + len("> of "):]
        else:
            return name


def read_ceilings(path):
    ceilings = []
    with open(path) as file:
        for number, line in enumerate(file, 1):
            stripped = line.strip()
            if not stripped or stripped.startswith("#"):
                continue
            ceiling, _, name = stripped.partition(" ")
            if not ceiling.isdigit() or not name:
                raise SystemExit(f"{path}:{number}: expected a ceiling in bytes and a function's name: {stripped}")
            ceilings.append((int(ceiling), name))
    return ceilings


STACK_PREFIX = "stack "
BUDGET_PREFIX = "budget "
PATH_SEPARATOR = " > "


def budget_path(line_name):
    """The functions a `budget ` line names, outermost first."""
    return line_name[len(BUDGET_PREFIX):].split(PATH_SEPARATOR)


def stack_prefixes(ceilings):
    """Every synchronous function's name a `stack ` or `budget ` line of `ceilings` names."""
    prefixes = []
    for _, name in ceilings:
        if name.startswith(STACK_PREFIX):
            prefixes.append(name[len(STACK_PREFIX):])
        elif name.startswith(BUDGET_PREFIX):
            prefixes.extend(budget_path(name))
    return prefixes


def judge_budget(budget, line_name, stack_sizes):
    """The row to print and the failures of one `budget ` line."""
    failures = []
    total = 0
    for name in budget_path(line_name):
        matches = sorted(function for function in stack_sizes if function.startswith(name))
        if not matches:
            failures.append(f"no synchronous function's name starts with `{name}`")
        elif len(matches) > 1:
            failures.append(f"{len(matches)} synchronous functions' names start with `{name}`: " + "; ".join(matches))
        else:
            total += stack_sizes[matches[0]]
    if failures:
        return f"   missing {budget:>6}  {line_name}", failures
    if total > budget:
        failures.append(f"the path `{line_name[len(BUDGET_PREFIX):]}` holds {total} bytes of stack frames, over its budget of {budget}")
    return f"{total:>10} {budget:>6}  {line_name}", failures


def judge(sizes, ceilings, stack_sizes=None):
    """The rows to print and the failures, one each for every line of `ceilings`; a line whose name starts with
    `stack ` is judged against `stack_sizes`."""
    rows, failures = [], []
    for ceiling, line_name in ceilings:
        if line_name.startswith(DEEPEST_PREFIX):
            continue
        if line_name.startswith(BUDGET_PREFIX):
            row, budget_failures = judge_budget(ceiling, line_name, stack_sizes or {})
            rows.append(row)
            failures.extend(budget_failures)
            continue
        is_stack = line_name.startswith(STACK_PREFIX)
        name = line_name[len(STACK_PREFIX):] if is_stack else line_name
        kind = "synchronous" if is_stack else "async"
        frame = "stack frame" if is_stack else "async frame"
        candidates = (stack_sizes or {}) if is_stack else sizes
        matches = sorted(function for function in candidates if function.startswith(name))
        if not matches:
            failures.append(f"no {kind} function's name starts with `{name}`")
            rows.append(f"   missing {ceiling:>6}  {line_name}")
        elif len(matches) > 1:
            failures.append(f"{len(matches)} {kind} functions' names start with `{name}`: " + "; ".join(matches))
            rows.append(f" ambiguous {ceiling:>6}  {line_name}")
        else:
            size = candidates[matches[0]]
            if size > ceiling:
                failures.append(f"`{name}` starts with a {size}-byte {frame}, over its ceiling of {ceiling}")
            rows.append(f"{size:>10} {ceiling:>6}  {line_name}")
    return rows, failures


EVERY_STACK_FRAME_CEILING = 64 * 1024
# How far under its ceiling a listed frame over EVERY_STACK_FRAME_CEILING may be before its line must be lowered.
OFFENDER_SLACK = 4096
GENERATOR_MODULES = ("SafeDICore.", "SafeDIToolLibrary.")
# x86-64's two encodings of `sub $N,%rsp`: a 32-bit and an 8-bit immediate.
STACK_POINTER_SUBTRACTION = re.compile(rb"\x48\x81\xec(....)|\x48\x83\xec(.)", re.DOTALL)
DEEPEST_PREFIX = "deepest "


def largest_subtraction(prologue):
    """The largest `sub $N,%rsp` among the bytes of `prologue`, the first bytes of an x86-64 function. Bytes of another
    instruction can read as one, so a caller checks a large answer against the disassembly."""
    largest = 0
    for match in STACK_POINTER_SUBTRACTION.finditer(prologue):
        value = struct.unpack("<i", match.group(1))[0] if match.group(1) else match.group(2)[0]
        if 0 < value < 1 << 24:
            largest = max(largest, value)
    return largest


def read_generator_functions(binary):
    """Every Swift function of `binary`, an x86-64 ELF file, whose demangled name names a generator module: its symbol
    with its demangled name and the stack frame its first bytes read as."""
    with open(binary, "rb") as file:
        header = file.read(20)
    if header[:4] != b"\x7fELF" or struct.unpack("<H", header[18:20])[0] != 62:
        raise SystemExit(f"{binary}: every function's stack frame is read from an x86-64 ELF file, which this is not")
    sections = []
    for line in subprocess.run(["readelf", "-SW", binary], capture_output=True, text=True, check=True).stdout.splitlines():
        fields = line.replace("[ ", "[").split()
        if len(fields) > 6 and fields[0].startswith("[") and fields[0] != "[Nr]":
            try:
                sections.append((int(fields[3], 16), int(fields[4], 16), int(fields[5], 16)))
            except ValueError:
                continue
    symbols = []
    for line in subprocess.run(["nm", "-S", "--defined-only", binary], capture_output=True, text=True, check=True).stdout.splitlines():
        fields = line.split()
        if len(fields) == 4 and fields[2] in ("t", "T") and fields[3].startswith("$s"):
            symbols.append((int(fields[0], 16), int(fields[1], 16), fields[3]))
    names = subprocess.run(["swift-demangle", "--compact"], input="\n".join(symbol for _, _, symbol in symbols), capture_output=True, text=True, check=True).stdout.splitlines()
    functions = {}
    with open(binary, "rb") as file:
        for (address, size, symbol), name in zip(symbols, names):
            if not any(module in name for module in GENERATOR_MODULES):
                continue
            for start, offset, section_size in sections:
                if start <= address < start + section_size:
                    file.seek(offset + address - start)
                    functions[symbol] = (name, largest_subtraction(file.read(min(size, 160))))
                    break
    # A frame large enough to matter is read again from the disassembly, where no other instruction's bytes pass for
    # a subtraction.
    for symbol, (name, frame) in functions.items():
        if frame >= EVERY_STACK_FRAME_CEILING // 4:
            disassembly = subprocess.run(["objdump", "-d", "--no-show-raw-insn", f"--disassemble={symbol}", binary], capture_output=True, text=True, check=True).stdout
            functions[symbol] = (name, prologue_stack_adjustment(disassembly))
    return functions


def path_name(name):
    """`name` as a `stack ` or `deepest ` line names it: without a specialization's prefix, and without the prefix of
    the part of an async function that runs between two suspensions."""
    name = re.sub(r"^\(\d+\) (?:await|suspend) resume partial function for ", "", name)
    while True:
        shorter = unspecialized(name)
        if shorter.startswith("generic specialization <") and "> of " in shorter:
            shorter = shorter[shorter.index("> of ") + len("> of "):]
        if shorter == name:
            return name
        name = shorter


def judge_every_stack_frame(functions, ceilings):
    """The failures of the rule that no generator function's stack frame is over EVERY_STACK_FRAME_CEILING unless a
    `stack ` line lists it, and that a listed frame over it only shrinks; with the rows of the listed ones."""
    listed = [(ceiling, name[len(STACK_PREFIX):]) for ceiling, name in ceilings if name.startswith(STACK_PREFIX)]
    largest = {}
    for name, frame in functions.values():
        function = path_name(name)
        largest[function] = max(frame, largest.get(function, 0))
    rows, failures = [], []
    for function in sorted(largest):
        if largest[function] > EVERY_STACK_FRAME_CEILING and not any(function.startswith(prefix) for _, prefix in listed):
            failures.append(
                f"`{function}` has a {largest[function]}-byte stack frame, over the {EVERY_STACK_FRAME_CEILING} every generator function is held to, and no `stack ` line lists it: "
                "hold its working state in a class (.claude/rules/generator-design.md)"
            )
            rows.append(f"{largest[function]:>10} {EVERY_STACK_FRAME_CEILING:>6}  unlisted: {function}")
    for ceiling, prefix in listed:
        frames = [frame for function, frame in largest.items() if function.startswith(prefix)]
        if ceiling > EVERY_STACK_FRAME_CEILING and frames and max(frames) + OFFENDER_SLACK <= ceiling:
            failures.append(f"`{prefix}` is listed at {ceiling}, over {EVERY_STACK_FRAME_CEILING}, and its frame is now {max(frames)}: lower its line, which only falls")
    return rows, failures


def read_direct_calls(binary, symbols):
    """For each of `symbols`, the others of them it calls or jumps to by name in `binary`'s disassembly."""
    calls = {symbol: set() for symbol in symbols}
    head = re.compile(r"^[0-9a-f]+ <(.+)>:$")
    transfer = re.compile(r"\s(?:call|jmp)\s+[0-9a-f]+ <([^>+]+)>$")
    current = None
    with subprocess.Popen(["objdump", "-d", "--no-show-raw-insn", "-j", ".text", binary], stdout=subprocess.PIPE, text=True) as process:
        for line in process.stdout:
            if not line.startswith(" "):
                match = head.match(line.rstrip())
                if match:
                    current = match.group(1) if match.group(1) in calls else None
            elif current is not None and ("call" in line or "jmp" in line):
                match = transfer.search(line.rstrip())
                if match and match.group(1) in calls and match.group(1) != current:
                    calls[current].add(match.group(1))
    if process.returncode != 0:
        raise SystemExit(f"objdump could not disassemble {binary}")
    return calls


def deepest_paths(frames, calls):
    """For each function of `frames`, the bytes of the deepest path of `calls` that starts at it, and that path as
    (bytes, functions) steps. Functions that call each other in a ring are one step, counted once: the sum of their
    frames, since one turn of the ring holds each. How often a ring turns is not something a binary says."""
    index, low, on_stack, stack, ring_of, rings = {}, {}, set(), [], {}, []
    for root in sorted(frames):
        if root in index:
            continue
        index[root] = low[root] = len(index)
        stack.append(root)
        on_stack.add(root)
        work = [(root, iter(sorted(calls.get(root, ()))))]
        while work:
            node, callees = work[-1]
            descended = False
            for callee in callees:
                if callee not in index:
                    index[callee] = low[callee] = len(index)
                    stack.append(callee)
                    on_stack.add(callee)
                    work.append((callee, iter(sorted(calls.get(callee, ())))))
                    descended = True
                    break
                elif callee in on_stack:
                    low[node] = min(low[node], index[callee])
            if descended:
                continue
            work.pop()
            if work:
                low[work[-1][0]] = min(low[work[-1][0]], low[node])
            if low[node] == index[node]:
                members = []
                while True:
                    member = stack.pop()
                    on_stack.discard(member)
                    ring_of[member] = len(rings)
                    members.append(member)
                    if member == node:
                        break
                rings.append(sorted(members))
    # A ring is numbered after every ring it calls, so one pass in order has each callee's answer ready.
    depth, following = [], []
    for number, members in enumerate(rings):
        deepest, next_ring = 0, None
        for member in members:
            for callee in sorted(calls.get(member, ())):
                other = ring_of[callee]
                if other != number and depth[other] > deepest:
                    deepest, next_ring = depth[other], other
        depth.append(sum(frames[member] for member in members) + deepest)
        following.append(next_ring)

    def path(function):
        steps, number = [], ring_of[function]
        while number is not None:
            steps.append((sum(frames[member] for member in rings[number]), rings[number]))
            number = following[number]
        return steps

    return {function: depth[ring_of[function]] for function in frames}, path


def judge_deepest(functions, calls, ceilings):
    """The rows and failures of every `deepest ` line: the deepest path of direct calls from a function whose name
    starts with the line's, against the line's bytes."""
    lines = [(ceiling, name[len(DEEPEST_PREFIX):]) for ceiling, name in ceilings if name.startswith(DEEPEST_PREFIX)]
    if not lines:
        return [], []
    frames = {symbol: frame for symbol, (_, frame) in functions.items()}
    depths, path = deepest_paths(frames, calls)
    rows, failures = [], []
    for ceiling, prefix in lines:
        starts = sorted((symbol for symbol, (name, _) in functions.items() if path_name(name).startswith(prefix)), key=lambda symbol: (-depths[symbol], symbol))
        if not starts:
            failures.append(f"no function's name starts with `{prefix}`")
            rows.append(f"   missing {ceiling:>6}  {DEEPEST_PREFIX}{prefix}")
            continue
        depth = depths[starts[0]]
        rows.append(f"{depth:>10} {ceiling:>6}  {DEEPEST_PREFIX}{prefix}")
        for step_bytes, members in path(starts[0]):
            largest = max(members, key=lambda member: (frames[member], member))
            ring = f" (a ring of {len(members)} functions, counted once)" if len(members) > 1 else ""
            rows.append(f"{step_bytes:>10}           {path_name(functions[largest][0])[:150]}{ring}")
        if depth > ceiling:
            failures.append(f"the deepest path of direct calls from `{prefix}` holds {depth} bytes of stack frames, over its budget of {ceiling}")
    return rows, failures


def self_test(directory):
    if os.path.exists(directory):
        raise SystemExit(f"{directory} exists; give a directory that does not")
    sizes = {"static M.T.small(of:) async -> ()": 100, "M.T.large() async throws -> ()": 900, "M.T.large(x:) async -> ()": 50}
    rows, failures = judge(sizes, [(100, "static M.T.small("), (800, "M.T.large()"), (10, "M.T.gone("), (10, "M.T.large(")])
    expected = [
        "`M.T.large()` starts with a 900-byte async frame, over its ceiling of 800",
        "no async function's name starts with `M.T.gone(`",
        "2 async functions' names start with `M.T.large(`: M.T.large() async throws -> (); M.T.large(x:) async -> ()",
    ]
    assert failures == expected, failures
    assert len(rows) == 4, rows
    rows, failures = judge(sizes, [(500, "stack M.T.copies("), (10, "stack M.T.gone(")], {"M.T.copies() -> ()": 600})
    assert failures == [
        "`M.T.copies(` starts with a 600-byte stack frame, over its ceiling of 500",
        "no synchronous function's name starts with `M.T.gone(`",
    ], failures
    rows, failures = judge({}, [(1000, "budget M.T.outer( > M.T.inner( > M.T.inner("), (2000, "budget M.T.outer( > M.T.inner("), (10, "budget M.T.gone(")], {"M.T.outer() -> ()": 400, "M.T.inner() -> ()": 350})
    assert failures == [
        "the path `M.T.outer( > M.T.inner( > M.T.inner(` holds 1100 bytes of stack frames, over its budget of 1000",
        "no synchronous function's name starts with `M.T.gone(`",
    ], failures
    assert rows[1].split()[0] == "750", rows
    assert stack_prefixes([(1, "stack M.a("), (2, "budget M.b( > M.c("), (3, "M.d(")]) == ["M.a(", "M.b(", "M.c("]
    assert prologue_stack_adjustment(" 10:\tpush   %rbp\n 11:\tmov    %rsp,%rbp\n 14:\tsub    $0xbd80,%rsp\n") == 0xBD80
    assert prologue_stack_adjustment(" 10:\tsub\tsp, sp, #0x1, lsl #12\n 14:\tsub\tsp, sp, #0x40\n") == 0x1040
    assert prologue_stack_adjustment(" 10:\tsub\tsp, sp, #64\n") == 64
    assert unspecialized("function signature specialization <Arg[2] = Dead> of static M.T.f(x:) async -> ()") == "static M.T.f(x:) async -> ()"
    assert unspecialized("specialized M.T.g() async -> ()") == "M.T.g() async -> ()"
    # `sub $0x28c68,%rsp` after two pushes; an 8-bit subtraction; bytes that hold no subtraction.
    assert largest_subtraction(b"\x55\x41\x57\x48\x81\xec\x68\x8c\x02\x00\x48\x89\xfb") == 0x28C68
    assert largest_subtraction(b"\x50\x48\x83\xec\x18\xc3") == 0x18
    assert largest_subtraction(b"\x55\x48\x89\xe5\xc3") == 0
    assert path_name("(2) await resume partial function for generic specialization <M.G> of function signature specialization <Arg[0] = Dead> of M.T.f() -> ()") == "M.T.f() -> ()"
    functions = {"a": ("M.T.small() -> ()", 100), "b": ("specialized M.T.large() -> ()", 70000), "c": ("M.T.large() -> ()", 300), "d": ("M.T.listed() -> ()", 90000)}
    rows, failures = judge_every_stack_frame(functions, [(92160, "stack M.T.listed(")])
    assert len(rows) == 1 and len(failures) == 1 and failures[0].startswith("`M.T.large() -> ()` has a 70000-byte stack frame, over the 65536"), failures
    assert judge_every_stack_frame(functions, [(92160, "stack M.T.listed("), (70656, "stack M.T.large(")]) == ([], [])
    rows, failures = judge_every_stack_frame(functions, [(131072, "stack M.T.listed("), (70656, "stack M.T.large(")])
    assert failures == ["`M.T.listed(` is listed at 131072, over 65536, and its frame is now 90000: lower its line, which only falls"], failures
    # a calls b and d; b and c call each other; c calls e. The ring of b and c is one step, counted once.
    frames = {"a": 10, "b": 200, "c": 30, "d": 220, "e": 5}
    depths, path = deepest_paths(frames, {"a": {"b", "d"}, "b": {"c"}, "c": {"b", "e"}})
    assert depths == {"a": 245, "b": 235, "c": 235, "d": 220, "e": 5}, depths
    assert path("a") == [(10, ["a"]), (230, ["b", "c"]), (5, ["e"])], path("a")
    functions = {symbol: (f"M.T.{symbol}() -> ()", frame) for symbol, frame in frames.items()}
    rows, failures = judge_deepest(functions, {"a": {"b", "d"}, "b": {"c"}, "c": {"b", "e"}}, [(240, "deepest M.T.a("), (240, "deepest M.T.d("), (1, "deepest M.T.gone(")])
    assert failures == ["the deepest path of direct calls from `M.T.a(` holds 245 bytes of stack frames, over its budget of 240", "no function's name starts with `M.T.gone(`"], failures
    assert rows[0] == "       245    240  deepest M.T.a(" and "a ring of 2 functions, counted once" in rows[2], rows
    assert judge(sizes, [(1, "deepest M.T.a(")]) == ([], [])
    os.makedirs(directory)
    try:
        ceilings_path = os.path.join(directory, "ceilings.txt")
        with open(ceilings_path, "w") as file:
            file.write("# A comment.\n\n12 M.f(\n")
        assert read_ceilings(ceilings_path) == [(12, "M.f(")]
        with open(ceilings_path, "w") as file:
            file.write("M.f(\n")
        try:
            read_ceilings(ceilings_path)
        except SystemExit as error:
            assert "expected a ceiling" in str(error), error
        else:
            raise AssertionError("a line without a ceiling was read")
        # A real binary: one async function holding a large value across its `await` has the larger frame.
        if shutil.which("swiftc"):
            source = os.path.join(directory, "frames.swift")
            with open(source, "w") as file:
                file.write(
                    "public func small() async -> Int { await Task.yield(); return 1 }\n"
                    "public func large() async -> Int {\n"
                    "  let values = (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16)\n"
                    "  await Task.yield()\n"
                    "  return values.0 + values.15\n"
                    "}\n"
                    "public struct Big { var values = [Int](repeating: 0, count: 1) ; var words: (Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int) = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0) }\n"
                    "@inline(never) public func adds(_ x: Int) -> Int { x + 1 }\n"
                    "@inline(never) public func copies(_ x: Int) -> Int {\n"
                    "  let big: Big? = x > 0 ? Big() : nil\n"
                    "  if let first = big, x > 1 { if let second = big, x > 2 { return first.words.0 + second.words.31 + x } }\n"
                    "  return big.map { $0.words.5 } ?? adds(x)\n"
                    "}\n"
                    "@main struct Main { static func main() async { print(await small() + large() + copies(3)) } }\n"
                )
            binary = os.path.join(directory, "frames")
            subprocess.run(["swiftc", "-Onone", "-parse-as-library", "-module-name", "Frames", source, "-o", binary], check=True)
            measured = read_frame_sizes(binary)
            small = measured["Frames.small() async -> Swift.Int"]
            large = measured["Frames.large() async -> Swift.Int"]
            assert 0 < small < large, (small, large)
            rows, failures = judge(measured, [(small, "Frames.small("), (small, "Frames.large(")])
            assert failures == [f"`Frames.large(` starts with a {large}-byte async frame, over its ceiling of {small}"], failures
            # A synchronous function that copies a large value into each of its branches has the larger stack frame.
            stack = read_stack_frame_sizes(binary, ["Frames.copies(", "Frames.adds("])
            assert 0 <= stack["Frames.adds(Swift.Int) -> Swift.Int"] < stack["Frames.copies(Swift.Int) -> Swift.Int"], stack
            # The same two from their bytes, with every function of the module, and the call between them.
            with open(binary, "rb") as file:
                machine = struct.unpack("<H", file.read(20)[18:20])[0]
            if machine == 62:
                global GENERATOR_MODULES
                modules, GENERATOR_MODULES = GENERATOR_MODULES, ("Frames.",)
                try:
                    functions = read_generator_functions(binary)
                finally:
                    GENERATOR_MODULES = modules
                by_name = {path_name(name): (symbol, frame) for symbol, (name, frame) in functions.items()}
                assert by_name["Frames.copies(Swift.Int) -> Swift.Int"][1] == stack["Frames.copies(Swift.Int) -> Swift.Int"], (by_name, stack)
                calls = read_direct_calls(binary, functions)
                assert by_name["Frames.adds(Swift.Int) -> Swift.Int"][0] in calls[by_name["Frames.copies(Swift.Int) -> Swift.Int"][0]], calls
        else:
            print("swiftc is not on PATH: the binary case was skipped", file=sys.stderr)
    finally:
        shutil.rmtree(directory)
    print("self-test passed")


def main():
    parser = argparse.ArgumentParser(add_help=True, usage=__doc__.splitlines()[0][len("Usage: "):])
    parser.add_argument("--self-test", metavar="DIRECTORY")
    parser.add_argument("--summary", metavar="FILE")
    parser.add_argument("binary", nargs="?")
    parser.add_argument("ceilings", nargs="?", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "async-frame-ceilings.txt"))
    arguments = parser.parse_args()
    if arguments.self_test:
        self_test(arguments.self_test)
        return 0
    if not arguments.binary:
        parser.error("give BINARY")
    ceilings = read_ceilings(arguments.ceilings)
    rows, failures = judge(read_frame_sizes(arguments.binary), ceilings, read_stack_frame_sizes(arguments.binary, stack_prefixes(ceilings)))
    try:
        functions = read_generator_functions(arguments.binary)
    except SystemExit as error:
        # A build for another machine: its listed frames are judged above, from the disassembly.
        print(f"warning: {error}; no frame but the listed ones was read", file=sys.stderr)
    else:
        every_rows, every_failures = judge_every_stack_frame(functions, ceilings)
        calls = read_direct_calls(arguments.binary, functions) if any(name.startswith(DEEPEST_PREFIX) for _, name in ceilings) else {}
        deepest_rows, deepest_failures = judge_deepest(functions, calls, ceilings)
        rows += every_rows + deepest_rows
        failures += every_failures + deepest_failures
        over = sum(1 for _, frame in functions.values() if frame > EVERY_STACK_FRAME_CEILING)
        print(f"{len(functions)} generator functions read; {over} with a stack frame over {EVERY_STACK_FRAME_CEILING} bytes")
    report = ["     bytes ceiling  function"] + rows
    print("\n".join(report))
    if arguments.summary:
        with open(arguments.summary, "a") as file:
            file.write("### Async and stack frame sizes\n\n```\n" + "\n".join(report) + "\n```\n")
    for failure in failures:
        print(f"error: {failure}", file=sys.stderr)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
