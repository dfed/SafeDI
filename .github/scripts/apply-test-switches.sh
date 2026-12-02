#!/bin/bash
# usage: apply-test-switches.sh [--check]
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
# corpus run with them on judges what those paths generate over every seed. A name no file under Tests, Sources, Plugins
# or Scripts holds is refused too: nothing would read it, so the run would test the branch with no switch on and say otherwise.
#
# `--check` refuses the same input and sets nothing. A job runs it right after its checkout, before it builds: the
# step that sets the switches comes after the build, and a dispatch whose names lacked the `SAFEDI_` prefix stopped
# every shard there, after each had built for nothing (about 75 runner-minutes, twice in one evening).
set -euo pipefail

check_only=false
if [ "${1:-}" = --check ]; then
  check_only=true
fi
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
  if ! grep -rqw --include='*.swift' --include='*.py' --include='*.sh' -e "$name" Tests Sources Plugins Scripts 2> /dev/null; then
    echo "::error::$name is read by no file under Tests, Sources, Plugins or Scripts on this branch: the run would test nothing more than a run without it."
    exit 1
  fi
  if $check_only; then
    echo "Switch checked: $name=$value"
    continue
  fi
  echo "$name=$value" >> "$GITHUB_ENV"
  echo "Switch: $name=$value"
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    echo "Ran with \`$name=$value\`." >> "$GITHUB_STEP_SUMMARY"
  fi
done
