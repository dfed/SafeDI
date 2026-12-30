"""usage: combine-release-acceptance-reports.py REPORTS-DIRECTORY CORPUS=SHARD-COUNT...
       combine-release-acceptance-reports.py --write-check-counts REPORTS-DIRECTORY [REASON]
       combine-release-acceptance-reports.py --self-test

Checks release acceptance across the reports of release-acceptance.yml's
comparing shards, each in a folder of its own under REPORTS-DIRECTORY, and
prints a Markdown summary. Each CORPUS=SHARD-COUNT names a corpus the run
compares (base, base-large, seam, public-mock, loop-matrix, cross-module-filled,
cross-module-fills, cross-module-connect, cross-module-above,
cross-module-openapp, cross-module-types, cross-module-manual,
cross-module-closures, cross-module-reentry, cross-module-recv,
cross-module-formmock, cross-module-landings or cross-module-former-tests) and
how many shards it is split into.
Each shard's long run (SafeDIToolReleaseAcceptanceTests/longRun) writes

    release-acceptance release=<older release> corpus=<corpus> seeds=<first>..<<end>
    seed <seed> <class>[/<rejection>] [annotations=…] roots=<n> mocks=<n> [skips=…]
    known-break <seed> <reason>      (a listed break the seed shows)
    exempted <seed> <reason>         (a listed defect of the older release)
    awaiting-decision <seed> <reason> (a listed difference nobody has accepted yet)
    awaiting-decision-count <n> <reason> (how many the corpus's whole list holds,
                                     also those the run doesn't judge)
    awaiting-decision-without-digest <n> (how many of them accept any
                                     difference, since no digest names theirs)
    beyond-comparator <seed> <reason> (a listed graph the comparator cannot describe)
    open-defect <seed> <reason>      (a listed defect of this tree, not fixed yet)
    failure <seed> <class> <detail>  (an unlisted break, or values not compared)
    stale <seed> <class> <reason>    (a listed seed that no longer shows its class)
    stale <seed> trap <reason>       (a graph listed as one that crashes this
                                     tree's tool, which no longer does)
    failure|stale <seed> parameters <detail> (as above, of a parameter that a mock
                                     or initializer no longer takes, whatever
                                     the seed's class)
    problem <text>                   (anything wrong with the run itself)
    classes A=<n> B=<n> C=<n> D=<n> E=<n> F=<n> T=<n> X=<n>
    rejections tool=<n> macro=<n> compile=<n>
    annotations new-source-diagnostic=<n> shared-generated-warning=<n>
    probes roots=<n> mocks=<n>
    skips only-current=<n> only-older-release=<n> no-sample=<n>
    compared count=<n> sum=<seed-set sum>
    cpu wall=<seconds>
    completed <seeds judged>

A report without `corpus=` is the base corpus's. Every report must be of one
older release and complete; each named corpus must have exactly its shard
count of reports, which together cover CORPUS_SEED_COUNTS[corpus] seeds from the first one
exactly once, and no report may be of a corpus not named; no shard may report
a failure, a stale seed or a problem; and each corpus's graphs compared by
value (classes B and F, both releases accepting and compiling cleanly) must
reach its COMPARED_GRAPH_FLOORS entry, and no more of its entries than its
UNCALLED_ENTRY_LIMITS entry, where it has one, may go uncalled for want of a
sample. No list may hold a difference that awaits the maintainer's decision: the
summary counts them by reason, and those without a digest. Exits non-zero otherwise.

release-acceptance-check-counts.txt, beside this file, holds how many probes of
each app both releases generate, and how many only the older one does. An app
whose values were compared by fewer fails even where the ones left agree, and so
does one with more on the older side alone: a probe that a helper no longer knows
how to write is left out without a word, and a renamed parameter splits one probe
in two. --write-check-counts takes the numbers from a
run's reports. It writes a lower number only with a REASON, which it notes in the
file. A graph every pull request judges fails without a number; one only the whole
lists hold, or a seed drawn afresh, is counted in the summary.

--self-test runs the script over a planted report with such a difference, and
over the same report without it.
"""

import os
import re
import subprocess
import sys
import tempfile

