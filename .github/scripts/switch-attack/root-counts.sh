#!/bin/bash
# root-counts.sh graph FORCERS_FILE   prints ` roots=L/T mockroots=L/T` for one graph's --tree-forcers-output
# root-counts.sh sum LOG [BAR] [MODE] prints the two summary lines of a gate's all.log and exits 1 where the mock
#                                     count makes the run unclean; MODE is the gate's, production or mocks
# root-counts.sh --self-test
#
# A gate's count of roots laid out from records, by root and not by graph, in two kinds: production roots and seams,
# which the tool lists one a line as `NAME<tab>none` or `NAME<tab>the kinds that forced its tree`, and mock roots,
# which it lists as `mock root<tab>NAME<tab>none` or `mock root<tab>NAME<tab>kinds`, and then, always, the line
# `mock roots listed: N`. That last line is how a graph with no mock root (`mockroots=0/0`) is told from a tool that
# cannot list them (`mockroots=unlisted`, whose mock count is unknown, never 0).
# `sum` counts the accepted graphs alone, SAME, APPROVED and KNOWN, as the count of graphs with every root laid out
# does: a root laid out in a graph whose output is wrong earns nothing. The run is unclean where the tool lists mock
# roots and none is laid out from records, or fewer than BAR are: BAR is the count of the last release candidate for
# the same drawer, seeds, orders and flags. It does not ask for every mock root. A run whose graphs hold no mock root
# at all is unclean in mocks mode, which is meant to draw them, and says so in production mode.
# A tool that lists no mock root cannot pass a release candidate's run unseen: with GATE_RELEASE_CANDIDATE=1 such a
# run is unclean unless GATE_MOCK_RECORDS_MEASURED carries a measurement made another way, as `LAID of ALL, HOW`
# (`7000 of 9000, a build of the head that prints each mock root, flags mv`), whose LAID is then held to the same rule.
set -u
case ${1:-} in
graph)
  awk -F'\t' '/^roots that/ { next }
    /^mock roots listed: / { listed = 1; next }
    $1 == "mock root" { mock++; if ($3 == "none") mockLaid++; next }
    NF { all++; if ($2 == "none") laid++ }
    END { printf " roots=%d/%d mockroots=%s", laid, all, (listed ? mockLaid + 0 "/" mock + 0 : "unlisted") }' "$2" 2>/dev/null || printf ' roots=0/0 mockroots=unlisted'
  ;;
sum)
  awk -v bar="${3:-}" -v mode="${4:-production}" -v candidate="${GATE_RELEASE_CANDIDATE:-0}" -v measured="${GATE_MOCK_RECORDS_MEASURED:-}" '$2 != "SAME" && $2 != "APPROVED" && $2 != "KNOWN" { next }
    { for (i = 5; i <= NF; i++) {
        if ($i ~ /^roots=[0-9]+\/[0-9]+$/) { split(substr($i, 7), p, "/"); laid += p[1]; all += p[2] }
        if ($i ~ /^mockroots=[0-9]+\/[0-9]+$/) { split(substr($i, 11), m, "/"); mockLaid += m[1]; mock += m[2]; listed = 1 }
        if ($i == "mockroots=unlisted") unlisted++ } }
    END {
      printf "production roots and seams laid out from records, in accepted graphs: %d of %d\n", laid, all
      if (!listed) {
        print "mock roots laid out from records: not listed by this tool (its --tree-forcers-output names no mock root)"
        if (measured == "") {
          if (candidate == 1) { print "MOCK ROOTS: a release candidate needs the count, from a tool that lists mock roots or a measurement in GATE_MOCK_RECORDS_MEASURED"; exit 1 }
          exit 0
        }
        if (measured !~ /^[0-9]+ of [0-9]+, ./) { print "MOCK ROOTS: GATE_MOCK_RECORDS_MEASURED is not `LAID of ALL, HOW`: " measured; exit 1 }
        split(measured, parts, " "); mockLaid = parts[1] + 0
        printf "mock roots laid out from records, measured apart: %s%s\n", measured, (bar != "" ? " (the bar is " bar ")" : "")
      } else if (mock == 0) {
        print "mock roots laid out from records: no accepted graph holds a mock root"
        if (mode == "mocks") { print "MOCK ROOTS: a mocks run drew no mock root"; exit 1 }
        exit 0
      } else printf "mock roots laid out from records, in accepted graphs: %d of %d%s\n", mockLaid, mock, (bar != "" ? " (the bar is " bar ")" : "")
      if (mockLaid == 0) { print "MOCK ROOTS: none is laid out from records"; exit 1 }
      if (bar != "" && mockLaid < bar + 0) { printf "MOCK ROOTS: %d laid out from records is below the bar of %s\n", mockLaid, bar; exit 1 }
    }' "$2"
  ;;
