#!/bin/bash
# sweep-prepare.sh PREPARED
# For .github/workflows/sweep.yml: builds once what every shard of the counted-defaults override differential needs,
# into PREPARED: on/SafeDITool (ON_COMMIT, release), off/SafeDITool (OFF_COMMIT, default 2.4.5's
# ae642c3f5, release), rt/ and plugin/SafeDIMacros-tool, both of ON_COMMIT.
# Run from the checkout's root. NOT YET RUN ON A RUNNER (written 2026-12-02 from the lane's container scripts).
set -euo pipefail
prepared=$(mkdir -p "$1" && cd "$1" && pwd)
off_commit=${OFF_COMMIT:-ae642c3f5d49c86b32afde775f72ebe0d3a9100a}
# SwiftPM leaves folders in TMPDIR on every command: keep them out of the system temporary directory and the checkout.
export TMPDIR="$HOME/.cache/SafeDITests/swiftpm"; mkdir -p "$TMPDIR"
mkdir -p "$prepared/on" "$prepared/off" "$prepared/rt" "$prepared/plugin"

on_commit=${ON_COMMIT:-e756161ff76487fc34070612e160c4acd7b92556}
echo "prepare: the on tool, macro plugin and runtime at $on_commit"
on_source="$HOME/.cache/SafeDITests/override-differential-on"
if [ ! -d "$on_source" ]; then
  git fetch -q --depth 1 origin "$on_commit"
  git worktree add -q --detach "$on_source" "$on_commit"
fi
if [ "${FLIP_RECORDS_FILLED_CALLS:-}" = 1 ]; then  # the control: the ship set with recordsFilledCalls off
  sed -i 's/@TaskLocal public static var recordsFilledCalls = true/@TaskLocal public static var recordsFilledCalls = false/' "$on_source/Sources/SafeDICore/Generators/NodeRecords/NodeRecordsObservation.swift"
  grep -q 'recordsFilledCalls = false' "$on_source/Sources/SafeDICore/Generators/NodeRecords/NodeRecordsObservation.swift"
fi
( cd "$on_source" && swift build -c release --traits sourceBuild --product SafeDITool && swift build --traits sourceBuild --target SafeDI )
cp "$on_source/.build/release/SafeDITool" "$prepared/on/SafeDITool"
cp "$on_source/.build/debug/SafeDIMacros-tool" "$prepared/plugin/SafeDIMacros-tool"
find "$on_source/Sources/SafeDI" -name '*.swift' -print0 | xargs -0 swiftc -parse-as-library -emit-library -static -emit-module \
  -module-name SafeDI -enable-testing -Onone -D DEBUG -o "$prepared/rt/libSafeDI.a" -emit-module-path "$prepared/rt/SafeDI.swiftmodule"

echo "prepare: the off tool at $off_commit (release)"
off_source="$HOME/.cache/SafeDITests/override-differential-off"
if [ ! -d "$off_source" ]; then
  git fetch -q --depth 1 origin "$off_commit"
  git worktree add -q --detach "$off_source" "$off_commit"
fi
( cd "$off_source" && { swift build -c release --traits sourceBuild --product SafeDITool || swift build -c release --product SafeDITool; } )
cp "$off_source/.build/release/SafeDITool" "$prepared/off/SafeDITool"
"$prepared/on/SafeDITool" --help > /dev/null && "$prepared/off/SafeDITool" --help > /dev/null
ls -l "$prepared"/*/
