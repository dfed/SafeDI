#!/bin/bash
# lay-out-mocks.sh CHECKOUT [all|layout]
# Turns on mock layout from node records in CHECKOUT's SafeDITool sources, for the mock on/off gate. The tool never reads
# SAFEDI_NODE_RECORDS_LAY_OUT_MOCKS (only test support does), so a built tool lays out only when `laysOutMockRoots`
# defaults to `true`: that one line is the switch, found by pattern, not by position, so the edit applies to any head of
# the mock kinds integration whatever moved around it, and fails, naming the file, when the line is gone or appears
# twice. Heads before mock generation read the switch itself (up to 0e0b7fc5f) took the node-record path only when a
# test observed records, so on those the script also adds the switch to that guard; on a later head, whose guard reads
# the switch however it is spelled (marked by a `safedi-mock-gate:` comment from 093dc30df on), it checks only that
# the marker is there or that some guard of the file reads the switch.
# `all` (the default) turns on the four switches the mock gate runs with, as a release with mocks laid out does, and
# as the tests' SAFEDI_NODE_RECORDS_LAY_OUT_MOCKS, _FILLED_CALLS, _SHARE_MOCK_WORLDS and _WRITES_HOMES do:
#   laysOutMockRoots, recordsFilledCalls, sharesMockWorldsInProduction (NodeRecordsObservation.swift) and writesHomes
#   (MockWorldsSharing+Homes.swift).
# Nothing else is to be set by hand: a tool with fewer of them on (mock layout and shared worlds alone, say) is not the
# gate's tool, and its differences are not the gate's. A switch that already reads `true` is left as it is. `layout`
# turns on mock layout alone, to find which of the others a difference comes from; its result is never a gate result.
# The gate is more than the tool. A gate run (local-mock-gate.sh, or graph-fuzzer.yml's `targeted_mocks`) also
#   - draws every graph with gen2.py's `v` flag (GATE_DRAWS=v), which repairs a drawn graph so that SafeDI accepts it:
#     without it about four mock graphs in five are refused by both tools, and seed N is another graph than the gate's;
#   - compares with the same commit built without these edits as the off tool, not a release;
#   - reads approved mock differences with the commit under test's Scripts/node-records-mock-approved-differences.py,
#     and approved production differences with a reader built from its Tests/SafeDIToolTestSupport registry.
# The last lines this script prints say how to run gate.sh, or a slice, the same way.
set -u
root=$1
switches=${2:-all}
case $switches in all | layout) ;; *) echo "lay-out-mocks.sh: the second argument is all or layout" >&2; exit 2 ;; esac
observation=Sources/SafeDICore/Generators/NodeRecords/NodeRecordsObservation.swift
homes=Sources/SafeDICore/Generators/NodeRecords/MockWorldsSharing+Homes.swift
edit() {
  local file=$root/$1 pattern=$2 replacement=$3 count
  count=$(grep -cE "$pattern" "$file")
  if [ "$count" != 1 ]; then echo "lay-out-mocks.sh: $1 has $count lines matching $pattern, not one" >&2; exit 1; fi
  sed -E -i "s/$pattern/$replacement/" "$file"
}
# turn_on FILE DECLARATION: DECLARATION's default becomes `true`, where it is `false`; one already `true` is kept, so
# that a checkout someone turned a switch on in by hand gets the other switches instead of an error.
turn_on() {
  local file=$1 declaration=$2
  if [ "$(grep -cE "^[[:space:]]*$declaration = true$" "$root/$file")" = 1 ] && ! grep -qE "^[[:space:]]*$declaration = false$" "$root/$file"; then
    return
  fi
  edit "$file" "($declaration) = false\$" '\1 = true'
}
turn_on "$observation" '@TaskLocal public static var laysOutMockRoots'
if [ "$switches" = all ]; then
  turn_on "$observation" '@TaskLocal public static var recordsFilledCalls'
  turn_on "$observation" 'static let sharesMockWorldsInProduction'
  turn_on "$homes" '@TaskLocal public static var writesHomes'
fi
orchestration=Sources/SafeDICore/Generators/DependencyTreeGenerator+MockOrchestration.swift
if grep -qF 'safedi-mock-gate:' "$root/$orchestration"; then
  : # The marker above the guard says it takes the node-record path whenever laysOutMockRoots is on.
elif grep -qE 'guard NodeRecordsObservation\.observer != nil else \{' "$root/$orchestration"; then
  edit "$orchestration" 'guard NodeRecordsObservation\.observer != nil else \{' 'guard NodeRecordsObservation.observer != nil || NodeRecordsObservation.laysOutMockRoots else {'
elif ! grep -qE 'guard .*NodeRecordsObservation\.laysOutMockRoots' "$root/$orchestration"; then
  echo "lay-out-mocks.sh: $orchestration has no guard that reads NodeRecordsObservation.laysOutMockRoots, and no older guard to add it to" >&2
  exit 1
fi
# Each switch the mode names now reads `true`, and in `all` none of the four is left `false`.
check() {
  local file=$1 declaration=$2
  grep -qE "^[[:space:]]*$declaration = true$" "$root/$file" || { echo "lay-out-mocks.sh: $file does not read $declaration = true after the edit" >&2; exit 1; }
}
check "$observation" '@TaskLocal public static var laysOutMockRoots'
if [ "$switches" = all ]; then
  check "$observation" '@TaskLocal public static var recordsFilledCalls'
  check "$observation" 'static let sharesMockWorldsInProduction'
  check "$homes" '@TaskLocal public static var writesHomes'
fi
git -C "$root" diff --stat
here=$(cd "$(dirname "$0")" && pwd)
if [ "$switches" = all ]; then
  echo "lay-out-mocks.sh all: laysOutMockRoots, recordsFilledCalls, sharesMockWorldsInProduction and writesHomes are on, the mock gate's four switches (script blob $(git hash-object --no-filters "$0"))."
  echo "To read as the gate does: GATE_MODE=mocks GATE_DRAWS=v $here/gate.sh ON_TOOL OFF_TOOL ..., where OFF_TOOL is this commit built without these edits, and GATE_TESTED_MOCK_READER is this commit's Scripts/node-records-mock-approved-differences.py (or the seam line's, where the hand-back names that reader)."
else
  echo "lay-out-mocks.sh layout: laysOutMockRoots alone is on, not the gate's four switches; a difference found with it is not a gate result."
fi