--self-test)
  d=$(mktemp -d "${HOME}/root-counts.XXXXXX"); failures=0
  check() { if [ "$2" != "$3" ]; then echo "- $1: expected '$3', got '$2'"; failures=$(( failures + 1 )); fi; }
  printf 'A\tnone\nB\tcycle\tfill\nmock root\tA\tnone\nmock root\tB\tnone\nmock root\tC\trename\nroots that built a tree: 1\nmock roots listed: 3\n' > "$d/f.txt"
  check "a graph with both kinds" "$("$0" graph "$d/f.txt")" " roots=1/2 mockroots=2/3"
  printf 'A\tnone\nroots that built a tree: 0\n' > "$d/f.txt"
  check "a tool that lists no mock root" "$("$0" graph "$d/f.txt")" " roots=1/1 mockroots=unlisted"
  printf 'A\tnone\nroots that built a tree: 0\nmock roots listed: 0\n' > "$d/f.txt"
  check "a listing tool on a graph with no mock root" "$("$0" graph "$d/f.txt")" " roots=1/1 mockroots=0/0"
  printf 'A\tnone\nmock root\tA\tcycle\nmock roots listed: 1\n' > "$d/f.txt"
  check "a graph whose one mock root keeps its tree" "$("$0" graph "$d/f.txt")" " roots=1/1 mockroots=0/1"
  check "a missing file" "$("$0" graph "$d/none.txt")" " roots=0/0 mockroots=unlisted"
  printf '1f SAME 0 0 [none;] roots=1/2 mockroots=2/3\n1r APPROVED 0 0 [none;] entries=1 roots=2/2 mockroots=1/1\n2f ERRSAME 1 1 [] roots=5/5 mockroots=5/5\n' > "$d/log"
  check "a sum skips refused graphs" "$("$0" sum "$d/log" | tr '\n' '|')" "production roots and seams laid out from records, in accepted graphs: 3 of 4|mock roots laid out from records, in accepted graphs: 3 of 4|"
  "$0" sum "$d/log" 3 >/dev/null; check "at the bar" $? 0
  "$0" sum "$d/log" 4 >/dev/null; check "below the bar" $? 1
  printf '1f DIFF 0 0 [none;] roots=1/1 mockroots=3/3\n1r EXITDIFF 0 1 [none;] roots=1/1 mockroots=3/3\n2f KNOWN 0 0 [none;] texts=a,b roots=1/1 mockroots=1/2\n' > "$d/log"
  check "a sum skips graphs that differ" "$("$0" sum "$d/log" | tail -1)" "mock roots laid out from records, in accepted graphs: 1 of 2"
  printf '1f SAME 0 0 [none;] roots=1/1 mockroots=0/0\n1r SAME 0 0 [none;] roots=1/1 mockroots=0/0\n' > "$d/log"
  GATE_RELEASE_CANDIDATE=1 "$0" sum "$d/log" "" production >/dev/null; check "a production run with no mock root is not failed" $? 0
  check "a run with no mock root says so" "$("$0" sum "$d/log" "" production | tail -1)" "mock roots laid out from records: no accepted graph holds a mock root"
  "$0" sum "$d/log" "" mocks >/dev/null; check "a mocks run with no mock root fails" $? 1
  printf '1f SAME 0 0 [none;] roots=1/1 mockroots=0/2\n' > "$d/log"
  "$0" sum "$d/log" >/dev/null; check "no mock root laid out" $? 1
  printf '1f SAME 0 0 [none;] roots=1/1 mockroots=unlisted\n' > "$d/log"
  "$0" sum "$d/log" 10 >/dev/null; check "an unlisted tool is not failed" $? 0
  GATE_RELEASE_CANDIDATE=1 "$0" sum "$d/log" >/dev/null; check "an unlisted tool fails a release candidate" $? 1
  GATE_RELEASE_CANDIDATE=1 GATE_MOCK_RECORDS_MEASURED="7 of 9, counted by hand" "$0" sum "$d/log" 7 >/dev/null; check "a measurement at the bar passes a release candidate" $? 0
  GATE_RELEASE_CANDIDATE=1 GATE_MOCK_RECORDS_MEASURED="7 of 9, counted by hand" "$0" sum "$d/log" 8 >/dev/null; check "a measurement below the bar fails" $? 1
  GATE_RELEASE_CANDIDATE=1 GATE_MOCK_RECORDS_MEASURED="0 of 9, counted by hand" "$0" sum "$d/log" >/dev/null; check "a measurement of none fails" $? 1
  GATE_RELEASE_CANDIDATE=1 GATE_MOCK_RECORDS_MEASURED="plenty" "$0" sum "$d/log" >/dev/null; check "a measurement with no count fails" $? 1
  check "an unlisted tool says so" "$("$0" sum "$d/log" | tail -1)" "mock roots laid out from records: not listed by this tool (its --tree-forcers-output names no mock root)"
  rm -r "$d"
  if [ $failures = 0 ]; then echo "self-test passed"; else echo "self-test failed"; exit 1; fi
  ;;
*) sed -n '2,19p' "$0" >&2; exit 2 ;;
esac
