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


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--expect", default="", help="override kinds that must be probed, beyond the base kinds")
    parser.add_argument("--stamps", default="serial", help="stamp kinds that must be printed: serial, creation")
    parser.add_argument("--unstamped", action="store_true", help="a run without stamp.py: no defaultStamp kinds expected")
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
