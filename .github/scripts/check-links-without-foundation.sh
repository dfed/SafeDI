#!/bin/bash
# usage: check-links-without-foundation.sh SCRATCH_DIRECTORY
#
# Links and runs an app that uses SafeDI and imports Foundation nowhere
# (Scripts/link-without-foundation), on Linux, in each way SwiftPM offers:
# dynamically, with `--static-swift-stdlib` and with `-static-executable`.
#
# An app that links SafeDI links what SafeDI's library imports. With
# `import Foundation` in the library, the two static forms failed for every app
# that doesn't import Foundation itself (Swift 6.2.3: "undefined symbol" in
# libFoundation.a), also for one without a lazy value.
#
# The three builds share SCRATCH_DIRECTORY. The second only links again; the third
# compiles again, because `-Xswiftc` changes every module's arguments.
set -euo pipefail

scratch=${1:?usage: check-links-without-foundation.sh SCRATCH_DIRECTORY}
package=$(cd "$(dirname "$0")/../../Scripts/link-without-foundation" && pwd)

# Builds the app with the arguments after $1, names the form $1, and runs it.
check() {
	local form=$1
	shift
	swift build --package-path "$package" --scratch-path "$scratch" --product App "$@"
	local app
	app=$(swift build --package-path "$package" --scratch-path "$scratch" --show-bin-path "$@")/App
	local output
	output=$("$app")
	if [[ $output != "one lamp" ]]; then
		echo "::error::The app linked $form printed \"$output\" instead of \"one lamp\"."
		return 1
	fi
	if ldd "$app" 2>&1 | grep -i foundation; then
		echo "::error::The app linked $form loads Foundation, which neither it nor SafeDI's library needs."
		return 1
	fi
	echo "Linked $form and ran."
}

check "dynamically"
check "with --static-swift-stdlib" --static-swift-stdlib
check "with -static-executable" -Xswiftc -static-executable
