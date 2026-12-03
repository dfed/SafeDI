#!/usr/bin/env python3
"""Usage: perf-watch.py [--before EARLIER_REPORT] [--worse RATIO] REPORT
       perf-watch.py [--before-commit SHA] [--worse RATIO] [--repository OWNER/NAME] --commit SHA
       perf-watch.py --self-test

Reads the report "Check Generate Time on Linux" writes (Scripts/generate-time-check.py's summary, which CI uploads
as the artifact `timing-comment-generate-time` and posts in the pull request's timing comment) and prints, as
Markdown, every row over its limit with its ratio and its limit, and, given an earlier report, how each such row's
ratio moved since and every other row whose ratio rose to RATIO (default 1.05) times the earlier one or more. A
growth row's instruction count (the report `--growth-instructions` writes, in the same artifact) is read as one more
measure of the row.
A measure over its limit fails no check, so that a change is not answered by a commit that moves a limit and a run
of every check again; this is how such a row is seen, compared with the run before, and given to whoever fixes it.

With `--commit`, the report is the artifact of the newest CI run of that commit that has one, fetched with `gh api`
(`--before-commit` names the earlier commit the same way). Exits 0 when no row is over a limit and none is worse, 1
when one is, and 2 when a report cannot be read: a report with no row in it is an error, never a clean result."""
import io
import json
import re
import subprocess
import sys
import zipfile

ARTIFACT = "timing-comment-generate-time"

# What a finding's sentence says, and the measure it is of. The first that matches names it.
FINDING_MEASURES = (
    ("took {} times as long as the base tool", "wall time"),
    ("peak memory with one allocator arena", "peak memory with one arena"),
    ("times the base tool's peak memory", "peak memory"),
    ("`.safedi` file is", "`.safedi` size"),
    ("times as long as at", "growth: wall time"),
    ("times the peak memory it needed at", "growth: peak memory"),
    ("wrote `.safedi` files", "growth: `.safedi` size"),
    ("times the code it generated at", "growth: generated code"),
    ("times the instructions it executed at", "growth: instructions"),
)
GROWTH_MEASURES = ("growth: wall time", "growth: peak memory", "growth: `.safedi` size", "growth: generated code")


def cells_of(line):
    return [cell.strip() for cell in line.strip().strip("|").split("|")]


def number(text):
    found = re.search(r"\d+(?:\.\d+)?", text)
    return float(found.group(0)) if found else None


def read_report(text):
    """Returns (the ratio of every (row, measure) in the tables, the findings as (row, measure, ratio, limit, fails,
    sentence)). Only the first report of `text` is read: the comparison with the base, which the file starts with."""
    ratios = {}
    findings = []
    table = None
    reports = 0
    reported = False
    instructions = False
    for line in text.splitlines():
        if line.startswith("**`generate`, head against "):
            reports += 1
            reported = False
            instructions = False
        elif line.startswith("**`generate` growth by instructions"):
            # The head tool's instruction counts, a report of their own after the comparisons: read wherever it is.
            instructions = True
            reported = False
        if reports != 1 and not instructions:
            continue
        if line.startswith(("Reported and not failed:", "Over the limit, reported and not failed:")):
            reported = True
        elif line.startswith("- "):
            sentence = line[2:]
            row = sentence.split(": ", 1)[0]
            measure = next((name for phrase, name in FINDING_MEASURES if all(part in sentence for part in phrase.split("{}"))), None)
            ratio = re.search(r"(\d+(?:\.\d+)?) times", sentence)
            limit = re.search(r"the limit is (\d+(?:\.\d+)?)", sentence)
            module = re.search(r"module (\S+?)'s `\.safedi` file", sentence)
            if module:
                row = f"{row} / {module.group(1)}"
            findings.append((row, measure, float(ratio.group(1)) if ratio and measure else None, float(limit.group(1)) if limit and measure else None, not reported, sentence))
        elif line.startswith("| Shape | Runs |"):
            table = "shapes"
        elif line.startswith("| Shape | Module |"):
            table = "sizes"
        elif line.startswith("| Row | Layers | Instructions"):
            table = "instructions"
        elif line.startswith("| Row | Layers |"):
            table = "growth"
        elif not line.startswith("|"):
            table = None
        elif table and not line.startswith("|---"):
            cells = cells_of(line)
            if table == "shapes" and len(cells) >= 8:
                ratios[(cells[0], "wall time")] = number(cells[4])
                ratios[(cells[0], "peak memory")] = number(cells[7])
                one_arena = re.search(r"with one arena .*?, (\d+(?:\.\d+)?)(?:,|$)", cells[7])
                if one_arena:
                    ratios[(cells[0], "peak memory with one arena")] = float(one_arena.group(1))
            elif table == "sizes" and len(cells) >= 5:
                ratios[(f"{cells[0]} / {cells[1]}", "`.safedi` size")] = number(cells[4])
            elif table == "instructions" and len(cells) >= 5:
                ratios[(cells[0], "growth: instructions")] = number(cells[4])
            elif table == "growth" and len(cells) >= 6:
                for measure, cell in zip(GROWTH_MEASURES, cells[2:6]):
                    ratio = re.search(r", (\d+(?:\.\d+)?)(?: \(limit|$)", cell)
                    if ratio:
                        ratios[(cells[0], measure)] = float(ratio.group(1))
    return {key: value for key, value in ratios.items() if value is not None}, findings


