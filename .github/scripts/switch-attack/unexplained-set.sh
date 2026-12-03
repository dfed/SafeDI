#!/bin/bash
# Which graphs a gate run left unexplained, so that two runs with the same count can be told apart.
#
# unexplained-set.sh list OUT
#   Prints one line per graph of OUT/all.log that is a DIFF, an EXITDIFF or an ERRDIFF, sorted:
#   `GRAPH KIND on=HASH off=HASH`. A hash is of that side's generated text and standard error under OUT/keep/GRAPH
#   (for a two-module run, the modules' texts and errors joined), with the run's own directories taken out of the
#   error text, so a graph whose text changed has another line and a second run into another directory has the same.
# unexplained-set.sh compare LIST [STANDING]
#   Prints the set's size and hash, and against STANDING (a list an earlier run printed) how many lines are new and
#   how many are gone, then the first twenty of each. A graph whose text changed is one new line and one gone line.
#   With no STANDING, or one that is missing, it says that no standing set was given. It never fails a run: the
#   verdict is the gate's.
# unexplained-set.sh --self-test
set -u
self=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
side() { # side OUT GRAPH on|off
  # The hash of one side of a kept graph: its generated text and its standard error, with the run's own directories
  # taken out of the error text (a diagnostic names its file by the path under OUT/wN), so that two runs of the same
  # tools into two directories hash alike. Lists of paths, .safedi files and the forcers file are not read.
  real=$(cd "$1" 2>/dev/null && pwd -P)
  for f in "$1/keep/$2/$3.swift" "$1/keep/$2/$3.err"; do
    echo "== ${f##*/}"; [ -f "$f" ] && sed -e "s|$1/w[0-9]*/||g" -e "s|${real:-$1}/w[0-9]*/||g" "$f"
  done | sha256sum | cut -c1-16
}
case "${1:-}" in
list)
  out=$2
  grep -E '^[^ ]+ (DIFF|EXITDIFF|ERRDIFF) ' "$out/all.log" 2>/dev/null | cut -d' ' -f1,2 | LC_ALL=C sort | while read -r graph kind; do
    echo "$graph $kind on=$(side "$out" "$graph" on) off=$(side "$out" "$graph" off)"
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
  mkdir -p "$d/a/keep/7f" "$d/a/keep/9r" "$d/b/keep/7f" "$d/b/keep/9r"
  for run in a b; do
    printf '7f DIFF 0 0 [none;] texts=a,b\n8f SAME 0 0 [none;]\n9r EXITDIFF 0 1 []\n3f KNOWN 0 0 [none;]\n4f ERRSAME 1 1 []\n' > "$d/$run/all.log"
    echo one > "$d/$run/keep/7f/on.swift"; echo base > "$d/$run/keep/7f/off.swift"
    echo "$d/$run/w3/g.swift:4:2: error: refused" > "$d/$run/keep/9r/on.err"; : > "$d/$run/keep/9r/off.err"
    echo "$d/$run/w3/in.csv" > "$d/$run/keep/9r/in.csv"
    "$self" list "$d/$run" > "$d/$run.txt"
  done
  check "only unexplained graphs are listed" "$(cut -d' ' -f1,2 "$d/a.txt" | tr '\n' '|')" "7f DIFF|9r EXITDIFF|"
  check "two runs into two directories list alike" "$("$self" compare "$d/b.txt" "$d/a.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 0 new, 0 gone"
  check "the two lists are the same bytes" "$(cmp -s "$d/a.txt" "$d/b.txt"; echo $?)" 0
  echo two > "$d/b/keep/7f/on.swift"; "$self" list "$d/b" > "$d/second.txt"
  check "a changed text under the same seed is new and gone" "$("$self" compare "$d/second.txt" "$d/a.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 1 new, 1 gone"
  echo "$d/b/w1/g.swift:9:2: error: another" > "$d/b/keep/9r/on.err"; "$self" list "$d/b" > "$d/third.txt"
  check "a changed error text is seen" "$("$self" compare "$d/third.txt" "$d/second.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 1 new, 1 gone"
  echo "$d/b/w2/g.swift:9:2: error: another" > "$d/b/keep/9r/on.err"; "$self" list "$d/b" > "$d/moved.txt"
  check "the same error from another worker is the same" "$("$self" compare "$d/moved.txt" "$d/third.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 0 new, 0 gone"
  printf '7f DIFF 0 0 [none;]\n' > "$d/b/all.log"; "$self" list "$d/b" > "$d/fourth.txt"
  check "a graph that left the set is gone" "$("$self" compare "$d/fourth.txt" "$d/third.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 0 new, 1 gone"
  check "a graph that joined the set is new" "$("$self" compare "$d/third.txt" "$d/fourth.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 1 new, 0 gone"
  check "no standing set" "$("$self" compare "$d/fourth.txt" | cut -d';' -f2)" " no standing set to compare with (GATE_STANDING names one)"
  check "a missing standing set" "$("$self" compare "$d/fourth.txt" "$d/none.txt" | cut -d';' -f2)" " no standing set to compare with (GATE_STANDING names one)"
  : > "$d/b/all.log"; "$self" list "$d/b" > "$d/empty.txt"
  check "an empty set" "$("$self" compare "$d/empty.txt" "$d/fourth.txt" | head -1 | cut -d' ' -f1-6)" "unexplained set: 0 new, 1 gone"
  "$self" compare "$d/third.txt" "$d/fourth.txt" >/dev/null; check "a comparison never fails the run" $? 0
  rm -r "$d"
  if [ $failures = 0 ]; then echo "self-test passed"; else echo "self-test failed"; exit 1; fi
  ;;
*) sed -n '2,15p' "$self" >&2; exit 2 ;;
esac
