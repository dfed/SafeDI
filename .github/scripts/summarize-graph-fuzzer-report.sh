#!/bin/bash
# usage: summarize-graph-fuzzer-report.sh REPORT SUMMARY STARTING_SEED ITERATIONS [FEATURES]
#
# Writes a Markdown summary of the graph fuzzer's long-run report to SUMMARY
# and appends it to the job summary. Exits non-zero when a graph failed, a
# known issue went stale, a seed is misfiled under an entry that names more
# than its graph shows, the run reported a problem with itself, the long run
# checked no graphs (it was skipped, renamed, or never built), or the process
# crashed, so the fuzzer cannot go quiet without the job turning red.
set -euo pipefail

report=$1
summary=$2
starting_seed=$3
iterations=$4
features=${5:-}

reproduce() {
  local features_variable=""
  if [ -n "$features" ]; then
    features_variable="SAFEDI_GRAPH_FUZZER_FEATURES=$features "
  fi
  echo "${features_variable}SAFEDI_GRAPH_FUZZER_STARTING_SEED=$1 SAFEDI_GRAPH_FUZZER_ITERATIONS=1 swift test --traits sourceBuild --filter SafeDIToolGraphFuzzerTests/longRun"
}

touch "$report"
graph_count=$(grep -c '^seed ' "$report" || true)
graph_count=${graph_count:-0}
has_problems=false
if grep -q '^problem ' "$report"; then
  has_problems=true
fi
{
  echo "### Graph fuzzer"
  echo
  # What the comparisons left unjudged comes before anything that passed.
  { grep '^not-known ' "$report" || true; } | while read -r _ corpus counts; do
    echo "**Not known** ($corpus corpus): $counts"
    echo
  done
  echo "Started $graph_count graphs ($iterations requested) from seed $starting_seed on $(git -c safe.directory="$PWD" rev-parse HEAD 2>/dev/null || echo 'an unknown commit')."
  echo
  # Under `pipefail`, a grep that finds nothing must not end the script.
  { grep '^problem ' "$report" || true; } | sed 's/^problem /- **Problem:** /'
  if [ "$graph_count" -eq 0 ] && [ "$has_problems" = false ]; then
    echo "**It ran zero graphs.** If the build succeeded, check that \`longRun_findsNoUnknownFailures_whenEnabledByEnvironment\` still exists and reads \`SAFEDI_GRAPH_FUZZER_ITERATIONS\`."
  elif ! grep -q '^completed ' "$report" && [ "$has_problems" = false ]; then
    # Batches run concurrently, so the crash happened in one of the seeds that started and did not finish.
    suspects=$(comm -23 <({ grep '^seed ' "$report" || true; } | cut -d ' ' -f 2 | sort -u) <({ grep '^finished ' "$report" || true; } | cut -d ' ' -f 2 | sort -u) | sort -n | head -n 40 | tr '\n' ' ')
    first_suspect=${suspects%% *}
    echo "**The test process stopped while SafeDITool ran one of seeds ${suspects% }**, which suggests the tool crashed. Reproduce one with \`$(reproduce "${first_suspect:-0}")\`"
  elif grep -q '^completed ' "$report"; then
    echo "Completed $(grep '^completed ' "$report" | sed 's/^completed //')."
  fi
  # What the run cost; "Check Graph Fuzzer Corpus on Linux" adds the shards' lines up per corpus.
  { grep '^cpu ' "$report" || true; } | while read -r _ _ wall process children phases; do
    echo
    echo "Cost: $wall wall seconds; the test process used $process CPU seconds and its child processes $children. Per phase, busy seconds:child CPU seconds:child processes: \`$phases\`."
  done
  echo
  { grep -E '^(failure|stale|misfiled) ' "$report" || true; } | while read -r kind seed reason; do
    if [ "$kind" = failure ]; then
      echo "- **Seed $seed**: $reason. Reproduce with \`$(reproduce "$seed")\`"
    elif [ "$kind" = misfiled ]; then
      # The graph still fails; its entry names a difference it does not show, and the line says where it belongs.
      echo "- **Seed $seed** is listed under an entry that names more than its graph shows ($reason). Reproduce with \`$(reproduce "$seed")\`"
    else
      # The long run writes the remedy after the reason, chosen by the stale issue's shape.
      echo "- **Seed $seed** is a known issue that no longer fails ($reason). Reproduce with \`$(reproduce "$seed")\`"
    fi
  done
  echo
  echo "The test log holds each failing graph's fixture and compiler output. Every failure becomes a hand-written regression test before its fix; see \"Graph fuzzer\" in CLAUDE.md."
} > "$summary"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  cat "$summary" >> "$GITHUB_STEP_SUMMARY"
fi
if [ "$graph_count" -eq 0 ] || ! grep -q '^completed ' "$report" || grep -qE '^(failure|stale|misfiled|problem) ' "$report"; then
  exit 1
fi