# SafeDIToolGraphFuzzerTests.corpusSeedCount, seamCorpusSeedCount and
# publicMockCorpusSeedCount, and the number of graphs GraphFuzzerLoopMatrix
# lists.
CORPUS_SEED_COUNTS = {"base": 5000, "base-large": 5000, "seam": 2000, "public-mock": 1000, "loop-matrix": 687, "cross-module-filled": 110, "cross-module-fills": 388, "cross-module-connect": 921, "cross-module-above": 370, "cross-module-openapp": 115, "cross-module-types": 250, "cross-module-manual": 300, "cross-module-closures": 97, "cross-module-reentry": 115, "cross-module-recv": 250, "cross-module-formmock": 120, "cross-module-landings": 240, "cross-module-former-tests": 975}
# A cross-module matrix family's shard judges the graphs that hold every pair of
# its values (GraphFuzzerCrossModuleMatrix.pullRequestGraphCount), or, where
# SAFEDI_RELEASE_ACCEPTANCE_WHOLE_LIST is 1, as before a release cut, every
# graph it lists.
WHOLE_LIST_SEED_COUNTS = {"cross-module-filled": 1366, "cross-module-fills": 2512, "cross-module-connect": 3225, "cross-module-above": 3073, "cross-module-openapp": 567, "cross-module-types": 2061, "cross-module-manual": 899, "cross-module-closures": 97, "cross-module-reentry": 676, "cross-module-recv": 1499, "cross-module-formmock": 591, "cross-module-landings": 1281, "cross-module-former-tests": 975}
# Corpora of drawn graphs: a release cut judges seeds no run judged before, which
# have no stored number of probes.
DRAWN_CORPORA = {"base", "base-large", "seam", "public-mock"}
CHECK_COUNTS_PATH = os.environ.get("RELEASE_ACCEPTANCE_CHECK_COUNTS") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "release-acceptance-check-counts.txt")
PULL_REQUEST_SEED_COUNTS = dict(CORPUS_SEED_COUNTS)
judges_whole_lists = os.environ.get("SAFEDI_RELEASE_ACCEPTANCE_WHOLE_LIST") == "1"
if judges_whole_lists:
    CORPUS_SEED_COUNTS.update(WHOLE_LIST_SEED_COUNTS)
# The graphs both releases accept and compile cleanly, which the values
# compare, per corpus: about a tenth below what a run compared, so a runner
# that stops comparing a whole shard's worth fails, while the count may move a
# little with a change that rejects or accepts a few graphs.
# Base: run 44696894161 compared 2679 graphs against 2.3.0, every graph of the
# base corpus this tree accepts (corpusAcceptedSeedCount).
# Seam and public mock: run 44868740614 compared 623 seam graphs, beside 6 whose
# probes spent the batch's traversals and are now compared on their own (629,
# seamCorpusAcceptedSeedCount's graphs that 2.3.0 accepts), and 897 public mock
# graphs, publicMockCorpusAcceptedSeedCount.
# Public mock, lowered to 650: one public mock graph in five takes a `@Sendable`
# autoclosure with a default (`drawsSendableAutoclosureDefault`), whose public
# mock 2.3.0 takes as `(() -> T)?` and captures in a `@Sendable` function, so
# its code does not compile ("implicit capture of 'pollInterval' requires that
# '() -> Int' conforms to 'Sendable'") and the graph is class A. Of the 205
# graphs that draw it, 161 that both releases compare with the roll off are
# class A with it on, and no other graph changes class; run 45517807548
# compared 685.
# Base large: run 48603295974 compared 2292 graphs of six or seven types
# against 2.4.6; fewer than the base corpus, because a larger graph more often
# holds a shape one of the two releases rejects. That run drew base-large from
# the base corpus's streams; the next run, from streams of its own, checks it.
# Cross-module filled and fills: against 2.4.6, line 399 compared 300 fills
# graphs of the pull-request part, and 1250 and 1997 of the whole lists. Line
# 405 compared 85 of filled's pull-request part, which holds no graph the macros
# reject.
# Cross-module connect: line 399 compared 879 of the pull-request part and 2901
# of the whole list.
# Cross-module above and openapp: line 405 compared 312 and 70 graphs of the
# pull-request parts, and line 399 2500 and 365 of the whole lists.
# Cross-module types, manual and closures: line 399 compared 210, 237 and 88
# graphs of the pull-request parts, and 1867, 760 and 88 of the whole lists.
# Cross-module reentry, recv and formmock: line 399 compared 103, 200 and 120
# graphs of the pull-request parts, and 598, 1282 and 591 of the whole lists.
# Cross-module landings: line 399 compared 230 graphs of the pull-request part,
# and 1223 of the whole list.
# Cross-module former tests: every graph but two that hold nothing to call,
# seeds 7 and 14, so 973 of 975, in every run. The list leaves out what 2.4.6
# rejects and what no probe can call, so its floors allow no graph less.
COMPARED_GRAPH_FLOORS = {"base": 2400, "base-large": 2060, "seam": 560, "public-mock": 650, "loop-matrix": 500, "cross-module-filled": 76, "cross-module-fills": 270, "cross-module-connect": 790, "cross-module-above": 280, "cross-module-openapp": 63, "cross-module-types": 189, "cross-module-manual": 213, "cross-module-closures": 79, "cross-module-reentry": 93, "cross-module-recv": 180, "cross-module-formmock": 108, "cross-module-landings": 207, "cross-module-former-tests": 973}
if judges_whole_lists:
    COMPARED_GRAPH_FLOORS.update({"cross-module-filled": 1125, "cross-module-fills": 1800, "cross-module-connect": 2610, "cross-module-above": 2250, "cross-module-openapp": 328, "cross-module-types": 1680, "cross-module-manual": 684, "cross-module-closures": 79, "cross-module-reentry": 538, "cross-module-recv": 1154, "cross-module-formmock": 532, "cross-module-landings": 1100, "cross-module-former-tests": 973})
