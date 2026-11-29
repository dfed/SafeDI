#!/usr/bin/env python3
"""slice-known-issues.py: the mock gate's slice passes with the issues slice-known-issues.txt lists, and only those.

  slice-known-issues.py classify KNOWN PLACE INPUT COUNTS
      Sorts what one job found into the listed issues of PLACE. For a place named `values-…`, INPUT is the
      `new-issues.txt` summarize-long-run.sh writes: blocks that start with `----- NEW issue -----`, one per issue
      of a seed that the tests do not already record as known (a block that names no seed is `other-issues`'s). For the place `rewrite`, INPUT is the `left.txt`
      rewrite-kept-pairs.sh writes: a line per pair the rewrite leaves, and indented lines beneath it. An item (a
      block, or a pair's line with its indented lines) belongs to the first listed issue of the place whose pattern
      is found in it. Writes COUNTS, `<identifier> <count>` per listed issue of the place and `unlisted <count>`,
      prints each unlisted item's first line, and exits 1 when an item is unlisted.

  slice-known-issues.py total KNOWN COUNTS…
      Adds the jobs' COUNTS up and prints, as a Markdown table, each listed issue's count beside the count the list
      gives. Exits 1 when an item was unlisted or when a listed issue was seen more often than listed. A listed
      issue seen less often, or not at all, is noted and passes: a head that holds the issue's fix shows none.

  slice-known-issues.py other-issues LONG_RUN_OUTPUT
      Prints every issue of a long run that is neither a known issue nor a seed's (a seed's are `classify`'s) nor a
      moved pin, and exits 1 when there is one. The slice checks no pins: an issue whose text says a hash or a
      count is pinned, or to re-derive pinned values, is passed over.

  slice-known-issues.py --self-test

KNOWN holds one issue per line, four fields separated by ` | `: an identifier, the place, the most the whole
slice may show (or `any`), and a regular expression. A line that is empty or starts with `#` is a comment.
"""
import collections
import os
import re
import sys
import tempfile


def read_known(path):
    known = []
    for number, line in enumerate(open(path, encoding='utf-8').read().splitlines(), 1):
        if not line.strip() or line.startswith('#'):
            continue
        fields = line.split(' | ', 3)
        if len(fields) != 4 or not (fields[2] == 'any' or fields[2].isdigit()):
            sys.exit('%s:%d: expected `identifier | place | count or any | pattern`' % (path, number))
        known.append((fields[0].strip(), fields[1].strip(), fields[2], re.compile(fields[3])))
    identifiers = [identifier for identifier, _, _, _ in known]
    if len(set(identifiers)) != len(identifiers):
        sys.exit('%s: an identifier is listed twice' % path)
    return known


def items_of(place, text):
    lines = text.splitlines()
    items = []
    if place == 'rewrite':
        for line in lines:
            if line.startswith(' ') and items:
                items[-1].append(line)
            elif line.strip():
                items.append([line])
    else:
        for line in lines:
            if line == '----- NEW issue -----':
                items.append([])
            elif items:
                items[-1].append(line)
        # the run's own issues, which name no seed, are `other-issues`'s
        items = [item for item in items if len(item) > 1 and item[1].startswith('↳ Graph fuzzer seed')]
    return ['\n'.join(item) for item in items if item]


def first_line(place, item):
    if place == 'rewrite':
        return item.splitlines()[0]
    seed_lines = [line for line in item.splitlines() if line.startswith('↳ Graph fuzzer seed')]
    return seed_lines[0] if seed_lines else item.splitlines()[0]


def classify(known_path, place, input_path, counts_path):
    known = [entry for entry in read_known(known_path) if entry[1] == place]
    counts = collections.Counter()
    unlisted = []
    for item in items_of(place, open(input_path, encoding='utf-8', errors='replace').read()):
        for identifier, _, _, pattern in known:
            if pattern.search(item):
                counts[identifier] += 1
                break
        else:
            unlisted.append(first_line(place, item))
    with open(counts_path, 'w', encoding='utf-8') as output:
        for identifier, _, _, _ in known:
            output.write('%s %d\n' % (identifier, counts[identifier]))
        output.write('unlisted %d\n' % len(unlisted))
    for identifier, _, _, _ in known:
        print('%s: %d' % (identifier, counts[identifier]))
    if unlisted:
        print('Not in the list of known issues (%d):' % len(unlisted))
        for line in unlisted:
            print('  ' + line[:300])
        return 1
    return 0


def total(known_path, counts_paths):
    known = read_known(known_path)
    counts = collections.Counter()
    for path in counts_paths:
        for line in open(path, encoding='utf-8').read().splitlines():
            identifier, count = line.rsplit(' ', 1)
            counts[identifier] += int(count)
    problems = []
    notes = []
    print('| Known issue | Where | Listed | Seen |')
    print('|---|---|---|---|')
    for identifier, place, listed, _ in known:
        seen = counts[identifier]
        print('| %s | %s | %s | %d |' % (identifier, place, listed, seen))
        if listed != 'any' and seen > int(listed):
            problems.append('%s was seen %d times; the list allows %s.' % (identifier, seen, listed))
        elif seen == 0:
            notes.append('%s was not seen: its line can go once no head under test shows it.' % identifier)
        elif listed != 'any' and seen < int(listed):
            notes.append('%s was seen %d times, fewer than the %s listed.' % (identifier, seen, listed))
    print('| not in the list | | 0 | %d |' % counts['unlisted'])
    if counts['unlisted']:
        problems.append('%d issues are not in the list; the jobs that found them name them.' % counts['unlisted'])
    print()
    for line in problems + notes:
        print(line)
    return 1 if problems else 0


