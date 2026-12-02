#!/usr/bin/env python3
"""outside-debug.py IN OUT
Writes to OUT the lines of the generated file IN that are outside every `#if DEBUG` branch, without blank lines: the
production text of a file that also holds mocks. An `#else` or `#elseif` branch of an `#if DEBUG` is outside it, and
every branch nested in a DEBUG branch is inside. gate.sh's production mode compares and reads this text, so that a
difference in mock text alone does not keep a graph as a DIFF there; its mocks mode judges mock text."""
import sys


def outside_debug(text):
    kept = []
    # One frame per open `#if`: [the enclosing branch is inside DEBUG, this branch is inside DEBUG, its `#if` was kept].
    frames = []
    for line in text.split("\n"):
        stripped = line.strip()
        inside = bool(frames) and frames[-1][1]
        if stripped.startswith("#if"):
            now_inside = inside or stripped == "#if DEBUG"
            frames.append([inside, now_inside, not now_inside])
            if not now_inside:
                kept.append(line)
        elif stripped.startswith(("#else", "#elseif")) and frames:
            frames[-1][1] = frames[-1][0]
            if frames[-1][2]:
                kept.append(line)
        elif stripped.startswith("#endif") and frames:
            if frames.pop()[2]:
                kept.append(line)
        elif not inside:
            kept.append(line)
    return "\n".join(line for line in kept if line.strip()) + "\n"


if __name__ == "__main__":
    with open(sys.argv[1], errors="surrogateescape") as source:
        result = outside_debug(source.read())
    with open(sys.argv[2], "w", errors="surrogateescape") as destination:
        destination.write(result)
