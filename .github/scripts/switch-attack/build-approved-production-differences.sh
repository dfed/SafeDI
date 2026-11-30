#!/bin/bash
# build-approved-production-differences.sh REGISTRY_CHECKOUT OUTPUT_FILE
# Compiles the production gate's reader of approved differences (approved-production-differences.swift beside this
# script) with REGISTRY_CHECKOUT's Tests/SafeDIToolTestSupport/ApprovedDifferences.swift, the registry of the commit
# under test, with each `*Rewrite.swift` file beside it, into OUTPUT_FILE, linked with the Swift runtime so that a
# runner without Swift runs it. They import Foundation only, so this is one swiftc call of a few seconds and no package
# build. Exits 3, having built nothing, where swiftc or the registry is missing: gate.sh then judges nothing and a
# differing graph stays a DIFF.
set -u
if [ $# -ne 2 ]; then echo "usage: build-approved-production-differences.sh REGISTRY_CHECKOUT OUTPUT_FILE" >&2; exit 2; fi
here=$(cd "$(dirname "$0")" && pwd)
registry=$1/Tests/SafeDIToolTestSupport/ApprovedDifferences.swift
command -v swiftc >/dev/null 2>&1 || { echo "build-approved-production-differences.sh: no swiftc" >&2; exit 3; }
[ -f "$registry" ] || { echo "build-approved-production-differences.sh: no $registry" >&2; exit 3; }
# A rewrite the registry names can live in a file of its own beside it (entry 42's `NestedCycleFunctionRewrite.swift`),
# without which the registry does not compile and the gate judges nothing.
rewrites=("$1"/Tests/SafeDIToolTestSupport/*Rewrite.swift)
[ -f "${rewrites[0]}" ] || rewrites=()
mkdir -p "$(dirname "$2")"
swiftc -O -swift-version 6 -parse-as-library -static-stdlib "$registry" "${rewrites[@]}" "$here/approved-production-differences.swift" -o "$2"
