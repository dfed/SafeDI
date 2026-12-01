#!/usr/bin/env bash
# Distributed under the MIT License. See LICENSE for details.
#
# Checks that `SafeDITool generate`, run as the SafeDIGenerator plugin runs it, skips generation when nothing it reads
# changed and leaves the bytes a run without a record writes.
#
# Usage: Scripts/verify-generate-skip.sh TOOL SOURCE_DIRECTORY WORK_DIRECTORY
#
# TOOL is a built SafeDITool executable. Every Swift file under SOURCE_DIRECTORY is one module's own file; the script
# copies them into WORK_DIRECTORY, which must not exist, and leaves the copies and outputs there. It runs `scan` and
# `generate --swift-manifest` as the plugin does: the first run writes the record; the second must skip (the record is
# not written again); after a line is inserted above a declaration the third must generate again; and the fourth, with
# the record removed, must write the bytes the third left. It exits non-zero on any difference.
set -euo pipefail

if [ "$#" -ne 3 ]; then
	echo "usage: $0 TOOL SOURCE_DIRECTORY WORK_DIRECTORY" >&2
	exit 2
fi
tool=$1
original_source_directory=$(cd "$2" && pwd)
work_directory=$3
if [ -e "$work_directory" ]; then
	echo "error: $work_directory already exists" >&2
	exit 2
fi
mkdir -p "$work_directory/Output"
work_directory=$(cd "$work_directory" && pwd)
source_directory="$work_directory/Sources"
cp -R "$original_source_directory" "$source_directory"

csv="$work_directory/InputSwiftFiles.csv"
manifest="$work_directory/SafeDIManifest.json"
record="$manifest.safediGenerateRecord"
output="$work_directory/Output"
files=()
while IFS= read -r file; do
	files+=("$file")
done < <(find "$source_directory" -name '*.swift' -type f | LC_ALL=C sort)
(IFS=,; printf '%s' "${files[*]}") > "$csv"

run() {
	"$tool" scan --input-sources-file "$csv" --project-root "$source_directory" --output-directory "$output" --manifest-file "$manifest" --mock-scoped-files "${files[@]}"
	"$tool" generate "$csv" --swift-manifest "$manifest"
}

# A record's identity changes whenever a run writes it: it is removed before generating and moved into place after.
identity() {
	ls -i "$record" | awk '{ print $1 }'
	cksum < "$record"
}

run
[ -f "$record" ] || { echo "error: the first run wrote no record at $record" >&2; exit 1; }
first_record=$(identity)
first_outputs=$(cd "$output" && find . -type f | LC_ALL=C sort | xargs cksum)

run
if [ "$(identity)" != "$first_record" ]; then
	echo "error: the second run generated again though nothing it reads changed" >&2
	exit 1
fi
if [ "$(cd "$output" && find . -type f | LC_ALL=C sort | xargs cksum)" != "$first_outputs" ]; then
	echo "error: the second run changed the outputs" >&2
	exit 1
fi

# A line inserted above a declaration moves it, which the module SafeDI reads records.
declaring_file=$(grep -l '@Instantiable' "${files[@]}" | head -n 1)
{ printf '\n'; cat "$declaring_file"; } > "$declaring_file.moved"
mv "$declaring_file.moved" "$declaring_file"
run
if [ "$(identity)" = "$first_record" ]; then
	echo "error: the run after $declaring_file changed did not generate again" >&2
	exit 1
fi
changed_outputs=$(cd "$output" && find . -type f | LC_ALL=C sort | xargs cksum)

rm "$record"
run
if [ "$(cd "$output" && find . -type f | LC_ALL=C sort | xargs cksum)" != "$changed_outputs" ]; then
	echo "error: a run without a record wrote other bytes than the run that read the old record left" >&2
	exit 1
fi
echo "generate skipped the unchanged run, generated again after a change, and left the bytes a run without a record writes"
