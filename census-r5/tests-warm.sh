#!/bin/bash
# tests-warm.sh for a CI checkout: the productivity tool's flags, without its stale-object check, which a fresh checkout does not need.
set -uo pipefail
filter=$1; shift
cd "$(git rev-parse --show-toplevel)" || exit 2
exec swift test --build-system native -c debug --enable-code-coverage -Xswiftc -enable-testing -Xswiftc -Xllvm \
  -Xswiftc -instrprof-atomic-counter-update-all --traits sourceBuild --filter "$filter" "$@"
