#!/bin/bash
# summarize-long-run.sh LONG_RUN_OUTPUT TITLE NEW_SEEDS_FILE EXIT_STATUS
# The mock gate's summary of one shard of a corpus's long run with mocks laid out from node records. Prints, as
# Markdown for a job summary, the failures' headlines counted and listed by seed, the known ones apart from the NEW
# ones, the long run's EXIT_STATUS, then each NEW issue whole, a seed's or the run's own (a stale or invalid list, a
# problem; its first 60 lines, and the job log holds them whole, in a group). Writes `new-issues.txt` beside
# NEW_SEEDS_FILE, those issues' blocks, each under a `----- NEW issue -----` line, and
# NEW_SEEDS_FILE, one line per seed whose issue is not a known one: the seed, a tab, and its headline, which
# slice-known-issues.py reads.
set -u
if [ $# -ne 4 ]; then echo "usage: summarize-long-run.sh LONG_RUN_OUTPUT TITLE NEW_SEEDS_FILE EXIT_STATUS" >&2; exit 2; fi
long_run=$1 title=$2 new_seeds=$3 status=$4
new_issues=$(dirname "$new_seeds")/new-issues.txt
echo "### $title"
echo '```'
# A seed's line follows the line that records its issue: a known issue's says "recorded a known issue", so
# only the others are failures the run did not expect, which are listed apart from the known ones.
awk '/^↳ Graph fuzzer seed/ { kind = (previous ~ /recorded a known issue/) ? "known" : "NEW" } /^↳ Graph fuzzer seed/ { line = $0; sub(/^↳ Graph fuzzer seed /, "", line); seed = line; sub(/:.*/, "", seed); sub(/^[0-9]*: /, "", line); key = kind " " line; seeds[key] = seeds[key] " " seed; count[key]++ } { previous = $0 } END { for (k in count) printf "%4d %s:%s\n", count[k], k, seeds[k] }' "$long_run" | sort -k2,2r -k1,1rn
# grep -c exits 1 when it counts nothing.
echo "stale known issues: $(grep -c 'no longer fails' "$long_run" || true)"
echo "long run's exit status: $status"
grep -v '^[[:space:]]*$' "$long_run" | tail -3 || true
echo '```'
awk '/^↳ Graph fuzzer seed/ { if (previous !~ /recorded a known issue/) { line = $0; sub(/^↳ Graph fuzzer seed /, "", line); seed = line; sub(/:.*/, "", seed); sub(/^[0-9]*: /, "", line); printf "%s\t%s\n", seed, line } } { previous = $0 }' "$long_run" > "$new_seeds"
# Each NEW issue whole, a seed's or the run's own (a stale or invalid list, a problem): its "recorded an issue" line and every line after it up to the next event line
# (the kind, the reproduction command, the details and the fixture, indented under the `↳` line), since artifact downloads may be blocked and the
# headline alone does not say what differs. The log holds every block whole; the summary the first 60 lines of
# each, within its size limit.
awk '/recorded (an|a known) issue/ { inblock = 1; known = ($0 ~ /recorded a known issue/); header = $0; first = 1; keep = 0; next }
  /^(◇|✘|✔|⚠|Test Suite)/ { inblock = 0; keep = 0; next }
  inblock { if (first) { first = 0; keep = !known; if (keep) print "----- NEW issue -----\n" header } if (keep) print }' "$long_run" > "$new_issues"
if [ -s "$new_issues" ]; then
  { echo "::group::NEW issues, whole"; cat "$new_issues"; echo "::endgroup::"; } >&2
  echo "#### NEW issues (first 60 lines of each; the job log holds them whole)"; echo '```'
  awk '/^----- NEW issue -----$/ { n = 0 } { if (n++ < 61) print }' "$new_issues" | cut -c1-400
  echo '```'
fi
