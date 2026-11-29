#!/bin/bash
# usage: apply-test-switches.sh
#
# Sets, for the job's later steps, the environment variables a dispatched run's `switches` input names, so that a run
# can test a branch with a switch its tests read from the environment turned on. SWITCHES holds them, separated by
# spaces: `NAME` sets NAME to 1, and `NAME=VALUE` sets it to VALUE. The input reaches this script through the
# environment and is never interpolated into a shell. A name must begin with `SAFEDI_` and hold only capital letters,
# digits and underscores, and a value only letters, digits, and `_ . , -`, so nothing here can set a variable the
# runner or a tool reads, or write a second line to the file the runner reads. A variable the workflows themselves
# set per job (which graphs a shard draws, where a report or a cache lies) is refused: a switch that changed it would
# make the run test something other than what its jobs' names say. The fuzzer's three switches of how mocks are laid out
# (from node records, sharing mock worlds, writing homes) are no such variable: no job of a corpus run sets them, and a
# corpus run with them on judges what those paths generate over every seed.
set -euo pipefail

read -r -a switches <<< "${SWITCHES:-}"
if [ ${#switches[@]} -eq 0 ]; then
  exit 0
fi
reserved='^SAFEDI_(GRAPH_FUZZER|BASE_COMPARISON|RELEASE_ACCEPTANCE|COMPILE_CHECK|TEST)_|^SAFEDI_SKIP_COMPILE_CHECK$'
mock_layout='^SAFEDI_GRAPH_FUZZER_(LAYS_OUT_MOCK_ROOTS|SHARES_MOCK_WORLDS|WRITES_HOMES)$'
for switch in "${switches[@]}"; do
  if [[ ! $switch =~ ^(SAFEDI_[A-Z0-9_]+)(=([A-Za-z0-9_.,-]*))?$ ]]; then
    echo "::error::'$switch' is not a switch: write SAFEDI_NAME or SAFEDI_NAME=VALUE, where the value holds only letters, digits and _ . , -"
    exit 1
  fi
  name=${BASH_REMATCH[1]}
  if [ -n "${BASH_REMATCH[2]}" ]; then
    value=${BASH_REMATCH[3]}
  else
    value=1
  fi
  if [[ $name =~ $reserved && ! $name =~ $mock_layout ]]; then
    echo "::error::$name is set by the workflow itself and cannot be a switch."
    exit 1
  fi
  echo "$name=$value" >> "$GITHUB_ENV"
  echo "Switch: $name=$value"
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    echo "Ran with \`$name=$value\`." >> "$GITHUB_STEP_SUMMARY"
  fi
done
