#!/bin/bash
# batch.sh SRC FIRST LAST FLAG OUT: seeds FIRST..LAST both orders through run-any.sh, 8 at a time
S=/tmp/claude-0/-home-user/45c1132a-08a5-5144-89d6-8b793b029698/scratchpad/erased
export PATH=/opt/swift/usr/bin:$PATH TMPDIR=$HOME/.cache/swiftpm-tmp DRAWER_RUNTIME=/tmp/claude-0/-home-user/45c1132a-08a5-5144-89d6-8b793b029698/scratchpad/s100k/rt DRAWER_MACRO_PLUGIN="/home/user/vh-off/.build/debug/SafeDIMacros-tool#SafeDIMacros" ON_TOOL=${ON_TOOL:-/home/user/vh-l2-on/.build/release/SafeDITool} OFF_TOOL=${OFF_TOOL:-/home/user/vh-l2-off/.build/release/SafeDITool} RUN_DIR=${RUN_DIR:-$S/ovr3} LAPS=2
if [ $1 = gen3 ]; then export GEN_FLAG=$4; else export GEN2_FLAG=$4; fi
for s in $(seq $2 $3); do echo "$1 $s f"; echo "$1 $s r"; done | xargs -P 8 -L 1 ${RUNNER:-$S/run-any-stamp.sh} >> $5 2>&1
# keep disk small: drop builds of graphs with nothing to report
for d in $RUN_DIR/v/$1-*; do grep -q "differing 0," <(grep -h "$(basename $d) ::" $5) 2>/dev/null && find "${d:?}/b-on" "${d:?}/b-off" -mindepth 1 ! -name out.txt -exec rm -rf {} + 2>/dev/null; done
echo done $1 $2 $3