# The entries of a corpus's generated files that no probe calls, since each
# requires a value of a type without a sample (`skips no-sample=`), at most. An
# entry left out silently would count its graph as compared.
UNCALLED_ENTRY_LIMITS = {"cross-module-former-tests": 0}


def judged_check_count(line):
    """The seed of a report's `seed` line with its numbers of root and mock probes and of those only the older release
    has, or None for them where no value was to be compared: a break of the code or a graph the older release rejects."""
    seed, verdict_class, *fields = line.split()[1:]
    values = dict(field.split("=", 1) for field in fields)
    skips = dict(skip.rsplit(":", 1) for skip in values.get("skips", "").split(",") if skip)
    count = (int(values["roots"]), int(values["mocks"]), int(skips.get("only-older-release", 0)))
    return int(seed), None if verdict_class[0] in "ACDT" or (verdict_class == "E" and count[:2] == (0, 0)) else count


def parsed_check_count(value):
    compared, _, older_only = value.partition("-")
    roots, mocks = compared.split("+")
    return int(roots), int(mocks), int(older_only or 0)


def spelled_check_count(count):
    return "-" if count is None else f"{count[0]}+{count[1]}" + (f"-{count[2]}" if count[2] else "")


def read_check_counts():
    """The stored numbers by corpus and seed, and the file's notes. A line is a corpus, its first seed, and the numbers of
    the seeds from there on: `2+0x14` is fourteen apps of two root probes and no mock probe, `2+0-1` one with another only the older release has, and
    `-` one with none to compare."""
    counts, notes = {}, []
    if not os.path.exists(CHECK_COUNTS_PATH):
        return counts, notes
    with open(CHECK_COUNTS_PATH, encoding="utf-8") as file:
        for line in file.read().splitlines():
            if line.startswith("#"):
                notes.append(line)
                continue
            corpus, first, *runs = line.split()
            seed = int(first)
            for run in runs:
                value, _, length = run.partition("x")
                for _ in range(int(length or 1)):
                    counts.setdefault(corpus, {})[seed] = None if value == "-" else parsed_check_count(value)
                    seed += 1
    return counts, notes


def write_check_counts(counts, notes):
    lines = list(notes)
    for corpus in sorted(counts):
        runs = []
        previous_seed = None
        for seed, count in sorted(counts[corpus].items()):
            value = spelled_check_count(count)
            # A line holds a hundred seeds at most, so that a change shows where it is.
            if previous_seed is None or seed != previous_seed + 1 or seed % 100 == 0:
                runs.append((seed, []))
            values = runs[-1][1]
            if values and values[-1][0] == value:
                values[-1][1] += 1
            else:
                values.append([value, 1])
            previous_seed = seed
        for first, values in runs:
            lines.append(" ".join([corpus, str(first), *(value if length == 1 else f"{value}x{length}" for value, length in values)]))
    with open(CHECK_COUNTS_PATH, "w", encoding="utf-8") as file:
        file.write("\n".join(lines) + "\n")


