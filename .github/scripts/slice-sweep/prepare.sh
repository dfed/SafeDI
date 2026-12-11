#!/bin/bash
# prepare.sh PREPARED HEAD MODE [FIRST LAST]
# For sweep.yml: builds once what every shard of a byte slice needs, as productivity's full-slice batch does on a
# Mac, so that a head's second slice mode is read on Linux runners in minutes instead of waiting for that machine.
# HEAD is the full commit under test, MODE is production or mocks.
#   on/SafeDITool    HEAD's release tool; in mocks mode with lay-out-mocks.sh's edits (the four switches)
#   off/SafeDITool   2.4.5's (SLICE_OFF_COMMIT), built from source by this compiler
#   scripts/         the byte branch's gate scripts (claude/targeted-byte-runs, SLICE_SCRIPTS_REF)
#   readers/         the reader of approved production differences, built from the registry of the reader line
#                    (the mocks-on branch while it exists, else main; SLICE_READER_REF), and that line's reader of
#                    approved mock differences
#   header.txt       what the claim names: head, the tools' build records, base, switches, readers
# Each tool carries the build record claim-block.py writes, so a shard's block names the commit and the switch edits.
set -euo pipefail
prepared=$1; head=${2:?the full commit under test}; mode=${3:?production or mocks}
case $mode in production | mocks) ;; *) echo "MODE is production or mocks" >&2; exit 2 ;; esac
[[ $head =~ ^[0-9a-f]{40}$ ]] || { echo "HEAD must be a full 40-character commit" >&2; exit 2; }
off_commit=${SLICE_OFF_COMMIT:-ae642c3f5d49c86b32afde775f72ebe0d3a9100a}
scripts_ref=${SLICE_SCRIPTS_REF:-claude/targeted-byte-runs}
work=${RUNNER_TEMP:-$HOME/.cache/SafeDITests}/slice-sweep; mkdir -p "$work" "$prepared/on" "$prepared/off" "$prepared/readers"
export TMPDIR=$work/tmp; mkdir -p "$TMPDIR"
git fetch -q --depth 1 origin "$scripts_ref"
scripts_commit=$(git rev-parse FETCH_HEAD)
git worktree add -q --detach "$work/scripts" FETCH_HEAD
cp -R "$work/scripts/.github/scripts/switch-attack" "$prepared/scripts"
reader_ref=${SLICE_READER_REF:-}
if [[ -z $reader_ref ]]; then
  if git fetch -q --depth 1 origin claude/project-thread-dab9up-mocks-on-146 2>/dev/null; then reader_ref=claude/project-thread-dab9up-mocks-on-146; else reader_ref=main; git fetch -q --depth 1 origin main; fi
else git fetch -q --depth 1 origin "$reader_ref"; fi
reader_commit=$(git rev-parse FETCH_HEAD)
git worktree add -q --detach "$work/reader" FETCH_HEAD
bash "$prepared/scripts/build-approved-production-differences.sh" "$work/reader" "$prepared/readers/approved-production-differences"
cp "$work/reader/Scripts/node-records-mock-approved-differences.py" "$prepared/readers/"
check_out() { # check_out NAME COMMIT. One at a time: two fetches into one shallow clone fail on its shallow.lock, and
  # two packages resolving at once both download the release's tool bundle into SwiftPM's one cache, where the second
  # fails on "already exists in file system".
  git fetch -q --depth 1 origin "$2"
  git worktree add -q --detach "$work/$1" FETCH_HEAD
  ( cd "$work/$1" && swift package resolve > "$work/$1-resolve.log" 2>&1 ) || { tail -n 30 "$work/$1-resolve.log" >&2; echo "prepare.sh: the packages of the $1 tool ($2) did not resolve" >&2; exit 1; }
}
check_out on "$head"
check_out off "$off_commit"
build() { # build NAME COMMIT: a release tool with its record, from the tree check_out made
  if [[ $1 == on && $mode == mocks ]]; then bash "$prepared/scripts/lay-out-mocks.sh" "$work/$1" > "$work/lay-out.log" 2>&1 || { cat "$work/lay-out.log" >&2; exit 2; }; fi
  ( cd "$work/$1" && swift build -c release --product SafeDITool > "$work/$1-build.log" 2>&1 ) || { tail -n 30 "$work/$1-build.log" >&2; echo "prepare.sh: the $1 tool ($2) did not build" >&2; exit 1; }
  cp "$work/$1/.build/release/SafeDITool" "$prepared/$1/SafeDITool"
  python3 -I "$prepared/scripts/claim-block.py" record "$prepared/$1/SafeDITool" "$work/$1"
}
build on "$head" &
on_build=$!
build off "$off_commit" &
off_build=$!
wait $on_build; wait $off_build
switches=none; [[ $mode == production ]] || switches="laysOutMockRoots recordsFilledCalls sharesMockWorldsInProduction writesHomes"
{
  echo "head=$head"; echo "mode=$mode"; echo "base=2.4.5 built from source ($off_commit)"; echo "switches=$switches"
  echo "build=$(python3 -I "$prepared/scripts/claim-block.py" build "$prepared/on/SafeDITool")"
  echo "on_uncommitted=$(sed -n 's/^uncommitted //p' "$prepared/on/SafeDITool.build-record")"
  echo "scripts=$scripts_ref $scripts_commit"; echo "reader_line=$reader_ref $reader_commit"
  echo "reader=production $(git hash-object --no-filters "$prepared/readers/approved-production-differences" | cut -c1-12), mocks blob $(git hash-object --no-filters "$prepared/readers/node-records-mock-approved-differences.py")"
  echo "swift=$(swift --version 2>&1 | head -n 1)"
} | tee "$prepared/header.txt"
