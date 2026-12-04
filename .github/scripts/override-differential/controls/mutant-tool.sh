#!/bin/bash
# mutant-tool.sh: a known-bad SafeDITool for the harness's controls. Runs REAL_TOOL with the same arguments, then rewrites
# the generated code (--combined-output) so that one override kind is ignored, as a generator defect would:
#   MUTANT=builder   every `if let safeDIBuilder = ...` is never taken (a safeDIBuilder override is ignored)
#   MUTANT=stamp     a type's overridden defaultStamp is replaced by a fresh DefaultStamp() (a value override is ignored)
#   MUTANT=nested    a closure that returns a nested mock's overrides is never called (`x?() ?? .init()` becomes `.init()`)
#   MUTANT=swap|nil|fresh|reorder|eager|cached  a value defect, rewritten by mutate.py (its header says how); the sites
#                    it changed are counted in OUTPUT.mutations
# Each must make the matching probes of a graph that draws the kind differ from 2.4.5.
"${REAL_TOOL:?}" "$@"; status=$?
output=""; previous=""
for argument in "$@"; do [ "$previous" = --combined-output ] && output=$argument; previous=$argument; done
[ -n "$output" ] && [ -f "$output" ] || exit $status
case "${MUTANT:?}" in
  builder) sed -i 's/return if let safeDIBuilder = /return if false, let safeDIBuilder = /g' "$output";;
  stamp) # a call of an @autoclosure field, and a stored value passed to an initializer or builder; a local that holds the
         # closure (`let x = safeDIOverrides.a.defaultStamp`) is left, since its calls are what change
    sed -i -E -e 's/[A-Za-z0-9_]*(safeDIOverrides|__overrides)(\.[A-Za-z0-9_]+)*\.defaultStamp\(\)/DefaultStamp()/g' \
      -e 's/([(,] *(defaultStamp: )?)[A-Za-z0-9_]*(safeDIOverrides|__overrides)(\.[A-Za-z0-9_]+)*\.defaultStamp([,)])/\1DefaultStamp()\5/g' "$output";;
  nested) sed -i -E 's/[A-Za-z0-9_.]+\?\(\) \?\? \.init\(\)/.init()/g' "$output";;
  swap|nil|fresh|reorder|eager|cached) # the module's own source is the first file the input CSV lists
    python3 -I "$(dirname "$0")/mutate.py" "$MUTANT" "$output" "$(for a in "$@"; do case $a in *.csv) cut -d, -f1 "$a"; break;; esac; done)" 2>> "$output.mutations";;
  *) echo "unknown MUTANT $MUTANT" >&2; exit 2;;
esac
exit $status
