#!/bin/bash
# train-smoke-check.sh [--no-run] [--lines-base FILE] [BASE]     (run in the checkout of the head to judge)
# Compares a head with main where the targeted byte runs cannot: they compare with a release, so a head that shares
# less than main does, in a way the release also differs from, passes them.
#   1. Pins: every `GraphFuzzerLevelFunctionCaptures(...)` literal of the seam smoke seeds in
#      Tests/SafeDIToolFuzzerTests/SafeDIToolGraphFuzzerTests.swift is compared with BASE's (default: the merge
#      base with origin/main). A count that rose on this head fails, whichever commit moved the pin; a count that
#      fell is listed as a note.
#   2. Run: the test that holds those pins, with compile checks skipped. It reads generated text only, so it is the
#      same with and without compiles, and it fails when the head writes other counts than its pins. It runs on the
#      debug coverage build Scripts/changed-line-coverage.sh --debug uses, so one build serves both. --no-run skips it.
# Exit 0: no pin or line count rose and the tests passed. Exit 1: one rose, a seed was newly rejected, or a test failed. Exit 2: usage.
#   3. Lines: where the head holds seamSmokeSeeds_reportGeneratedLineCounts, the same run prints `seam-smoke-lines
#      seed=N files=N lines=N mock-lines=N` or `seam-smoke-lines seed=N rejected` per seed, compared with FILE, the
#      lines the same test printed on main (--lines-base; without it the lines are printed and not judged). A seed
#      whose lines rose, or that main accepts and the head rejects, fails; fewer lines, other files or mock lines,
#      and a newly accepted seed are notes. A head without the test is not judged on lines, which fails nothing.
set -uo pipefail
run=true; lines_base=""
while [[ ${1:-} == --* ]]; do
  case "$1" in
    --no-run) run=false; shift ;;
    --lines-base) lines_base="${2:?--lines-base needs a file}"; shift 2 ;;
    *) echo "train-smoke-check: unknown option $1" >&2; exit 2 ;;
  esac
done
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
  filter='seamSmokeSeeds_judgeLevelFunctionCaptures'
  has_lines=false
  if grep -q 'seamSmokeSeeds_reportGeneratedLineCounts' "$file"; then has_lines=true; filter="$filter|seamSmokeSeeds_reportGeneratedLineCounts"; fi
  mkdir -p .build; log=.build/train-smoke-check.log
  SAFEDI_SKIP_COMPILE_CHECK=1 swift test --build-system native -c debug --enable-code-coverage -Xswiftc -enable-testing \
    -Xswiftc -Xllvm -Xswiftc -instrprof-atomic-counter-update-all --traits sourceBuild \
    --filter "$filter" > "$log" 2>&1
  passed=$?
  grep -v '^seam-smoke-lines ' "$log" | tail -n 25
  [[ $passed -eq 0 ]] || { echo "train-smoke-check: a test failed (log: $log): the head writes other counts than its pins, or the line count test failed"; status=1; }
  if ! $has_lines; then
    echo "lines: NOT JUDGED, the head has no seamSmokeSeeds_reportGeneratedLineCounts (cherry-pick ee4b95f056822c41fda3276ddc403a869c39462e)"
  elif [[ -z $lines_base || ! -f $lines_base ]]; then
    echo "lines: NOT JUDGED, no file of main's lines (--lines-base FILE); the head's:"; grep '^seam-smoke-lines ' "$log" | sort -t= -k2 -n
  else
    python3 -I - "$lines_base" "$log" <<'PYTHON' || status=1
import re, sys
def read(path):
    seeds = {}
    for line in open(path, errors='replace'):
        match = re.match(r'seam-smoke-lines seed=(\d+) (.*)$', line.strip())
        if match:
            rest = match.group(2)
            seeds[int(match.group(1))] = None if rest == 'rejected' else {name: int(value) for name, value in re.findall(r'([\w-]+)=(\d+)', rest)}
    return seeds
base, head = read(sys.argv[1]), read(sys.argv[2])
failures = 0
if not head:
    print('FAIL: the run printed no seam-smoke-lines line'); sys.exit(1)
for seed in sorted(set(base) | set(head)):
    if seed not in head: print(f'note: seed {seed} is in main\'s lines only'); continue
    if seed not in base: print(f'note: seed {seed} is in the head\'s lines only: {head[seed] or "rejected"}'); continue
    old, new = base[seed], head[seed]
    if old is None and new is None: continue
    if new is None: failures += 1; print(f'REJECTED: seed {seed} is accepted on main ({old["lines"]} lines) and rejected on the head'); continue
    if old is None: print(f'note: seed {seed} is rejected on main and accepted on the head ({new["lines"]} lines)'); continue
    if new['lines'] > old['lines']: failures += 1; print(f'ROSE: seed {seed} lines {old["lines"]} -> {new["lines"]} (mock lines {old.get("mock-lines")} -> {new.get("mock-lines")}, files {old.get("files")} -> {new.get("files")})')
    elif new != old: print(f'note: seed {seed} lines {old["lines"]} -> {new["lines"]}, mock lines {old.get("mock-lines")} -> {new.get("mock-lines")}, files {old.get("files")} -> {new.get("files")}')
accepted = [seed for seed in head if head[seed] and base.get(seed)]
print(f'lines: {len(head)} seeds, {failures} rose or newly rejected, total over the {len(accepted)} seeds both accept {sum(base[s]["lines"] for s in accepted)} -> {sum(head[s]["lines"] for s in accepted)}, against {sys.argv[1]}')
sys.exit(1 if failures else 0)
PYTHON
  fi
fi
exit $status
