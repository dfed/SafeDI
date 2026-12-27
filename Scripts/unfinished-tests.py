#!/usr/bin/env python3
"""Names the tests a run started and never finished.

    Scripts/unfinished-tests.py LOG…       a saved log of a test step, or `-` for standard input
    Scripts/unfinished-tests.py --self-test

No test has a time limit of its own: a test's limit also counts the time it waits for a thread behind the rest of
the suite, so on a loaded runner it fails a test that did a fraction of a second of work. A test that never ends is
stopped by its job's step limit instead (or by whoever interrupts a local run), and the log then ends without a
verdict for it. This reads that log: a test is unfinished when it has more "started" lines than "passed", "failed",
"was cancelled" or "skipped" lines. Tests run in parallel, so every test still running when the run was stopped is
listed, in the order they started. Swift Testing's lines and XCTest's are both read. Suites are not listed: one is
unfinished only because a test of it is. A parameterized test counts once and is judged by its own verdict, because
Swift Testing prints a line when one of its cases starts and, unless asked to be verbose, none when the case ends.

How much of the list is the hang depends on how the tests were run. The test bundle run directly, as the Linux test
jobs run it, writes each line as it happens, to a file or a pipe alike: with one hung test the rest have long
finished and it is listed alone. `swift test` passes the tests' output on in blocks unless it writes to a terminal,
so a run through it that is stopped loses the last block: the tests whose verdicts were in that block are listed
too, though they passed, and a short run's log can hold no test at all. A log with a verdict that breaks off in the
middle of its line was cut that way, and this says so. To get every line, run `swift test` on a pseudo-terminal: `script -qfec "swift test
…" /dev/null` on Linux, `script -q /dev/null swift test …` on macOS.

Prints one name per line and exits 1 when a test is unfinished, 0 when every started test finished, and 2 when the
log holds no test's "started" line, as when it is not a test step's log.
"""

import collections
import re
import sys