def is_fewer(count, stored):
    return stored is not None and count is not None and (count[0] < stored[0] or count[1] < stored[1] or count[2] > stored[2])


def update_check_counts(directory, reason):
    counts, notes = read_check_counts()
    lowered = []
    corpus = None
    for path in sorted(os.path.join(root, name) for root, _, names in os.walk(directory) for name in names if name == "report.txt"):
        with open(path, encoding="utf-8") as report:
            for line in report:
                if line.startswith("release-acceptance "):
                    corpus = re.search(r"corpus=(\S+)", line)[1]
                elif line.startswith("seed "):
                    seed, count = judged_check_count(line)
                    stored = counts.setdefault(corpus, {}).get(seed)
                    if is_fewer(count, stored):
                        lowered.append(f"{corpus} {seed}: {spelled_check_count(stored)} to {spelled_check_count(count)}")
                    if count is not None or seed not in counts[corpus]:
                        counts[corpus][seed] = count
    if lowered and not reason:
        sys.exit("These apps are compared by fewer probes, or more are the older release's alone. Find the probes, or name why they are gone:\n" + "\n".join(lowered))
    write_check_counts(counts, notes + [f"# {line}, because {reason}" for line in lowered])


def self_test():
    name = "cross-module-closures"
    count = CORPUS_SEED_COUNTS[name]

    def outcome(*listed_lines, roots=(), skips=(), arguments=None, stored=f"{name} 0 2+0x{count}", name=name, count=count, judges_whole_list=False):
        report = "\n".join([
            f"release-acceptance release=2.4.6 corpus={name} seeds=0..<{count}",
            *(f"seed {seed} B roots={dict(roots).get(seed, 2)} mocks=0{dict(skips).get(seed, '')}" for seed in range(count)),
            *listed_lines,
            f"classes A=0 B={count} C=0 D=0 E=0 F=0 T=0 X=0",
            f"compared count={count} sum=1",
            f"completed {count}",
        ]) + "\n"
        with tempfile.TemporaryDirectory(dir=os.environ.get("RUNNER_TEMP")) as directory:
            with open(os.path.join(directory, "report.txt"), "w", encoding="utf-8") as file:
                file.write(report)
            stored_path = os.path.join(directory, "check-counts.txt")
            with open(stored_path, "w", encoding="utf-8") as file:
                file.write(stored + "\n")
            run = subprocess.run([sys.executable, "-I", os.path.abspath(__file__), *(arguments(directory) if arguments else [directory, f"{name}=1"])], capture_output=True, text=True, env={**os.environ, "RELEASE_ACCEPTANCE_CHECK_COUNTS": stored_path, **({"SAFEDI_RELEASE_ACCEPTANCE_WHOLE_LIST": "1"} if judges_whole_list else {})})
            with open(stored_path, encoding="utf-8") as file:
                return run.returncode, file.read() if arguments else run.stdout

    status, summary = outcome("exempted 3 reads the nearest value")
    assert status == 0 and "No unlisted break." in summary, summary
    status, summary = outcome("awaiting-decision-count 2 calls another builder", "awaiting-decision 3 calls another builder")
    assert status == 1 and "| calls another builder | 2 |" in summary and "- `2 listed differences await the maintainer's decision`" in summary, summary
    status, summary = outcome("awaiting-decision-count 2 calls another builder", "awaiting-decision-without-digest 1", "awaiting-decision 3 calls another builder")
    assert status == 1 and "- `2 listed differences await the maintainer's decision, 1 without a digest, so another difference in those would pass as listed`" in summary, summary
    # The run judges none of the listed seeds.
    status, summary = outcome("awaiting-decision-count 1 calls another builder")
    assert status == 1 and "- `1 listed difference awaits the maintainer's decision`" in summary, summary
    # A shard that names a waiting seed but no count is of another version of the test.
    status, summary = outcome("awaiting-decision 3 calls another builder")
    assert status == 1 and "without counting its list" in summary, summary
    # One app loses a probe and another gains one, so the total stays the same.
    status, summary = outcome(roots=((7, 1), (8, 3)))
    assert status == 1 and f"- `{name} seed 7 is compared by 1 root and 0 mock probes, with 0 only the older release has, not the 2, 0 and 0 stored for it: find the ones that are gone`" in summary, summary
    assert summary.count("- `") == 1 and "1 graphs with more, 0 without a stored number" in summary, summary
    # A renamed parameter leaves the number compared as it is where the app gains a probe.
    status, summary = outcome(skips=((7, " skips=only-current:1,only-older-release:1"),))
    assert status == 1 and summary.count("- `") == 1 and "seed 7 is compared by 2 root and 0 mock probes, with 1 only the older release has, not the 2, 0 and 0" in summary, summary
    status, summary = outcome(skips=((7, " skips=only-older-release:1"),), stored=f"{name} 0 2+0x7 2+0-1 2+0x{count - 8}")
    assert status == 0, summary
    status, summary = outcome(stored=f"{name} 0 2+0x{count - 1}")
    assert status == 1 and f"1 graphs of the {name} corpus, the first seed {count - 1}, have no stored number of probes" in summary, summary
    # The whole list's graphs past the part every pull request judges need no number.
    pull_request_count = PULL_REQUEST_SEED_COUNTS["cross-module-filled"]
    status, summary = outcome(name="cross-module-filled", count=WHOLE_LIST_SEED_COUNTS["cross-module-filled"], judges_whole_list=True, stored=f"cross-module-filled 0 2+0x{pull_request_count}")
    assert status == 0 and f"{WHOLE_LIST_SEED_COUNTS['cross-module-filled'] - pull_request_count} without a stored number" in summary, summary
    status, summary = outcome(name="cross-module-filled", count=WHOLE_LIST_SEED_COUNTS["cross-module-filled"], judges_whole_list=True, stored=f"cross-module-filled 0 2+0x{pull_request_count - 1}")
    assert status == 1 and f"1 graphs of the cross-module-filled corpus, the first seed {pull_request_count - 1}, have no stored number of probes" in summary, summary
    status, stored = outcome(roots=((7, 1),), arguments=lambda directory: ["--write-check-counts", directory])
    assert status == 1 and stored == f"{name} 0 2+0x{count}\n", stored
    status, stored = outcome(roots=((7, 1),), arguments=lambda directory: ["--write-check-counts", directory, "its mock is gone"])
    assert status == 0 and stored == f"# {name} 7: 2+0 to 1+0, because its mock is gone\n{name} 0 2+0x7 1+0 2+0x{count - 8}\n", stored
    print("Every case passes.")


