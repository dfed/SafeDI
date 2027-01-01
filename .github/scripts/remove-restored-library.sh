#!/bin/bash
# usage: remove-restored-library.sh BUILD_DIRECTORY…
#        remove-restored-library.sh --self-test DIRECTORY
#
# Removes what an earlier commit’s build left of SafeDI’s library and macros in
# each BUILD_DIRECTORY, so that only this commit’s build can put them there. A
# job calls it after it restores a build directory and before it builds.
#
# SwiftPM’s native build keeps a module in `Modules` when a library is built for
# the target and in `Modules-tool` when it is built for the host, as a test
# product is that depends on a macro. A build command writes only the folders it
# needs, and a restored build directory keeps the others as an older commit left
# them. From #1230 on, "Build Tests on Xcode 26" built the test product alone,
# which wrote `Modules-tool`; main’s `Modules` stayed as it was on 2026-12-04, and
# the compile checks compiled against that module (run 53025929030: "cannot find
# '__safeDI_SharedLazyValue' in scope").
#
# It removes SafeDI’s and SafeDIMacros’ modules, the macro plugin, and the
# objects and dependency records of both targets, and leaves everything else:
# swift-syntax, which is what a restored build directory is for, and SafeDICore
# and the tests, which no compile check reads. It keeps the files SwiftPM writes
# when it plans a build (the output file maps and source lists), because SwiftPM
# may take its plan as current and not write them again. The build then compiles
# the two targets and what depends on them: in run 53025929030, which compiled
# all of them, SafeDIMacros took 7 seconds, SafeDI 4, SafeDIMacrosTests 38 and
# SafeDITests 5.
#
# Prints each path it removes. A BUILD_DIRECTORY that does not exist holds nothing
# to remove: nothing was restored. Runs under bash 3.2, which macOS runners ship.
# `--self-test DIRECTORY` checks it against fixtures it writes under DIRECTORY,
# which it makes and removes; "Check Line Coverage on Linux" runs it.
set -euo pipefail

# Prints, one per line, what to remove below $1.
restored_library() {
	# Modules and the plugin, wherever a build system puts them, by name.
	find "$1" \
		\( -name checkouts -o -name repositories \) -prune -o \
		\( -name 'SafeDI.swiftmodule' -o -name 'SafeDIMacros.swiftmodule' \) -prune -print -o \
		-type f \( -name 'SafeDI.swiftdoc' -o -name 'SafeDI.swiftsourceinfo' -o -name 'SafeDI.abi.json' \
		-o -name 'SafeDIMacros.swiftdoc' -o -name 'SafeDIMacros.swiftsourceinfo' -o -name 'SafeDIMacros.abi.json' \
		-o -name 'SafeDI.o' -o -name 'SafeDIMacros.o' \
		-o -name 'SafeDIMacros-tool' -o -name 'SafeDIMacros' \) -print
	# The two targets’ objects. Xcode and Swift Build name the folder of the whole package `SafeDI.build` too, right
	# under `Intermediates.noindex`, and the folder of the target inside it, so a folder there is not the target’s.
	find "$1" \
		\( -name checkouts -o -name repositories \) -prune -o \
		-type d \( -name 'SafeDI.build' -o -name 'SafeDI-tool.build' -o -name 'SafeDIMacros.build' -o -name 'SafeDIMacros-tool.build' \) -print \
		| while IFS= read -r target; do
			case "$target" in
			*/Intermediates.noindex/SafeDI.build) continue ;;
			esac
			find "$target" -type f \( -name '*.o' -o -name '*.swiftdeps' -o -name '*.priors' \) -print
		done
}

remove() {
	local directory=$1
	if [ ! -d "$directory" ]; then
		echo "No ${directory}: nothing was restored."
		return 0
	fi
	local found path
	# Assigned first, so that a failure to list stops the job.
	found=$(restored_library "$directory" | LC_ALL=C sort -u)
	if [ -z "$found" ]; then
		echo "No library or macros of SafeDI in ${directory}."
		return 0
	fi
	while IFS= read -r path; do
		rm -rf -- "$path"
		echo "Removed $path"
	done <<<"$found"
	found=$(restored_library "$directory")
	if [ -n "$found" ]; then
		echo "::error::An earlier build of SafeDI’s library or macros is still in ${directory}: $(echo "$found" | head -n 1)"
		return 1
	fi
}

self_test() {
	local directory=$1
	if [ -e "$directory" ]; then
		echo "remove-restored-library.sh: $directory exists; name one that does not." >&2
		return 1
	fi
	local file release=".build/triple/release" xcode="derived/Build/Intermediates.noindex/SafeDI.build/Debug"
	local removed=(
		"$release/Modules/SafeDI.swiftmodule"
		"$release/Modules/SafeDI.swiftdoc"
		"$release/Modules-tool/SafeDI.swiftmodule"
		"$release/Modules-tool/SafeDIMacros.swiftmodule"
		"$release/SafeDIMacros-tool"
		"$release/SafeDI.build/SafeDI.o"
		"$release/SafeDI-tool.build/Instantiable.swift.o"
		"$release/SafeDIMacros-tool.build/master.swiftdeps"
		"derived/Build/Products/Debug/SafeDI.swiftmodule/arm64-apple-macos.swiftmodule"
		"derived/Build/Products/Debug/SafeDIMacros"
		"$xcode/SafeDI.build/Objects-normal/arm64/Instantiable.o"
	)
	local kept=(
		".build/checkouts/swift-syntax/SafeDIMacros"
		".build/workspace-state.json"
		"$release/Modules/SwiftSyntax.swiftmodule"
		"$release/Modules/SafeDICore.swiftmodule"
		"$release/SafeDI.build/output-file-map.json"
		"$release/SafeDI.build/sources"
		"$release/SafeDICore.build/SafeDICore.o"
		"$release/SwiftSyntax.build/SwiftSyntax.o"
		"$release/SafeDITool"
		"$xcode/SafeDICore.build/Objects-normal/arm64/Property.o"
	)
	for file in "${removed[@]}" "${kept[@]}"; do
		mkdir -p "$directory/$(dirname "$file")"
		echo built > "$directory/$file"
	done
	local failures=0
	remove "$directory/.build" > /dev/null
	remove "$directory/derived" > /dev/null
	remove "$directory/absent" > /dev/null
	for file in "${removed[@]}"; do
		if [ -e "$directory/$file" ]; then
			echo "remove-restored-library.sh: kept $file." >&2
			failures=$((failures + 1))
		fi
	done
	for file in "${kept[@]}"; do
		if [ ! -e "$directory/$file" ]; then
			echo "remove-restored-library.sh: removed $file." >&2
			failures=$((failures + 1))
		fi
	done
	rm -rf -- "$directory"
	if [ "$failures" -ne 0 ]; then
		return 1
	fi
	echo "remove-restored-library.sh: ${#removed[@]} files removed and ${#kept[@]} kept, as expected."
}

if [ "$#" -eq 0 ]; then
	echo "usage: remove-restored-library.sh BUILD_DIRECTORY…" >&2
	exit 2
fi
if [ "$1" = --self-test ]; then
	self_test "${2:?usage: remove-restored-library.sh --self-test DIRECTORY}"
	exit 0
fi
for directory in "$@"; do
	remove "$directory"
done
