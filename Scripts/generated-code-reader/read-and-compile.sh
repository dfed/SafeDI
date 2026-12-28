#!/bin/bash
# read-and-compile.sh TOOL TOOL-412 TEXTS.jsonl FOLDER [JOBS]: writes each text's code with TOOL, reads its production code, compiles it in Swift 6 and 5, and reads and compiles 412's code where ours isn't right or isn't accepted. The table is FOLDER/table.tsv.
# A row of TEXTS has `id`, `order` and `text`. READER, SWIFT (a toolchain's usr folder, 6.2.3) and RUNTIME name other places than the usual ones.
# Started again with the same FOLDER, it goes on where it stopped.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
reader="${READER:-$here/read-generated-code}"
[[ -x "$reader" ]] || reader="$here/.build/release/read-generated-code"
runtime="${RUNTIME:-$here/runtime}" swift="${SWIFT:-/opt/swift/usr}"
tool="$(realpath "$1")" older="$(realpath "$2")" texts="$(realpath "$3")" jobs="${5:-$(nproc)}"
mkdir -p "$4" && cd "$4"
export SWIFT_BACKTRACE=enable=no SWIFTC="$swift/bin/swiftc" LD_LIBRARY_PATH="$swift/lib/swift/linux"
[[ -e ours.done ]] || { rm -f ours.mk; KEEP=ours.mk "$reader" "$tool" "$texts" ours.out "$jobs" > read.log 2>&1; touch ours.done; }
python3 -I "$here/compile-generated.py" ours.mk ours.compiled.tsv "$runtime" "$jobs"
python3 -I "$here/read-and-compile-table.py" again "$texts"
if [[ -s again.in ]]; then
	rm -f 412.mk
	KEEP=412.mk "$reader" "$older" again.in 412.out "$jobs" >> read.log 2>&1
	touch 412.mk
	python3 -I "$here/compile-generated.py" 412.mk 412.compiled.tsv "$runtime" "$jobs"
fi
python3 -I "$here/read-and-compile-table.py" table "$texts"
