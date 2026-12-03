#!/usr/bin/env python3
"""verdict.py [--expect KIND,...] [--stamps serial[,creation]] RUN_V_DIR...: one value-harness result, which reads RED
whenever it measured nothing. It prints how many probes it counted per override kind and per stamp kind, and reads RED
when an expected kind or stamp kind counted 0, when a kind was dropped in every graph, when a probe's walk differs,
when counts.py flags a graph (extra or missing default evaluations, another kept order), or, with `creation`, when
creation-order.py finds a probe whose values are made in another order. Three checks measured nothing and still read
green on 2026-12-02 (flat builders, closures returning nested overrides, gen2's stamps); this is the rule that ends it.
Exit 0 only on GREEN."""
import argparse, importlib.util, os, re, subprocess, sys

here = os.path.dirname(os.path.abspath(__file__))


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec); spec.loader.exec_module(module)
    return module


kinds_module = load("dropped_kinds", os.path.join(here, "drawer2", "dropped-kinds.py"))
order_module = load("creation_order", os.path.join(here, "creation-order.py"))
BASE_KINDS = ["mock() with no override", "every field", "override safeDIBuilder", "override defaultStamp", "flat defaultStamp"]


HANDOFF = re.compile(r"(?:safeDIOverrides|__safeDI_entered): (__safeDI_entered\.)?")
WRAPPER = re.compile(r"(?:let \w+ = )?((?:Sendable)?(?:Erased)?Instantiator|(?:Sendable)?LazilyInstantiated)\b")


def handoff_forms(directories):
    """Counts, over the ON side's generated mocks, each call that hands a child its configuration, by the wrapper on the
    line before (or `value`) and whether it reads an entered place."""
    forms = {}
    for directory in directories:
        keep = os.path.join(os.path.dirname(os.path.abspath(directory)), "k")
        if not os.path.isdir(keep): continue
        for graph in sorted(os.listdir(directory)):
            on = os.path.join(keep, graph, "on")
            if not os.path.isdir(on): continue
            for name in sorted(os.listdir(on)):
                if not name.endswith(".out.swift"): continue
                lines = open(os.path.join(on, name), errors="replace").read().split("\n")
                # an override hoisted out of a `@Sendable` function into a local read from the places entered
                hoisted = set(re.findall(r"let (__safeDI_\w+__safeDIBuilder) = [^\n]*__safeDI_entered", "\n".join(lines)))
                for index, line in enumerate(lines):
                    if not re.search(r"__safeDI_\w+\((?:[^()]*, )?(?:safeDIOverrides|__safeDI_entered): ", line): continue
                    wrapper = WRAPPER.match(lines[index - 1].strip()) if index else None
                    form = (wrapper.group(1) if wrapper else "value") + ("/entered" if "__safeDI_entered" in line.split("(", 1)[1] or any(h in line for h in hoisted) else "/plain")
                    forms[form] = forms.get(form, 0) + 1
    return forms


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--expect", default="", help="override kinds that must be probed, beyond the base kinds")
    parser.add_argument("--stamps", default="serial", help="stamp kinds that must be printed: serial, creation")
    parser.add_argument("--unstamped", action="store_true", help="a run without stamp.py: no defaultStamp kinds expected")
    parser.add_argument("--forms", default="", help="hand-off forms that must occur in the ON side's generated mocks, as WRAPPER/entered")
    parser.add_argument("directories", nargs="+")
    options = parser.parse_args()
    base = [k for k in BASE_KINDS if not (options.unstamped and "defaultStamp" in k)]
    expected = base + [k for k in options.expect.split(",") if k]
    stamps = [s for s in options.stamps.split(",") if s]
    red = []

    probed, dropped, graphs_written, graphs_probed, skipped = kinds_module.tally(options.directories)
    print(f"{'probed':>8} {'dropped':>8}  override kind")
    for kind in sorted(set(probed) | set(dropped) | set(expected)):
        p, d = probed.get(kind, 0), dropped.get(kind, 0)
        flag = ""
        if p == 0 and (kind in expected or d > 0): flag = "   RED: 0 probed"; red.append(f"0 probes of {kind}")
        print(f"{p:>8} {d:>8}  {kind}{flag}")
    if skipped: print(f"not written (the writer cannot spell them): {len(skipped)}")

    graphs = differing = 0
    stamp_counts = {"serial": 0, "creation": 0}
    counts_flagged, order_flagged = [], []
    for directory in options.directories:
        for graph in sorted(os.listdir(directory)):
            path = os.path.join(directory, graph)
            off, on = os.path.join(path, "b-off", "out.txt"), os.path.join(path, "b-on", "out.txt")
            if not (os.path.isfile(off) and os.path.isfile(on)): continue
            graphs += 1
            if os.path.isfile(os.path.join(path, "differ.txt")) and os.path.getsize(os.path.join(path, "differ.txt")):
                differing += 1
            for block in open(off, errors="replace").read().split("\n\n"):
                if re.search(r"serial: Swift\.Int \d+$", block, re.M): stamp_counts["serial"] += 1
                if re.search(r"(creationStep|differentialValueCreationStamp): Swift\.Int", block): stamp_counts["creation"] += 1
            report = subprocess.run([sys.executable, os.path.join(here, "counts.py"), path], capture_output=True, text=True).stdout.strip().split("\n")
            if len(report) > 1 or not report[0].endswith("lines: 0"): counts_flagged.append(f"{graph}: {report[-1].strip()[:200]}")
            if "creation" in stamps:
                result = order_module.compare(path)
                if result: order_flagged.append(f"{graph}: {len(result)} probes, first {result[0][0]}")
    print(f"graphs compared: {graphs}")
    # How each child's configuration is handed on, read from the ON side's generated mocks (RUN_DIR/k/GRAPH/on, beside
    # RUN_DIR/v): by the wrapper that builds the child, from an entered place or not. A form no graph generates was never
    # probed, as `SendableInstantiator/entered` was not when #1209 handed it `isLeftOut ? nil : nil` (LPB, 2026-12-02).
    forms = handoff_forms(options.directories)
    for form in sorted(set(forms) | set(f for f in options.forms.split(",") if f)):
        flag = "   RED: 0 generated" if forms.get(form, 0) == 0 else ""
        if flag: red.append(f"0 hand-offs of {form}")
        print(f"{forms.get(form, 0):>8} hand-offs {form}{flag}")
    for stamp in ["serial", "creation"]:
        count = stamp_counts[stamp]
        flag = "   RED: 0 counted" if stamp in stamps and count == 0 else ""
        if flag: red.append(f"0 probes printing {stamp} stamps")
        print(f"{count:>8} probes printing {stamp} stamps{'' if stamp in stamps else ' (not required)'}{flag}")
    if graphs == 0: red.append("0 graphs compared")
    if differing: red.append(f"{differing} graphs whose walks differ")
    if counts_flagged: red.append(f"{len(counts_flagged)} graphs with other default evaluations or kept order")
    if order_flagged: red.append(f"{len(order_flagged)} graphs whose values are made in another order")
    for line in (counts_flagged + order_flagged)[:20]: print("  " + line)
    print("VERDICT: " + ("RED (" + "; ".join(red) + ")" if red else "GREEN"))
    return 1 if red else 0


if __name__ == "__main__":
    sys.exit(main())