if sys.argv[1:] == ["--self-test"]:
    self_test()
    sys.exit()
if sys.argv[1:2] == ["--write-check-counts"] and len(sys.argv) in (3, 4):
    update_check_counts(sys.argv[2], sys.argv[3] if len(sys.argv) == 4 else None)
    sys.exit()

reports_directory = sys.argv[1]
expected_shard_counts = {}
for argument in sys.argv[2:]:
    corpus, _, count = argument.partition("=")
    if corpus not in CORPUS_SEED_COUNTS or not count.isdigit():
        sys.exit(f"usage: {sys.argv[0]} REPORTS-DIRECTORY CORPUS=SHARD-COUNT..., CORPUS one of {sorted(CORPUS_SEED_COUNTS)}")
    expected_shard_counts[corpus] = int(count)
if not expected_shard_counts:
    sys.exit(f"usage: {sys.argv[0]} REPORTS-DIRECTORY CORPUS=SHARD-COUNT...")
problems = []
releases = set()


class Corpus:
    def __init__(self):
        self.ranges = []
        self.class_counts = {}
        self.rejection_counts = {}
        self.annotation_counts = {}
        self.skip_counts = {}
        self.probe_counts = {}
        self.compared_count = 0
        self.compared_sum = 0
        self.listed = []
        # By reason. Each shard of a corpus reports the whole list's counts.
        self.awaiting_counts = {}
        self.awaiting_without_digest_count = 0
        self.wall_seconds = []
        self.check_counts = {}


corpora = {}
findings = []

report_paths = sorted(
    os.path.join(root, name)
    for root, _, names in os.walk(reports_directory)
    for name in names
    if name == "report.txt"
)


def add_counts(target, fields):
    for field in fields:
        key, _, value = field.partition("=")
        target[key] = target.get(key, 0) + int(value)