def watch(text, before_text=None, worse=1.05, name="this run", before_name="the earlier run"):
    """Returns (the Markdown, whether a row is over its limit or worse)."""
    ratios, findings = read_report(text)
    if not ratios:
        raise ValueError(f"the report of {name} has no row in it")
    before = read_report(before_text)[0] if before_text is not None else None
    if before_text is not None and not before:
        raise ValueError(f"the report of {before_name} has no row in it")

    def moved(key, ratio):
        if before is None:
            return "no earlier run given"
        elif key not in before:
            return f"not in {before_name}"
        else:
            return f"{before[key]:.2f} in {before_name}, {ratio - before[key]:+.2f}"

    lines = [f"## Performance rows of {name}", ""]
    over = [finding for finding in findings if finding[1]]
    other = [finding for finding in findings if not finding[1]]
    lines += [f"{len(over)} row(s) over a limit, of {len(ratios)} measured.", ""]
    if over:
        lines += ["| Row | Measure | Ratio | Limit | Since the earlier run | Fails the check |", "|---|---|---|---|---|---|"]
        for row, measure, ratio, limit, fails, _ in sorted(over):
            lines.append(f"| {row} | {measure} | {ratio:.2f} | {limit:g} | {moved((row, measure), ratio)} | {'yes' if fails else 'no, reported'} |")
        lines.append("")
    if other:
        lines += ["Findings that are no measure, which fail the check:", ""] + [f"- {finding[5]}" for finding in other] + [""]
    worsened = []
    if before is not None:
        listed = {(finding[0], finding[1]) for finding in over}
        worsened = sorted((key, before[key], ratio) for key, ratio in ratios.items() if key in before and key not in listed and before[key] > 0 and ratio / before[key] >= worse and ratio - before[key] >= 0.05)
        lines += [f"{len(worsened)} other row(s) whose ratio rose to {worse:g} times that of {before_name}, or more, and by 0.05 or more.", ""]
        if worsened:
            lines += ["| Row | Measure | Ratio | Earlier | Change |", "|---|---|---|---|---|"]
            lines += [f"| {key[0]} | {key[1]} | {ratio:.2f} | {earlier:.2f} | {ratio - earlier:+.2f} |" for key, earlier, ratio in worsened]
            lines.append("")
    return "\n".join(lines), bool(over or other or worsened)


def gh(*arguments, binary=False):
    result = subprocess.run(["gh", "api", *arguments], capture_output=True)
    if result.returncode != 0:
        raise ValueError(f"gh api {' '.join(arguments)} failed: {result.stderr.decode(errors='replace').strip()[:300]}")
    return result.stdout if binary else result.stdout.decode()