EVENT = re.compile(r'^(◇|✘|✔|⚠|Test Suite)')
PIN = re.compile(r'pinned|[Rr]e-derive')


def other_issues(long_run_path):
    blocks = []
    for line in open(long_run_path, encoding='utf-8', errors='replace').read().splitlines():
        if re.search(r'recorded an issue', line) and EVENT.match(line):
            blocks.append([line])
        elif EVENT.match(line):
            blocks.append(None)
        elif blocks and blocks[-1] is not None:
            blocks[-1].append(line)
    others = []
    for block in blocks:
        if block is None:
            continue
        text = '\n'.join(block)
        if len(block) > 1 and block[1].startswith('↳ Graph fuzzer seed'):
            continue
        if PIN.search(text):
            continue
        others.append(text)
    if others:
        print('Issues that are neither a seed\'s nor a moved pin (%d):' % len(others))
        for text in others:
            print('\n'.join(text.splitlines()[:20])[:2000])
        return 1
    return 0


def self_test():
    with tempfile.TemporaryDirectory(dir=os.environ.get('RUNNER_TEMP') or os.path.expanduser('~')) as directory:
        def write(name, text):
            path = os.path.join(directory, name)
            open(path, 'w', encoding='utf-8').write(text)
            return path

        known = write('known.txt', '# comment\nA | values-base | 2 | cannot convert\nB | values-base | any | no member\n'
                      'C | rewrite | 1 | ^\\d+[fr]: held: \n')
        issues = write('new-issues.txt', '----- NEW issue -----\nheader\n↳ Graph fuzzer seed 3: does not compile\n  cannot convert\n'
                       '----- NEW issue -----\nheader\n↳ Graph fuzzer seed 4: does not compile\n  cannot convert\n  no member\n'
                       '----- NEW issue -----\nheader\n↳ Graph fuzzer seed 5: does not compile\n  no member\n'
                       '----- NEW issue -----\nheader\n↳ The graphs changed (fixture hash 0x1, pinned 0x2).\n')
        left = write('left.txt', '7f: held: entry 35\n   quoted\n9r: line 4 differs\n   quoted\n')
        base = os.path.join(directory, 'base.counts')
        rewrite = os.path.join(directory, 'rewrite.counts')
        assert classify(known, 'values-base', issues, base) == 0
        assert open(base).read() == 'A 2\nB 1\nunlisted 0\n', open(base).read()
        assert classify(known, 'rewrite', left, rewrite) == 1
        assert open(rewrite).read() == 'C 1\nunlisted 1\n', open(rewrite).read()
        assert total(known, [base, rewrite]) == 1
        clean = write('clean.counts', 'C 1\nunlisted 0\n')
        assert total(known, [base, clean]) == 0
        fixed = write('fixed.counts', 'C 0\nunlisted 0\n')
        assert total(known, [base, fixed]) == 0
        more = write('more.counts', 'A 1\nB 0\nunlisted 0\n')
        assert total(known, [base, more, clean]) == 1
        fewer = write('fewer.counts', 'A 1\nB 0\nunlisted 0\n')
        assert total(known, [fewer, clean]) == 0
        run = write('long-run.txt', '◇ Test longRun() started.\n✘ Test longRun() recorded an issue at X.swift:1:1: Issue recorded\n'
                    '↳ Graph fuzzer seed 3: does not compile\n  details\n'
                    '✘ Test longRun() recorded a known issue at X.swift:1:1: Issue recorded\n↳ something known\n'
                    '✘ Test longRun() recorded an issue at X.swift:2:2: Issue recorded\n'
                    '↳ The generator\'s graphs changed (fixture hash 0x1, pinned 0x2). Re-derive the pinned values.\n'
                    '✘ Test run with 1 test failed.\n')
        assert other_issues(run) == 0
        crash = write('crash.txt', open(run).read() + '✘ Test longRun() recorded an issue at X.swift:3:3: Caught error\n↳ the tool crashed\n')
        assert other_issues(crash) == 1
    print('slice-known-issues.py: self-test passed')
    return 0


def main(arguments):
    if arguments == ['--self-test']:
        return self_test()
    if len(arguments) == 5 and arguments[0] == 'classify':
        return classify(*arguments[1:])
    if len(arguments) == 2 and arguments[0] == 'other-issues':
        return other_issues(arguments[1])
    if len(arguments) >= 3 and arguments[0] == 'total':
        return total(arguments[1], arguments[2:])
    print(__doc__)
    return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
