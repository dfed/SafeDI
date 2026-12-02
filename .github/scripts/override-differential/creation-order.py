#!/usr/bin/env python3
"""creation-order.py GRAPH_V_DIR...: the creation-order rerun's verdict per graph. With DRAWER_CREATION_STEPS=1 every
stamped value prints the step its initializer ran at, from one counter for the whole program, so one value made early
moves every later step. Each probe's steps are renumbered by rank within that probe, and serial lines (the counted
defaults, which counts.py judges) are left out, so a probe differs only when its values are made in another order.
Prints, per graph, the probes that differ and the first differing line of the first; `--self-test` checks the
renumbering."""
import re, sys, os

STEP = re.compile(r"(creationStep|differentialValueCreationStamp): Swift\.Int (-?\d+)$")


def blocks(path):
    out = []
    for block in open(path, errors="replace").read().split("\n\n"):
        if block.strip(): out.append(block.split("\n"))
    return out


def normalized(lines):
    """A probe's lines with each step replaced by its rank among the probe's steps, and serial lines left out."""
    steps = sorted({int(m.group(2)) for line in lines for m in [STEP.search(line)] if m})
    rank = {step: index + 1 for index, step in enumerate(steps)}
    result = []
    for line in lines:
        if re.search(r"serial: Swift\.Int \d+$", line): continue
        m = STEP.search(line)
        result.append(line[:m.start(2)] + f"#{rank[int(m.group(2))]}" if m else line)
    return result


def compare(directory):
    off_path, on_path = f"{directory}/b-off/out.txt", f"{directory}/b-on/out.txt"
    if not (os.path.isfile(off_path) and os.path.isfile(on_path)): return None
    off, on = blocks(off_path), blocks(on_path)
    differing = []
    for index, block in enumerate(off):
        other = on[index] if index < len(on) else []
        a, b = normalized(block), normalized(other)
        if a != b:
            first = next((f"{x!r} / {y!r}" for x, y in zip(a, b) if x != y), f"lengths {len(a)} / {len(b)}")
            differing.append((block[0], first))
    if len(on) != len(off): differing.append(("probe count", f"{len(off)} / {len(on)}"))
    return differing


def self_test():
    a = ["P.mock(): <1> P", "  creationStep: Swift.Int 7", "  serial: Swift.Int 3", "  x: <2> X", "    creationStep: Swift.Int 5"]
    b = ["P.mock(): <1> P", "  creationStep: Swift.Int 9", "  serial: Swift.Int 4", "  x: <2> X", "    creationStep: Swift.Int 8"]
    c = ["P.mock(): <1> P", "  creationStep: Swift.Int 5", "  serial: Swift.Int 4", "  x: <2> X", "    creationStep: Swift.Int 8"]
    ok = normalized(a) == normalized(b) and normalized(a) != normalized(c)
    print("self-test " + ("passed" if ok else "FAILED"))
    return 0 if ok else 1


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]: sys.exit(self_test())
    total = 0
    for root in sys.argv[1:]:
        for graph in sorted(os.listdir(root)):
            result = compare(os.path.join(root, graph))
            if result is None: continue
            total += 1
            if result:
                print(f"{graph}: {len(result)} probes made in another order; first {result[0][0]}: {result[0][1][:300]}")
    print(f"graphs compared: {total}")
