#!/usr/bin/env python3
"""dropped-kinds.py RUN_V_DIR...: every probe drawer-every-field.sh wrote, by override kind, probed and dropped, over
every graph directory under the given directories (each holds probes.txt, the probes both sides ran, and dropped.txt,
the probes 2.4.5's side could not compile). Exits 1 when a kind was written and dropped in every graph that wrote it,
so a kind of override can never again silently go unprobed (a builder parameter spelled as a value was dropped in all
1,818 graphs that had one, and lane 7's defect hid there). --self-test checks the classification on fixed lines."""
import os, re, sys

PROBE = re.compile(r'^_ = __probe\("(?P<root>[^"(]+)\.mock\((?P<inner>[^"]*)\)", showsMarks: true\) \{ (?P<call>.*) \}\s*$')


def argument_after(call, label):
    """The text after the last `label: ` in the call."""
    index = call.rfind(label + ": ")
    return call[index + len(label) + 2:] if index >= 0 else ""


def kinds(line):
    """The kinds of one probe line: the writer's `// kind:` tags (drawn from each parameter's type), or, for a line an
    older writer wrote, the kinds read from its spelling (which cannot tell a builder spelled as a value)."""
    if " // kind: " in line: return [kind.strip() for kind in line.rsplit(" // kind: ", 1)[1].split(",") if kind.strip()]
    match = PROBE.match(line.strip())
    if not match: return []
    inner, call = match["inner"], match["call"]
    found = []
    # A required parameter that takes a closure: every probe of that mock passes it, so a misspelling drops them all.
    head = call[call.find(".mock(") + 6:]
    if inner == "" and re.search(r"\w+: \{", head): found.append("mock() with a required closure parameter")
    if inner == "": found.append("mock() with no override")
    elif inner == "every field": found.append("every field")
    elif inner.startswith("flat."):
        label = inner[len("flat."):]
        if label == "defaultStamp": found.append("flat defaultStamp")
        elif argument_after(call, label).startswith("{"): found.append("flat closure parameter (a builder)")
        else: found.append("flat value parameter")
    else:
        last = inner.split(".")[-1]
        if last == "safeDIBuilder": found.append("override safeDIBuilder")
        elif last == "defaultStamp": found.append("override defaultStamp")
        elif argument_after(call, last).startswith("{"): found.append("override field (closure)")
        else: found.append("override field (value)")
        if inner.count(".") >= 1: found.append("override nested " + ("closure" if argument_after(call, last).startswith("{") else "value"))
    return found


def tally(directories):
    probed, dropped, graphs_written, graphs_probed = {}, {}, {}, {}
    skipped = []
    for directory in directories:
        for graph in sorted(os.listdir(directory)):
            path = os.path.join(directory, graph)
            if not os.path.isfile(os.path.join(path, "probes.txt")): continue
            seen_written, seen_probed = set(), set()
            raw = os.path.join(path, "probes.raw")
            if os.path.isfile(raw): skipped += [f"{graph}: {line[len('// skipped: '):].strip()}" for line in open(raw, errors="replace") if line.startswith("// skipped: ")]
            for name, counter in (("probes.txt", probed), ("dropped.txt", dropped)):
                file = os.path.join(path, name)
                if not os.path.isfile(file): continue
                for line in open(file, errors="replace"):
                    for kind in kinds(line):
                        counter[kind] = counter.get(kind, 0) + 1
                        seen_written.add(kind)
                        if name == "probes.txt": seen_probed.add(kind)
            for kind in seen_written: graphs_written[kind] = graphs_written.get(kind, 0) + 1
            for kind in seen_probed: graphs_probed[kind] = graphs_probed.get(kind, 0) + 1
    return probed, dropped, graphs_written, graphs_probed, skipped


def report(directories):
    probed, dropped, graphs_written, graphs_probed, skipped = tally(directories)
    for line in skipped[:20]: print("not written: " + line)
    if skipped: print(f"probes not written, a parameter or field the writer cannot spell: {len(skipped)} (listed above, 20 at most)")
    never = []
    print(f"{'probed':>8} {'dropped':>8} {'graphs':>7} {'probed in':>9}  kind")
    for kind in sorted(set(probed) | set(dropped), key=lambda k: (-dropped.get(k, 0), k)):
        p, d = probed.get(kind, 0), dropped.get(kind, 0)
        mark = ""
        if p == 0 and d > 0: mark = "   NEVER PROBED"; never.append(kind)
        print(f"{p:>8} {d:>8} {graphs_written.get(kind, 0):>7} {graphs_probed.get(kind, 0):>9}  {kind}{mark}")
    if never:
        print(f"FAIL: {len(never)} kind(s) written and dropped in every graph: {', '.join(never)}")
        return 1
    print("every kind written was probed in at least one graph")
    return 0


def self_test():
    cases = {
        '_ = __probe("A.mock()", showsMarks: true) { A.mock() }': ["mock() with no override"],
        '_ = __probe("P.mock()", showsMarks: true) { P.mock(apiBuilder: { __mark(__ProbeApi(), "apiBuilder") }) }': ["mock() with a required closure parameter", "mock() with no override"],
        '_ = __probe("H.mock(flat.apiSendableBuilder)", showsMarks: true) { H.mock(apiSendableBuilder: { __mark(__ProbeApi(), "flat.apiSendableBuilder") }) }': ["flat closure parameter (a builder)"],
        '_ = __probe("H.mock(flat.apiSendableBuilder)", showsMarks: true) { H.mock(apiSendableBuilder: __mark(__ProbeApi(), "flat.apiSendableBuilder")) }': ["flat value parameter"],
        '_ = __probe("H.mock(flat.defaultStamp)", showsMarks: true) { H.mock(defaultStamp: __mark(DefaultStamp(), "flat.defaultStamp")) }': ["flat defaultStamp"],
        '_ = __probe("H.mock(every field)", showsMarks: true) { H.mock(x: 1) }': ["every field"],
        '_ = __probe("H.mock(t1Builder.safeDIBuilder)", showsMarks: true) { H.mock(safeDIOverrides: .init(t1Builder: .init(safeDIBuilder: { a0 in T1(a0) }))) }': ["override safeDIBuilder", "override nested closure"],
        '_ = __probe("H.mock(plug)", showsMarks: true) { H.mock(safeDIOverrides: .init(plug: __mark(Plug(), "plug"))) }': ["override field (value)"],
        'not a probe': [],
        '_ = __probe("P.mock()", showsMarks: true) { P.mock(apiBuilder: __mark(__ProbeApi(), "apiBuilder")) } // kind: mock() with no override, required closure parameter': ["mock() with no override", "required closure parameter"],
        '_ = __probe("H.mock(flat.apiBuilder)", showsMarks: true) { H.mock(apiBuilder: __mark(__ProbeApi(), "x")) } // kind: flat closure parameter': ["flat closure parameter"],
    }
    failures = [(line, kinds(line), want) for line, want in cases.items() if kinds(line) != want]
    for line, got, want in failures: print(f"self-test: {line!r}: {got} != {want}")
    print("self-test " + ("FAILED" if failures else "passed"))
    return 1 if failures else 0


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]: sys.exit(self_test())
    sys.exit(report(sys.argv[1:]))
