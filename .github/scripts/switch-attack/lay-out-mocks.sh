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
# `all` (the default) also turns on filled calls, shared mock worlds and mock homes, as a release with mocks laid out
# does; `layout` turns on mock layout alone, to find which of them a difference comes from.
set -u
root=$1
switches=${2:-all}
case $switches in all | layout) ;; *) echo "lay-out-mocks.sh: the second argument is all or layout" >&2; exit 2 ;; esac
edit() {
  local file=$root/$1 pattern=$2 replacement=$3 count
  count=$(grep -cE "$pattern" "$file")
  if [ "$count" != 1 ]; then echo "lay-out-mocks.sh: $1 has $count lines matching $pattern, not one" >&2; exit 1; fi
  sed -E -i "s/$pattern/$replacement/" "$file"
}
edit Sources/SafeDICore/Generators/NodeRecords/NodeRecordsObservation.swift \
  '(@TaskLocal public static var laysOutMockRoots) = false$' '\1 = true'
if [ "$switches" = all ]; then
  edit Sources/SafeDICore/Generators/NodeRecords/NodeRecordsObservation.swift \
    '(@TaskLocal public static var recordsFilledCalls) = false$' '\1 = true'
  edit Sources/SafeDICore/Generators/NodeRecords/NodeRecordsObservation.swift \
    '(static let sharesMockWorldsInProduction) = false$' '\1 = true'
  edit Sources/SafeDICore/Generators/NodeRecords/MockWorldsSharing+Homes.swift \
    '(@TaskLocal public static var writesHomes) = false$' '\1 = true'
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
git -C "$root" diff --stat
