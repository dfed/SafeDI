#!/bin/bash
# usage: record-xcode-toolchain.sh DIRECTORY
#
# On a macOS runner, writes to DIRECTORY what compile-check-identity.sh asks
# Xcode's compiler and SDK, one file per question, so that a Linux job can
# compute the identity a macOS job of this commit computes
# (xcode-compile-check-identity.sh). The files are exactly what each command
# printed, standard error included where the identity script includes it.
set -euo pipefail
directory="$1"
mkdir -p "$directory"
xcrun swiftc --version > "$directory/swiftc-version.txt" 2>&1
xcrun swiftc -print-target-info > "$directory/swiftc-print-target-info.txt"
xcrun --show-sdk-version > "$directory/show-sdk-version.txt"
xcrun --show-sdk-build-version > "$directory/show-sdk-build-version.txt"