for path in report_paths:
    with open(path, encoding="utf-8") as report:
        lines = report.read().splitlines()
    completed = False
    corpus = None
    for line in lines:
        kind, _, rest = line.partition(" ")
        fields = rest.split()
        if kind == "release-acceptance":
            values = dict(field.split("=", 1) for field in fields)
            releases.add(values["release"])
            corpus = corpora.setdefault(values.get("corpus", "base"), Corpus())
            corpus_name = values.get("corpus", "base")
            first, _, end = values["seeds"].partition("..<")
            corpus.ranges.append((int(first), int(end), path))
        elif corpus is None:
            continue
        elif kind == "seed":
            seed, count = judged_check_count(line)
            corpus.check_counts[seed] = count
        elif kind == "classes":
            add_counts(corpus.class_counts, fields)
        elif kind == "rejections":
            add_counts(corpus.rejection_counts, fields)
        elif kind == "annotations":
            add_counts(corpus.annotation_counts, fields)
        elif kind == "skips":
            add_counts(corpus.skip_counts, fields)
        elif kind == "probes":
            add_counts(corpus.probe_counts, fields)
        elif kind == "compared":
            values = dict(field.split("=", 1) for field in fields)
            corpus.compared_count += int(values["count"])
            corpus.compared_sum = (corpus.compared_sum + int(values["sum"])) % (1 << 64)
        elif kind == "awaiting-decision-count":
            count, _, reason = rest.partition(" ")
            if corpus.awaiting_counts.setdefault(reason, int(count)) != int(count):
                problems.append(f"the {corpus_name} corpus's shards count different differences that await a decision: {reason}")
        elif kind == "awaiting-decision-without-digest":
            corpus.awaiting_without_digest_count = max(corpus.awaiting_without_digest_count, int(rest))
        elif kind in ("known-break", "exempted", "awaiting-decision", "beyond-comparator", "open-defect"):
            corpus.listed.append(line)
        elif kind in ("failure", "stale", "problem"):
            findings.append(f"{corpus_name}: {line}")
        elif kind == "cpu":
            corpus.wall_seconds.append(int(dict(field.split("=", 1) for field in fields)["wall"]))
        elif kind == "completed":
            completed = True
    if corpus is None:
        problems.append(f"{path} names no release and corpus")
    if not completed:
        problems.append(f"{path} does not complete: its shard crashed, timed out or was skipped")

if len(releases) > 1:
    problems.append(f"the shards compared different releases: {sorted(releases)}")
for name in sorted(set(corpora) - set(expected_shard_counts)):
    problems.append(f"a report is of the {name} corpus, which the run does not name")
for name, expected_shard_count in expected_shard_counts.items():
    corpus = corpora.get(name, Corpus())
    if len(corpus.ranges) != expected_shard_count:
        problems.append(f"expected {expected_shard_count} shard reports of the {name} corpus, found {len(corpus.ranges)}")
    # A release cut starts each corpus's seeds past every seed a run judged
    # before (SAFEDI_RELEASE_ACCEPTANCE_STARTING_SEED), so the shards cover the
    # corpus's count of seeds from the first shard's first seed.
    start_seed = min(first for first, _, _ in corpus.ranges) if corpus.ranges else 0
    next_seed = start_seed
    for first, end, path in sorted(corpus.ranges):
        if first != next_seed:
            problems.append(f"the shards do not cover the {name} corpus once: {path} starts at {first}, expected {next_seed}")
        next_seed = max(next_seed, end)
    if corpus.ranges and next_seed != start_seed + CORPUS_SEED_COUNTS[name]:
        problems.append(f"the {name} corpus's shards end at seed {next_seed}, not {start_seed + CORPUS_SEED_COUNTS[name]}")
    if corpus.compared_count < COMPARED_GRAPH_FLOORS[name]:
        problems.append(f"{corpus.compared_count} graphs of the {name} corpus compared by value, below the floor of {COMPARED_GRAPH_FLOORS[name]}")
    uncalled_count = corpus.skip_counts.get("no-sample", 0)
    if name in UNCALLED_ENTRY_LIMITS and uncalled_count > UNCALLED_ENTRY_LIMITS[name]:
        problems.append(f"no probe calls {uncalled_count} entries of the {name} corpus, more than its limit of {UNCALLED_ENTRY_LIMITS[name]}")
    if not corpus.awaiting_counts and any(line.startswith("awaiting-decision ") for line in corpus.listed):
        problems.append(f"a shard of the {name} corpus lists a difference that awaits a decision without counting its list")
