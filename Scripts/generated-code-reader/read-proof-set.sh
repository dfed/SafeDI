#!/bin/bash
# read-proof-set.sh TEXTS.jsonl[.gz] TOOL-412 TOOL-246 FOLDER: one verdict per text on the generated code it brings along, production code and mocks both, into FOLDER/v.tsv.
# READER names the program, else the one beside this file or built here.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
reader="${READER:-$here/read-generated-code}"
[[ -x "$reader" ]] || reader="$here/.build/release/read-generated-code"
texts="$(realpath "$1")" older="$(realpath "$2")" oldest="$(realpath "$3")"
mkdir -p "$4" && cd "$4"
export SWIFT_BACKTRACE=enable=no
python3 -I - "$texts" <<'PYTHON'
import gzip, json, sys
source = gzip.open(sys.argv[1], 'rt') if sys.argv[1].endswith('.gz') else open(sys.argv[1])
with open('hand', 'w') as hand, open('t', 'w') as texts:
    for line in source:
        row = json.loads(line)
        hand.write(json.dumps(row) + '\n')
        row.pop('made')
        texts.write(json.dumps(row) + '\n')
PYTHON
: > mk.bc7985a62 && : > mk.785b6ef88
KEEP=mk.bc7985a62 STATES=1 "$reader" "$older" t g.412 2 > read.log 2>&1 &
KEEP=mk.785b6ef88 STATES=1 "$reader" "$oldest" t g.246 2 > read.246.log 2>&1 &
wait
python3 -I "$here/join-versions.py" in hand mk.bc7985a62 mk.785b6ef88
(STATES=3000 MOCKS=overrides "$reader" - in ov.out 2 >> read.log 2>&1) &
(
	"$reader" - hand p 1
	for mode in 1 passed required; do MOCKS=$mode "$reader" - hand "m.$mode" 1; done
	for version in bc7985a62 785b6ef88; do
		"$reader" - "mk.$version" "pp.$version" 1
		for mode in 1 passed required; do MOCKS=$mode "$reader" - "mk.$version" "mm.$mode.$version" 1; done
	done
) > read.modes.log 2>&1 &
wait
python3 -I "$here/override-verdicts.py" . v.tsv
