#!/bin/bash
# drawer-value-sweep.sh GATE_OUTPUT WORKERS: drawer-every-field.sh on every graph gate2.sh kept (run the gate with
# GATE_KEEP_APPROVED=1 so reader-approved graphs are probed too), into GATE_OUTPUT/values/. Prints one line per graph
# whose probes differ, the off side failed, or a probe was dropped, then totals. Needs drawer-every-field.sh's
# environment (DRAWER_RUNTIME, DRAWER_MACRO_PLUGIN, swiftc on PATH).
set -u
g=$1; workers=$2; here=$(cd "$(dirname "$0")" && pwd); v=$g/values; mkdir -p "$v"
ls "$g/keep" | sort > "$v/graphs.txt"
probe() { "$here/drawer-every-field.sh" "$g/keep/$1" "$v/$1" > "$v/$1.log" 2>&1; printf '%s\t%s\n' "$1" "$(tail -1 "$v/$1.log")"; }
export -f probe; export g v here
xargs -P "$workers" -I{} bash -c 'probe {}' < "$v/graphs.txt" | sort > "$v/summary.tsv"
grep -v -P '\tprobes [0-9]+, dropped 0, differing 0, unhonored off 0: $' "$v/summary.tsv"
total=$(wc -l < "$v/summary.tsv"); clean=$(grep -c -P '\tprobes [0-9]+, dropped 0, differing 0, unhonored off 0: $' "$v/summary.tsv")
probes=$(grep -oP '\tprobes \K[0-9]+' "$v/summary.tsv" | paste -sd+ | bc)
echo "graphs probed $total, clean $clean, probes $probes"