stored_check_counts, _ = read_check_counts()
check_count_lines = {}
for name, corpus in corpora.items():
    stored = stored_check_counts.get(name, {})
    more_count = 0
    unstored_seeds = []
    for seed, count in sorted(corpus.check_counts.items()):
        if seed not in stored:
            unstored_seeds.append(seed)
        elif is_fewer(count, stored[seed]):
            problems.append(f"{name} seed {seed} is compared by {count[0]} root and {count[1]} mock probes, with {count[2]} only the older release has, not the {stored[seed][0]}, {stored[seed][1]} and {stored[seed][2]} stored for it: find the ones that are gone")
        elif count is not None and count != stored[seed]:
            more_count += 1
    required_seeds = [seed for seed in unstored_seeds if seed < PULL_REQUEST_SEED_COUNTS[name]]
    if required_seeds and name not in DRAWN_CORPORA:
        problems.append(f"{len(required_seeds)} graphs of the {name} corpus, the first seed {required_seeds[0]}, have no stored number of probes (--write-check-counts)")
    check_count_lines[name] = f"Probes against the stored numbers: {more_count} graphs with more, {len(unstored_seeds)} without a stored number"
awaiting_counts = {}
for corpus in corpora.values():
    for reason, count in corpus.awaiting_counts.items():
        awaiting_counts[reason] = awaiting_counts.get(reason, 0) + count
awaiting_count = sum(awaiting_counts.values())
without_digest_count = sum(corpus.awaiting_without_digest_count for corpus in corpora.values())
if awaiting_count:
    problems.append(("1 listed difference awaits" if awaiting_count == 1 else f"{awaiting_count} listed differences await")
                    + " the maintainer's decision"
                    + (f", {without_digest_count} without a digest, so another difference in those would pass as listed" if without_digest_count else ""))
problems += findings

release = ", ".join(sorted(releases)) or "unknown"
print(f"## Release acceptance against SafeDI {release}")
print()
descriptions = {
    "A": "older release rejects",
    "B": "values agree",
    "C": "this tree rejects",
    "D": "this tree's code does not compile",
    "E": "new generated warning",
    "F": "values differ",
    "T": "this tree's tool crashes",
    "X": "values not compared",
}
names = list(expected_shard_counts)
print("| Class | " + " | ".join(names) + " |")
print("|---|" + "---|" * len(names))
for key, description in descriptions.items():
    print(f"| {key}: {description} | " + " | ".join(str(corpora.get(name, Corpus()).class_counts.get(key, 0)) for name in names) + " |")
print()
for name in names:
    corpus = corpora.get(name, Corpus())
    print(f"### The {name} corpus")
    print()
    print("Older release's rejections: " + ", ".join(f"{key} {value}" for key, value in sorted(corpus.rejection_counts.items())))
    print()
    print("Annotations: " + ", ".join(f"{key} {value}" for key, value in sorted(corpus.annotation_counts.items())))
    print()
    print(f"Compared by value: {corpus.compared_count} graphs (floor {COMPARED_GRAPH_FLOORS[name]}, seed-set sum {corpus.compared_sum}), "
          + ", ".join(f"{value} {key} probes" for key, value in sorted(corpus.probe_counts.items()))
          + "; probes skipped: " + ", ".join(f"{key} {value}" for key, value in sorted(corpus.skip_counts.items())))
    print()
    if name in check_count_lines:
        print(check_count_lines[name])
        print()
    if corpus.wall_seconds:
        print(f"Shard wall seconds: {', '.join(str(seconds) for seconds in corpus.wall_seconds)}")
        print()
    if corpus.listed:
        print("Listed seeds:")
        print()
        for line in corpus.listed:
            print(f"- `{line}`")
        print()
if awaiting_counts:
    print("### Differences that await the maintainer's decision")
    print()
    print("| Difference | Seeds listed |")
    print("|---|---|")
    for reason, count in sorted(awaiting_counts.items(), key=lambda item: (-item[1], item[0])):
        print(f"| {reason} | {count} |")
    print()
if problems:
    print("**Problems:**")
    print()
    for problem in problems:
        print(f"- `{problem}`")
    sys.exit(1)
print("No unlisted break.")
