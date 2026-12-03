#!/bin/bash
# Which graphs a gate run left unexplained, so that two runs with the same count can be told apart.
#
# unexplained-set.sh list OUT
#   Prints one line per graph of OUT/all.log that is a DIFF, an EXITDIFF or an ERRDIFF, sorted:
#   `GRAPH KIND on=HASH off=HASH`. A hash is of everything the run kept for that side of the graph under
#   OUT/keep/GRAPH (the generated text, standard error, and for a two-module run each module's files), so a graph
#   whose text changed has another line.
# unexplained-set.sh compare LIST [STANDING]
#   Prints the set's size and hash, and against STANDING (a list an earlier run printed) how many lines are new and
#   how many are gone, then the first twenty of each. A graph whose text changed is one new line and one gone line.
#   With no STANDING, or one that is missing, it says that no standing set was given. It never fails a run: the
#   verdict is the gate's.
# unexplained-set.sh --self-test
set -u
self=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
side() {
  # The hash of one side of a kept graph: its single files, then its directory of modules, by name.
  ( cd "$1" 2>/dev/null || exit 0
    for f in "$2.swift" "$2.err"; do [ -f "$f" ] && { echo "== $f"; cat "$f"; }; done
    [ -d "$2" ] && find "$2" -type f | LC_ALL=C sort | while IFS= read -r f; do echo "== $f"; cat "$f"; done
  ) | sha256sum | cut -c1-16
}
case "${1:-}" in
list)
  out=$2
  grep -E '^[^ ]+ (DIFF|EXITDIFF|ERRDIFF) ' "$out/all.log" 2>/dev/null | cut -d' ' -f1,2 | LC_ALL=C sort | while read -r graph kind; do
    echo "$graph $kind on=$(side "$out/keep/$graph" on) off=$(side "$out/keep/$graph" off)"
  done
  ;;
compare)
  list=$2; standing=${3:-}
  size=$(wc -l < "$list" | tr -d ' '); hash=$(sha256sum < "$list" | cut -c1-16)
  if [ -z "$standing" ] || [ ! -f "$standing" ]; then
    echo "unexplained set: $size graphs, hash $hash; no standing set to compare with (GATE_STANDING names one)"
  else
    new=$(LC_ALL=C comm -23 <(LC_ALL=C sort "$list") <(LC_ALL=C sort "$standing")); gone=$(LC_ALL=C comm -13 <(LC_ALL=C sort "$list") <(LC_ALL=C sort "$standing"))
    count() { [ -z "$1" ] && echo 0 || printf '%s\n' "$1" | wc -l | tr -d ' '; }
    echo "unexplained set: $(count "$new") new, $(count "$gone") gone against the standing set ($size graphs, hash $hash; standing $(wc -l < "$standing" | tr -d ' ') graphs, hash $(LC_ALL=C sort "$standing" | sha256sum | cut -c1-16))"
    [ -z "$new" ] || { echo "new (a graph whose text changed is also listed as gone):"; printf '%s\n' "$new" | head -20 | sed 's/^/  /'; }
    [ -z "$gone" ] || { echo "gone:"; printf '%s\n' "$gone" | head -20 | sed 's/^/  /'; }
  fi
  ;;
--self-test)
  d=$(mktemp -d "${HOME}/unexplained-set.XXXXXX"); failures=0
  check() { if [ "$2" != "$3" ]; then echo "- $1: expected '$3', got '$2'"; failures=$(( failures + 1 )); fi; }
  mkdir -p "$d/keep/7f" "$d/keep/9r/on" "$d/keep/9r/off"
  printf '7f DIFF 0 0 [none;] texts=a,b\n8f SAME 0 0 [none;]\n9r EXITDIFF 0 1 []\n3f KNOWN 0 0 [none;]\n4f ERRSAME 1 1 []\n' > "$d/all.log"
  echo one > "$d/keep/7f/on.swift"; echo base > "$d/keep/7f/off.swift"; echo module > "$d/keep/9r/on/A.swift"; echo module > "$d/keep/9r/off/A.swift"
  "$self" list "$d" > "$d/first.txt"
  check "only unexplained graphs are listed" "$(cut -d' ' -f1,2 "$d/first.txt" | tr '\n' '|')" "7f DIFF|9r EXITDIFF|"
  check "equal module files hash alike apart from the side's name" "$(grep -c 'on=\([0-9a-f]*\) off=\1$' "$d/first.txt")" 0
  check "the same run against itself" "$("$self" compare "$d/first.txt" "$d/first.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 0 new, 0 gone"
  echo two > "$d/keep/7f/on.swift"; "$self" list "$d" > "$d/second.txt"
  check "a changed text under the same seed is new and gone" "$("$self" compare "$d/second.txt" "$d/first.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 1 new, 1 gone"
  echo changed > "$d/keep/9r/on/A.swift"; "$self" list "$d" > "$d/third.txt"
  check "a changed module file is seen" "$("$self" compare "$d/third.txt" "$d/second.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 1 new, 1 gone"
  printf '7f DIFF 0 0 [none;]\n' > "$d/all.log"; "$self" list "$d" > "$d/fourth.txt"
  check "a graph that left the set is gone" "$("$self" compare "$d/fourth.txt" "$d/third.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 0 new, 1 gone"
  check "a graph that joined the set is new" "$("$self" compare "$d/third.txt" "$d/fourth.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 1 new, 0 gone"
  check "no standing set" "$("$self" compare "$d/fourth.txt" | cut -d';' -f2)" " no standing set to compare with (GATE_STANDING names one)"
  check "a missing standing set" "$("$self" compare "$d/fourth.txt" "$d/none.txt" | cut -d';' -f2)" " no standing set to compare with (GATE_STANDING names one)"
  : > "$d/all.log"; "$self" list "$d" > "$d/empty.txt"
  check "an empty set" "$("$self" compare "$d/empty.txt" "$d/fourth.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 0 new, 1 gone"
  "$self" compare "$d/third.txt" "$d/fourth.txt" >/dev/null; check "a comparison never fails the run" $? 0
  rm -r "$d"
  if [ $failures = 0 ]; then echo "self-test passed"; else echo "self-test failed"; exit 1; fi
  ;;
*) sed -n '2,15p' "$self" >&2; exit 2 ;;
esac