# A Swift Testing line opens with a symbol that differs by platform and terminal, then one or more spaces. A log
# GitHub saved has a timestamp before that, and a terminal's log has color codes. "Test run started." and "Test run
# with 5 tests passed after" are the run's own lines, not a test's, and "Test case passing 1 argument … to name(…)
# started." is a line of one case of a parameterized test, whose own verdict is "Test name(…) with 5 test cases passed
# after". XCTest's lines have no symbol and quote the name: "Test Case 'Suite.test' started at …" on Linux, "Test Case
# '-[Module.Suite test]' started." on macOS.
TIMESTAMP = re.compile(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z ")
ANSI_ESCAPE = re.compile(r"\x1b\[[0-9;]*m")
NOT_A_TEST = r"(?!run |case passing |Case '|Suite ')"
VERDICT = r"(?:passed after |failed after |was cancelled after |skipped(?:\.|:| ))"
STARTED = re.compile(rf"^(?:\S+\s+)?Test {NOT_A_TEST}(.+) started\.$")
FINISHED = re.compile(rf"^(?:\S+\s+)?Test {NOT_A_TEST}(.+?)(?: with \d+ test cases?)? {VERDICT}")
XCTEST = re.compile(r"^Test Case '(.+?)' (?:(started)|passed|failed|skipped)\b")
# A line that opens with a verdict's symbol and holds neither a verdict nor an issue: the run was stopped with the rest
# of its block unwritten. In a log GitHub saved, the job's own lines follow it.
CUT_VERDICT = re.compile(rf"^[✔✘]\s+Test {NOT_A_TEST}(?!.*(?: {VERDICT}| recorded ))")


def text_of(line):
    """The line as the run wrote it, without GitHub's timestamp, a terminal's color codes and the line end."""
    return ANSI_ESCAPE.sub("", TIMESTAMP.sub("", line)).strip()


def unfinished_tests(lines):
    """The tests with more "started" lines than verdicts, in the order they started, and how many tests started.
    Two suites' tests of one name are told apart only by count, which is enough to say one of them is unfinished."""
    running = collections.Counter()
    order = []
    started = 0
    for line in lines:
        line = text_of(line)
        xctest = XCTEST.match(line)
        start = xctest if xctest and xctest.group(2) else STARTED.match(line)
        if start:
            started += 1
            running[start.group(1)] += 1
            order.append(start.group(1))
        else:
            finish = xctest or FINISHED.match(line)
            if finish and running[finish.group(1)] > 0:
                running[finish.group(1)] -= 1
    names = []
    for name in order:
        if running[name] > 0:
            running[name] -= 1
            names.append(name)
    return names, started


def holds_a_cut_line(lines):
    """Whether the run was stopped with a block of output unwritten: the log's last line has no line end, or a verdict
    breaks off in the middle of its line."""
    return bool(lines) and (not lines[-1].endswith("\n") or any(CUT_VERDICT.match(text_of(line)) for line in lines))


def self_test():
    failures = []

    def expect(what, actual, expected):
        if actual != expected:
            failures.append(f"{what}: expected {expected!r}, got {actual!r}")

    log = [
        "2026-11-23T20:13:01.1234567Z ◇ Test run started.",
        "2026-11-23T20:13:01.1234567Z ◇ Suite ATests started.",
        "2026-11-23T20:13:01.1234567Z ◇ Test quick() started.",
        "2026-11-23T20:13:01.1234567Z ◇ Test hung() started.",
        "2026-11-23T20:13:01.1234567Z ◇ Test broken() started.",
        "2026-11-23T20:13:01.1234567Z ◇ Test \"a display name\" started.",
        "2026-11-23T20:13:01.1234567Z ◇ Test same() started.",
        "2026-11-23T20:13:01.1234567Z ◇ Test same() started.",
        "2026-11-23T20:13:01.1234567Z ➜ Test unavailable() skipped.",
        "2026-11-23T20:13:01.2234567Z ✔ Test quick() passed after 0.001 seconds.",
        "2026-11-23T20:13:01.2234567Z ✘ Test broken() recorded an issue at A.swift:3:5: Expectation failed",
        "2026-11-23T20:13:01.2234567Z ✘ Test broken() failed after 0.1 seconds with 1 issue.",
        "2026-11-23T20:13:01.2234567Z ✔ Test \"a display name\" passed after 0.001 seconds.",
        "2026-11-23T20:13:01.2234567Z ✔ Test same() passed after 0.001 seconds.",
        "##[error]The action 'Test' has timed out after 70 minutes.",
    ]
    expect("a hung test and one of two tests of one name, of a log GitHub saved", unfinished_tests(log), (["hung()", "same()"], 6))
    expect(
        "the symbol and spacing of another platform, and a terminal's colors",
        unfinished_tests(["\U00100884  Test first() started.", "\x1b[32m\U00100884\x1b[0m  Test second() started.", "\U00100884  Test first() passed after 0.5 seconds."]),
        (["second()"], 2),
    )
    expect("a run that finished", unfinished_tests(log[:3] + [log[9], "✔ Test run with 1 test passed after 0.1 seconds."]), ([], 1))
    expect(
        "a log whose last line is cut lists the tests whose verdicts it lost, in the order they started, and is told from a whole one",
        (unfinished_tests(["\u25c7 Test hung() started.\n", "\u25c7 Test lost() started.\n", "\u25c7 Test kept() started.\n", "\u2714 Test kept() passed after 0.1 seconds.\n", "\u2714 Test lost() pas"]), holds_a_cut_line(["\u2714 Test lost() pas"]), holds_a_cut_line(["\u2714 Test kept() passed after 0.1 seconds.\n"]), holds_a_cut_line([])),
        ((["hung()", "lost()"], 3), True, False, False),
    )
    parameterized = [
        "◇ Test many(seed:) started.\n",
        "◇ Test case passing 1 argument seed → 1 to many(seed:) started.\n",
        "◇ Test case passing 1 argument seed → 2 to many(seed:) started.\n",
        "◇ Test stuck(seed:name:) started.\n",
        "◇ Test case passing 2 arguments seed → 1, name → \"a\" to stuck(seed:name:) started.\n",
        "◇ Test one(seed:) started.\n",
        "◇ Test case passing 1 argument seed → 1 to one(seed:) started.\n",
        "✘ Test one(seed:) recorded an issue with 1 argument seed → 1 at A.swift:3:5: Expectation failed\n",
        "✘ Test one(seed:) with 1 test case failed after 0.1 seconds with 1 issue.\n",
        "✔ Test case passing 1 argument seed → 1 to many(seed:) passed after 0.1 seconds.\n",
        "✔ Test many(seed:) with 2 test cases passed after 2.0 seconds.\n",
    ]
    expect("a parameterized test counts once, by its own verdict and not its cases'", unfinished_tests(parameterized), (["stuck(seed:name:)"], 3))
    expect("a whole log of a parameterized test is not taken for a cut one", holds_a_cut_line(parameterized), False)
    expect(
        "a test with a known issue and a cancelled one have finished, and an unfinished suite is not listed",
        unfinished_tests(["◇ Suite ATests started.", "◇ Test known() started.", "◇ Test cancelled() started.", "◇ Test hung() started.", "✘ Test known() passed after 2.0 seconds with 1 known issue.", "➜ Test cancelled() was cancelled after 0.1 seconds: \"no need\""]),
        (["hung()"], 3),
    )
    expect(
        "XCTest's lines on macOS and on Linux",
        unfinished_tests([
            "Test Suite 'All tests' started at 2026-11-23 20:13:01.123.",
            "Test Case '-[A quick]' started.",
            "Test Case '-[A quick]' passed (0.001 seconds).",
            "Test Case '-[A hung]' started.",
            "Test Case 'B.quick' started at 2026-11-23 20:13:01.123",
            "Test Case 'B.quick' failed (0.001 seconds)",
            "Test Case 'B.left' started at 2026-11-23 20:13:01.123",
            "Test Case 'B.left' skipped (0.0 seconds)",
            "Test Case 'B.hung' started at 2026-11-23 20:13:01.123",
        ]),
        (["-[A hung]", "B.hung"], 5),
    )
    cut = [
        "2026-11-23T20:13:01.1234567Z ◇ Test lost(seed:) started.\r\n",
        "2026-11-23T20:13:01.1234567Z ◇ Test hung() started.\r\n",
        "2026-11-23T20:13:01.1234567Z ✔ Test lost(seed:) with 2 test ca\n",
        "2026-11-23T20:13:02.1234567Z ##[error]The operation was canceled.\n",
    ]
    expect("a verdict that breaks off, with the job's own lines after it", (unfinished_tests(cut), holds_a_cut_line(cut)), ((["lost(seed:)", "hung()"], 2), True))
    expect("a log of something else", unfinished_tests(["Compiling SafeDICore", "Build complete!"]), ([], 0))
    for failure in failures:
        print(failure, file=sys.stderr)
    print("self-test failed" if failures else "self-test passed")
    return 1 if failures else 0


def main(arguments):
    if arguments == ["--self-test"]:
        return self_test()
    if not arguments or any(argument.startswith("--") for argument in arguments):
        print(__doc__, file=sys.stderr)
        return 2
    lines = []
    for path in arguments:
        if path == "-":
            lines += sys.stdin.readlines()
        else:
            with open(path, errors="replace") as log:
                lines += log.readlines()
    names, started = unfinished_tests(lines)
    if names and holds_a_cut_line(lines):
        print("the run's output ends in the middle of a line, so its last block is missing: a test listed here may have passed, its verdict in that block", file=sys.stderr)
    if started == 0:
        print("no test's \"started\" line in the log, so it is not the log of a test run", file=sys.stderr)
        return 2
    for name in names:
        print(name)
    print(f"{len(names)} of {started} started tests did not finish", file=sys.stderr)
    return 1 if names else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
