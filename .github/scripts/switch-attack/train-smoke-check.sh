#!/bin/bash
# train-smoke-check.sh [--no-run] [BASE]     (run in the checkout of the head to judge)
# Compares a head with main where the targeted byte runs cannot: they compare with a release, so a head that shares
# less than main does, in a way the release also differs from, passes them.
#   1. Pins: every `GraphFuzzerLevelFunctionCaptures(...)` literal of the seam smoke seeds in
#      Tests/SafeDIToolFuzzerTests/SafeDIToolGraphFuzzerTests.swift is compared with BASE's (default: the merge
#      base with origin/main). A count that rose on this head fails, whichever commit moved the pin; a count that
#      fell is listed as a note.
#   2. Run: the test that holds those pins, with compile checks skipped. It reads generated text only, so it is the
#      same with and without compiles, and it fails when the head writes other counts than its pins. It runs on the
#      debug coverage build Scripts/changed-line-coverage.sh --debug uses, so one build serves both. --no-run skips it.
# Exit 0: no pin rose and the test passed. Exit 1: a pin rose or the test failed. Exit 2: usage.
# Not covered: generated line counts per seed, which the tests do not report.
set -uo pipefail
run=true; [[ ${1:-} == --no-run ]] && { run=false; shift; }
cd "$(git rev-parse --show-toplevel)" || exit 2
file=Tests/SafeDIToolFuzzerTests/SafeDIToolGraphFuzzerTests.swift
base=${1:-$(git merge-base HEAD origin/main)} || exit 2
git cat-file -e "$base:$file" 2>/dev/null || { echo "train-smoke-check: $base has no $file" >&2; exit 2; }
echo "train-smoke-check: head $(git rev-parse HEAD), base $(git rev-parse "$base")"
status=0
python3 -I - "$base" "$file" <<'PYTHON' || status=1
import re, subprocess, sys
base, path = sys.argv[1:3]
def pins(text):
    found = {}
    table = 0; previous = -1
    for line in text.splitlines():
        match = re.match(r'\s*([0-9_]+): GraphFuzzerLevelFunctionCaptures\((.*)\),?\s*$', line)
        if not match: continue
        seed = int(match.group(1).replace('_', ''))
        if seed <= previous: table += 1
        previous = seed
        found[(table, seed)] = {name: int(value.replace('_', '')) for name, value in re.findall(r'(\w+): ([0-9_]+)', match.group(2))}
    return found
before = pins(subprocess.run(['git', 'show', f'{base}:{path}'], capture_output=True, text=True, check=True).stdout)
after = pins(open(path).read())
rose = fell = 0
for key in sorted(set(before) | set(after)):
    table, seed = key
    if key not in before: print(f'note: seed {seed} (table {table + 1}) is pinned on the head only'); continue
    if key not in after: print(f'note: seed {seed} (table {table + 1}) is pinned on the base only'); continue
    for name in sorted(set(before[key]) | set(after[key])):
        old, new = before[key].get(name, 0), after[key].get(name, 0)
        if new > old: rose += 1; print(f'ROSE: seed {seed} {name} {old} -> {new}')
        elif new < old: fell += 1; print(f'note: seed {seed} {name} fell {old} -> {new}')
print(f'pins: {len(after)} seeds on the head, {rose} counts rose, {fell} fell, against {base[:9]}')
sys.exit(1 if rose else 0)
PYTHON
if $run; then
  SAFEDI_SKIP_COMPILE_CHECK=1 swift test --build-system native -c debug --enable-code-coverage -Xswiftc -enable-testing \
    -Xswiftc -Xllvm -Xswiftc -instrprof-atomic-counter-update-all --traits sourceBuild \
    --filter 'seamSmokeSeeds_judgeLevelFunctionCaptures' 2>&1 | tail -n 25
  [[ ${PIPESTATUS[0]} -eq 0 ]] || { echo "train-smoke-check: the capture pins test failed: the head writes other counts than its pins"; status=1; }
fi
exit $status