def report_of_commit(repository, commit):
    """The Markdown files, in name order, of the artifact of the newest run of `commit` that has one: the comparison
    with the base first, and after it the head tool's instruction counts where the run counted them."""
    runs = json.loads(gh(f"repos/{repository}/actions/runs?head_sha={commit}&per_page=100"))["workflow_runs"]
    for run in sorted(runs, key=lambda run: run["created_at"], reverse=True):
        artifacts = json.loads(gh(f"repos/{repository}/actions/runs/{run['id']}/artifacts?per_page=100"))["artifacts"]
        for artifact in artifacts:
            if artifact["name"] == ARTIFACT and not artifact["expired"]:
                archive = zipfile.ZipFile(io.BytesIO(gh(f"repos/{repository}/actions/artifacts/{artifact['id']}/zip", binary=True)))
                names = sorted(name for name in archive.namelist() if name.endswith(".md"))
                if names:
                    return "\n".join(archive.read(name).decode(errors="replace") for name in names), f"{commit[:9]} (run {run['id']})"
    raise ValueError(f"no run of {commit} has a `{ARTIFACT}` artifact: has \"Check Generate Time on Linux\" finished there, within the artifact's 30 days?")


SAMPLE = """**`generate`, head against base: 1 failure(s), and 3 finding(s) reported and not failed.**

- E16-seam: the head tool did not generate it: refused

Reported and not failed:

- S12-mocks: `generate` needed 1.28 times the base tool's peak memory with one allocator arena (200.4 MB against 156.0 MB, median of 5); the limit is 1.1
- M: module Root's `.safedi` file is 2.50 times the base tool's (25000 bytes against 10000); the limit is 2
- K: at 6 layers `generate` took 6.62 times as long as at 4 layers (1.000 s against 0.151 s); the limit is 6.5, and the graph has 1.50 times the layers

<details><summary>Every shape and row</summary>

| Shape | Runs | Base wall / CPU | Head wall / CPU | Head / base (wall) | Base peak | Head peak | Head / base (peak) | Generated code | Verdict |
|---|---|---|---|---|---|---|---|---|---|
| S12-mocks | 5, and 5 with one arena | 1.000 s / 1.000 s | 1.200 s / 1.200 s | 1.20 | 150.0 MB | 190.0 MB | 1.27; with one arena 156.0 MB and 200.4 MB, 1.28, the figure compared | identical | **memory over the limit** |
| S16 | 5 | 1.000 s / 1.000 s | 1.100 s / 1.100 s | 1.10 | 100.0 MB | 100.0 MB | 1.00 | identical | within the limits |

| Shape | Module | Base bytes | Head bytes | Head / base | Verdict |
|---|---|---|---|---|---|
| M | Root | 10000 | 25000 | 2.50 | **over the limit** |

| Row | Layers | Wall: fewer layers, more, ratio | Peak memory | `.safedi` bytes | Generated code | Verdict |
|---|---|---|---|---|---|---|
| K | 4 and 6 | 0.151 s, 1.000 s, 6.62 (limit 6.5) | 10.0 MB, 12.0 MB, 1.20 | 100 bytes, 150 bytes, 1.50 | 1000 bytes, 1500 bytes, 1.50 | **time over the limit** |

</details>

**`generate`, head against 2.4.5: 0 failure(s), and 1 finding(s) reported and not failed.**

Reported and not failed:

- S16: `generate` took 9.00 times as long as the base tool (9.000 s against 1.000 s, median wall of 3); the limit is 2

**`generate` growth by instructions, head tool: 0 failure(s), 1 row(s) over the limit reported.**

Over the limit, reported and not failed:

- K: at 6 layers `generate` executed 7.250 times the instructions it executed at 4 layers (7250000000 against 1000000000); the limit is 6.5, and the graph has 1.50 times the layers

<details><summary>Every row</summary>

| Row | Layers | Instructions: fewer layers | More layers | Ratio | Verdict |
|---|---|---|---|---|---|
| K | 4 and 6 | 1000000000 | 7250000000 | 7.250 (limit 6.5) | **over the limit** |

</details>
"""


