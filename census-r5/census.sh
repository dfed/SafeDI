#!/bin/bash
# bash /mnt/project-files/productivity/tools/census.sh [--mocks] [--filled-calls] [--worlds WORLDS.txt] [--skip-compile] REPORT.tsv 'TEST FILTER' [swift test arguments]
# Runs a node records census (run in the checkout) with the environment the lead's census-6e72f9ed9 used, so two
# censuses compare: SAFEDI_NODE_RECORDS_LAY_OUT=1, SAFEDI_NODE_RECORDS_REPORT. Since 2026-12-01 the generated code is
# COMPILED by default (SAFEDI_SKIP_COMPILE_CHECK unset, whatever the shell holds): the lead ruled that a row counts as
# laid out only once its text compiles, after an approved entry's records code did not. --skip-compile sets
# SAFEDI_SKIP_COMPILE_CHECK=1 for a quick count, which is not a count of rows laid out. A compile failure does not
# change a report row (the generator writes the row before any test compiles its output): it is a failed test, so
# the script writes the names of the tests that failed to REPORT.tsv.failed-tests.txt, one per line; a row whose
# first column is one of those tests does not count. --mocks adds SAFEDI_NODE_RECORDS_LAY_OUT_MOCKS=1 and
# --filled-calls adds SAFEDI_NODE_RECORDS_FILLED_CALLS=1; without them both are unset, whatever the shell holds.
# Stops at once, exit 4, when a row of the report reads "accepted": that means layout was not on (on 2026-11-30 a
# census ran 45 minutes with the switch unset before anyone read a row). The first line printed is the environment:
# paste it beside the report. Pass the fuzzer's exclusion yourself in the swift test arguments (--skip ...).
#
# Rows go through a pipe (since 2026-11-30 17:33Z). The tests append a row by seeking to the file's end and then
# writing, and they run in parallel: two tests that seek together write over each other, which lost whole tests'
# rows on the shared mount (slow, so the window is wide) and on local disk left rows that begin with one test's name
# and end with another's row. The tests are handed a named pipe instead: a write of one row to a pipe is whole or not
# at all (up to 4,096 bytes on Linux, 512 on macOS), whatever the head, so a base commit's census is as sound as the
# head's. This script collects the pipe on local disk, checks every row has the report's 7 columns, and only then
# copies the report to REPORT.tsv, which may be on the shared mount. Exit 5 when a row is malformed: the report is
# still copied, with the count printed, and its totals are not to be compared.
#
# --worlds WORLDS.txt (2026-12-01, heads that hold b7133468e's report) also writes the mock worlds census: one line
# for each mock root (test, root, `top graph`, `built whole: <reason>` or `built twice`) and a module line of clean
# world fallbacks and worlds laid out again whole, through SAFEDI_MOCK_WORLDS_BUILT_REPORT. That report exists only
# with mock world sharing on, so the option sets SAFEDI_NODE_RECORDS_SHARE_MOCK_WORLDS=1 and implies --mocks. Its
# lines go through a pipe of their own, for the reason above. An empty WORLDS.txt means the head has no such report
# or the filter ran no mock root. Without the option the report's variable is unset, whatever the shell holds.
set -uo pipefail
mocks=; filled=; skip_compile=; worlds=
while [ $# -gt 0 ]; do case "$1" in --mocks) mocks=1; shift ;; --filled-calls) filled=1; shift ;; --skip-compile) skip_compile=1; shift ;; --worlds) worlds=$2; mocks=1; shift 2 ;; *) break ;; esac; done
if [ $# -lt 2 ]; then echo "usage: census.sh [--mocks] [--filled-calls] [--worlds WORLDS.txt] [--skip-compile] REPORT.tsv 'TEST FILTER' [swift test arguments]" >&2; exit 2; fi
report=$1; shift
case "$report" in /*) ;; *) report=$PWD/$report ;; esac
if [ -s "$report" ]; then echo "census.sh: $report exists and is not empty; choose a new file" >&2; exit 2; fi
if [ -n "$worlds" ]; then
	case "$worlds" in /*) ;; *) worlds=$PWD/$worlds ;; esac
	if [ -s "$worlds" ]; then echo "census.sh: $worlds exists and is not empty; choose a new file" >&2; exit 2; fi
fi
work=$(mktemp -d "${HOME}/.census.XXXXXX") || exit 2
pipe=$work/rows.pipe; local_report=$work/report.tsv
mkfifo "$pipe" || exit 2
: > "$local_report"
cat "$pipe" >> "$local_report" &
collector=$!
# Held open for the whole run: each row's writer opens and closes the pipe, and the collector would read the end
# of the file the first time no writer held it.
exec 9> "$pipe"
worlds_collector=
if [ -n "$worlds" ]; then
	worlds_pipe=$work/worlds.pipe; local_worlds=$work/worlds.txt
	mkfifo "$worlds_pipe" || exit 2
	: > "$local_worlds"
	cat "$worlds_pipe" >> "$local_worlds" &
	worlds_collector=$!
	exec 8> "$worlds_pipe"
fi
unset SAFEDI_NODE_RECORDS_LAY_OUT_MOCKS SAFEDI_NODE_RECORDS_FILLED_CALLS SAFEDI_SKIP_COMPILE_CHECK SAFEDI_MOCK_WORLDS_BUILT_REPORT
export SAFEDI_NODE_RECORDS_LAY_OUT=1 SAFEDI_NODE_RECORDS_REPORT=$pipe
[ -n "$skip_compile" ] && export SAFEDI_SKIP_COMPILE_CHECK=1
[ -n "$mocks" ] && export SAFEDI_NODE_RECORDS_LAY_OUT_MOCKS=1
[ -n "$filled" ] && export SAFEDI_NODE_RECORDS_FILLED_CALLS=1
[ -n "$worlds" ] && export SAFEDI_NODE_RECORDS_SHARE_MOCK_WORLDS=1 SAFEDI_MOCK_WORLDS_BUILT_REPORT=$worlds_pipe
echo "census environment: head $(git rev-parse HEAD) LAY_OUT=1 LAY_OUT_MOCKS=${mocks:-unset} FILLED_CALLS=${filled:-unset} SHARE_MOCK_WORLDS=${SAFEDI_NODE_RECORDS_SHARE_MOCK_WORLDS:-unset} WORLDS_REPORT=${worlds:-unset} SKIP_COMPILE_CHECK=${skip_compile:-unset}$([ -n "$skip_compile" ] && echo ' (quick count: rows are NOT shown to compile)' || echo ' (generated code is compiled)') report=$report (rows through a pipe) filter=$*"
finish() {
	exec 9>&-
	wait "$collector" 2>/dev/null
	if [ -n "$worlds_collector" ]; then
		exec 8>&-
		wait "$worlds_collector" 2>/dev/null
		mkdir -p "$(dirname "$worlds")" && cp "$local_worlds" "$worlds" && echo "census.sh: $(wc -l < "$local_worlds") lines of the mock worlds report in $worlds ($(grep -c 'top graph' "$local_worlds") top graph, $(grep -c 'built whole' "$local_worlds") built whole, $(grep -c 'built twice' "$local_worlds") built twice)"
		rm -f "$worlds_pipe" "$local_worlds"
	fi
	rows=$(wc -l < "$local_report")
	malformed=$(awk -F'\t' 'NF != 7 { count++ } END { print count + 0 }' "$local_report")
	# Swift Testing's line for a failed test: "✘ Test name(arguments:) failed after …". A known issue does not fail one.
	sed -n 's/^.*✘ Test \(.*\) failed after .*$/\1/p' "$work/tests.log" | sed 's/ with [0-9][0-9]* test cases\{0,1\}$//' | sort -u > "$work/failed-tests.txt"
	failed_tests=$(wc -l < "$work/failed-tests.txt")
	mkdir -p "$(dirname "$report")" && cp "$local_report" "$report" && cp "$work/failed-tests.txt" "$report.failed-tests.txt" && rm -f "$pipe" "$local_report" "$work/failed-tests.txt" "$work/tests.log" && rmdir "$work"
	echo "census.sh: $rows rows in $report; $malformed malformed; $failed_tests failed tests in $report.failed-tests.txt (their rows do not count${skip_compile:+; compile was skipped, so a failure here is not a compile failure})"
}
bash "$(dirname "$0")/tests-warm.sh" "$@" 9>&- 8>&- > >(tee "$work/tests.log" 9>&- 8>&-) 2>&1 &
tests=$!
while kill -0 "$tests" 2>/dev/null; do
	if awk -F'\t' '$3 == "accepted" { found = 1; exit } END { exit !found }' "$local_report"; then
		echo "census.sh: a row reads \"accepted\": layout is not on in this build or this head ignores the switch. Stopping." >&2
		pkill -TERM -P "$tests" 2>/dev/null; kill -TERM "$tests" 2>/dev/null
		finish
		exit 4
	fi
	sleep 20
done
wait "$tests"; status=$?
finish
echo "census.sh: tests exited $status"
if [ "$malformed" -ne 0 ]; then
	echo "census.sh: $malformed rows do not have 7 columns: a row longer than the pipe writes whole. Do not compare this report's totals." >&2
	[ "$status" -eq 0 ] && status=5
fi
exit $status
