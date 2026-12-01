#!/bin/bash
# build-approved-production-differences.sh REGISTRY_CHECKOUT OUTPUT_FILE
# Compiles the production gate's reader of approved differences (approved-production-differences.swift beside this
# script) with REGISTRY_CHECKOUT's Tests/SafeDIToolTestSupport/ApprovedDifferences.swift, the registry of the commit
# under test, and with every *Rewrite.swift file and NamesInScope.swift beside it that imports nothing but Foundation (a rewrite the registry
# names may live in a file of its own), into OUTPUT_FILE, linked with the Swift runtime so that a runner without Swift
# runs it. These files import Foundation only, so this is one swiftc call of a few seconds and no package build. Exits 3, having built
# nothing, where swiftc or the registry is missing: gate.sh then judges nothing and a differing graph stays a DIFF.
set -u
if [ $# -ne 2 ]; then echo "usage: build-approved-production-differences.sh REGISTRY_CHECKOUT OUTPUT_FILE" >&2; exit 2; fi
here=$(cd "$(dirname "$0")" && pwd)
registry=$1/Tests/SafeDIToolTestSupport/ApprovedDifferences.swift
command -v swiftc >/dev/null 2>&1 || { echo "build-approved-production-differences.sh: no swiftc" >&2; exit 3; }
[ -f "$registry" ] || { echo "build-approved-production-differences.sh: no $registry" >&2; exit 3; }
# A rewrite the registry names can live in a file of its own beside it (entry 42's `NestedCycleFunctionRewrite.swift`),
# without which the registry does not compile and the gate judges nothing. One that imports more than Foundation is
# left out: this is one swiftc call with no package to import from.
mkdir -p "$(dirname "$2")"
sources=("$registry")
for rewrite in "$1"/Tests/SafeDIToolTestSupport/*Rewrite.swift "$1"/Tests/SafeDIToolTestSupport/NamesInScope.swift; do
	[ -f "$rewrite" ] || continue
	if ! grep -E '^(@testable +)?import +' "$rewrite" | grep -qv -E '^import +Foundation *$'; then sources+=("$rewrite"); fi
done
swiftc -O -swift-version 6 -parse-as-library -static-stdlib "${sources[@]}" "$here/approved-production-differences.swift" -o "$2"