def self_test():
    failures = []
    ratios, findings = read_report(SAMPLE)
    expected = {("S12-mocks", "wall time"): 1.2, ("S12-mocks", "peak memory"): 1.27, ("S12-mocks", "peak memory with one arena"): 1.28, ("S16", "wall time"): 1.1, ("S16", "peak memory"): 1.0,
                ("M / Root", "`.safedi` size"): 2.5, ("K", "growth: wall time"): 6.62, ("K", "growth: peak memory"): 1.2, ("K", "growth: `.safedi` size"): 1.5, ("K", "growth: generated code"): 1.5, ("K", "growth: instructions"): 7.25}
    if ratios != expected:
        failures.append(f"the sample's tables read as {ratios}")
    read = [finding[:5] for finding in findings]
    if read != [("E16-seam", None, None, None, True), ("S12-mocks", "peak memory with one arena", 1.28, 1.1, False), ("M / Root", "`.safedi` size", 2.5, 2.0, False), ("K", "growth: wall time", 6.62, 6.5, False), ("K", "growth: instructions", 7.25, 6.5, False)]:
        failures.append(f"the sample's findings read as {read}: the second report's are not the base comparison's")
    earlier = SAMPLE.replace("1.200 s / 1.200 s | 1.20 |", "1.000 s / 1.000 s | 1.00 |").replace("200.4 MB, 1.28, the", "170.0 MB, 1.09, the")
    text, found = watch(SAMPLE, earlier)
    for line in ("4 row(s) over a limit, of 11 measured.", "| K | growth: instructions | 7.25 | 6.5 | 7.25 in the earlier run, +0.00 | no, reported |", "| S12-mocks | peak memory with one arena | 1.28 | 1.1 | 1.09 in the earlier run, +0.19 | no, reported |", "| K | growth: wall time | 6.62 | 6.5 | 6.62 in the earlier run, +0.00 | no, reported |",
                 "- E16-seam: the head tool did not generate it: refused", "1 other row(s) whose ratio rose", "| S12-mocks | wall time | 1.20 | 1.00 | +0.20 |"):
        if line not in text:
            failures.append(f"the sample against an earlier run lacks {line!r} in {text!r}")
    clean = SAMPLE.split("**`generate`, head against 2.4.5")[0]
    clean = "\n".join(line for line in clean.splitlines() if not line.startswith("- ")).replace("1 failure(s), and 3 finding(s) reported and not failed", "0 failure(s)")
    if not found or watch(clean, clean)[1] or "no earlier run given" not in watch(SAMPLE)[0]:
        failures.append("a report with rows over a limit must be found so, one with none compared with itself must not, and one alone says no earlier run was given")
    try:
        watch("nothing measured\n")
        failures.append("a report with no row in it was read as clean")
    except ValueError:
        pass
    for failure in failures:
        print(f"- {failure}")
    print("self-test " + ("failed" if failures else "passed"))
    return 1 if failures else 0


def main(arguments):
    options = {"--before": None, "--before-commit": None, "--commit": None, "--worse": "1.05", "--repository": "dfed/SafeDI"}
    positional = []
    while arguments:
        argument = arguments.pop(0)
        if argument == "--self-test":
            return self_test()
        elif argument in options and arguments:
            options[argument] = arguments.pop(0)
        else:
            positional.append(argument)
    if (len(positional) == 1) == bool(options["--commit"]) or any(argument.startswith("--") for argument in positional):
        print(__doc__, file=sys.stderr)
        return 2
    try:
        if options["--commit"]:
            text, name = report_of_commit(options["--repository"], options["--commit"])
        else:
            with open(positional[0], errors="replace") as handle:
                text, name = handle.read(), positional[0]
        before_text, before_name = None, "the earlier run"
        if options["--before-commit"]:
            before_text, before_name = report_of_commit(options["--repository"], options["--before-commit"])
        elif options["--before"]:
            with open(options["--before"], errors="replace") as handle:
                before_text, before_name = handle.read(), options["--before"]
        output, found = watch(text, before_text, float(options["--worse"]), name, before_name)
    except (OSError, ValueError, KeyError, zipfile.BadZipFile) as error:
        print(f"perf-watch.py: {error}", file=sys.stderr)
        return 2
    print(output)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
