#!/bin/bash
# Shows what a Tuist user's incremental build does after an update of SafeDI, with and without the SafeDITool
# listed as an input of the Tuist plugin's script phase.
#
#   nice bash tuist-update-trial.sh REPOSITORY FIXED_COMMIT
#
# REPOSITORY is a checkout of SafeDI that has FIXED_COMMIT; it is only read. FIXED_COMMIT's parent is "without the
# repair". Everything is written to one new folder under ~/Library/Caches, which is deleted at the end, also after a
# failure (KEEP=1 keeps it). Installs nothing. `tuist install` resolves the example's packages as every build of
# SafeDI does, from SwiftPM's cache where they are in it. TUIST=path names another tuist.
#
# "Update" means what an adopter does: the version in Tuist/Package.swift goes from the published 2.4.6 to "2.4.7",
# then `tuist install` and `tuist generate`. That 2.4.7 is FIXED_COMMIT in a local package whose binary target is a
# SafeDITool built here from FIXED_COMMIT.
set -euo pipefail
repository=$(cd "${1:?usage: tuist-update-trial.sh REPOSITORY FIXED_COMMIT}" && pwd)
fixed=$(git -C "$repository" rev-parse --verify "${2:?usage: tuist-update-trial.sh REPOSITORY FIXED_COMMIT}^{commit}")
base=$(git -C "$repository" rev-parse --verify "$fixed^")
tuist=${TUIST:-$HOME/.local/share/mise/installs/tuist/4.183.0/tuist}
[ -x "$tuist" ] || { echo "no tuist at $tuist; set TUIST"; exit 2; }
mkdir -p "$HOME/Library/Caches"
work=$(mktemp -d "$HOME/Library/Caches/SafeDITuistUpdateTrial.XXXXXX")
# Tuist's own cache and state stay in the folder too.
export XDG_CACHE_HOME="$work/xdg-cache" XDG_STATE_HOME="$work/xdg-state" TMPDIR="$work/tmp/"
mkdir -p "$XDG_CACHE_HOME" "$XDG_STATE_HOME" "$TMPDIR"
# The address of the "2.4.7" package. git reads it from this run's folder. A file:// address would make Tuist treat
# SafeDI as a local package, whose test targets it maps too, which it never does for an adopter's.
host="safedi-trial-$(basename "$work" | sed 's/.*\.//' | tr '[:upper:]' '[:lower:]')-$$.invalid"
swiftpm_repositories="$HOME/Library/Caches/org.swift.swiftpm/repositories"

cleanup() {
	status=$?
	if [ "${KEEP:-}" = 1 ]; then echo "kept $work"; exit "$status"; fi
	# SwiftPM caches a clone of the "2.4.7" package and records its revision. Remove only what names this run's host
	# or this run's commit.
	for clone in "$swiftpm_repositories"/[Ss]afe[Dd][Ii]-*; do
		[ -d "$clone" ] || continue
		case "$(git -C "$clone" config --get remote.origin.url 2>/dev/null || true)" in
			*"$host"*) rm -rf "$clone" ;;
		esac
	done
	if [ -n "${release_revision:-}" ]; then
		for record in "$HOME"/Library/org.swift.swiftpm/security/fingerprints/[Ss]afe[Dd][Ii]-*.json "$HOME"/.swiftpm/security/fingerprints/[Ss]afe[Dd][Ii]-*.json; do
			if [ -f "$record" ] && grep -q "$release_revision" "$record"; then rm -f "$record"; fi
		done
	fi
	rm -rf "$work"
	echo "deleted $work"
	exit "$status"
}
trap cleanup EXIT

failures=0
check() { # check DESCRIPTION EXPECTED ACTUAL
	if [ "$2" = "$3" ]; then echo "  PASS $1: $3"; else echo "  FAIL $1: expected $2, got $3"; failures=$((failures + 1)); fi
}

echo "== machine: $(sw_vers -productVersion) $(uname -m), $(xcodebuild -version | tr '\n' ' '), tuist $("$tuist" version)"
echo "== without the repair: $base"
echo "== with the repair:    $fixed"

echo "== build the newer SafeDITool from $fixed and make a local SafeDI 2.4.7 of it"
release="$work/release/SafeDI"
mkdir -p "$release"
git -C "$repository" archive "$fixed" | tar x -C "$release"
swift build --package-path "$release" --scratch-path "$work/tool-build" --product SafeDITool --traits sourceBuild >"$work/tool-build.log" 2>&1 \
	|| { tail -30 "$work/tool-build.log"; echo "the newer tool did not build"; exit 1; }
bundle="$work/bundle/SafeDITool.artifactbundle"
mkdir -p "$bundle/SafeDITool-macos-$(uname -m)/bin"
cp "$(swift build --package-path "$release" --scratch-path "$work/tool-build" --product SafeDITool --traits sourceBuild --show-bin-path)/SafeDITool" "$bundle/SafeDITool-macos-$(uname -m)/bin/SafeDITool"
rm -rf "$work/tool-build"
cat >"$bundle/info.json" <<EOF
{"schemaVersion": "1.0", "artifacts": {"SafeDITool": {"version": "2.4.7", "type": "executable", "variants": [
{"path": "SafeDITool-macos-$(uname -m)/bin/SafeDITool", "supportedTriples": ["$(uname -m)-apple-macosx"]}]}}}
EOF
(cd "$work/bundle" && zip -qry "$release/SafeDITool.artifactbundle.zip" SafeDITool.artifactbundle)
python3 - "$release/Package.swift" <<'EOF'
import re, sys
path = sys.argv[1]
text = open(path).read()
text, count = re.subn(r'(name: "SafeDIToolBinary",\n)\s*url: "[^"]*",\n\s*checksum: "[^"]*",\n', r'\1path: "SafeDITool.artifactbundle.zip",\n', text)
assert count == 1, "binary target not found"
open(path, "w").write(text)
EOF
git -C "$release" init -q
git -C "$release" add -A -f
git -C "$release" -c user.name=trial -c user.email=trial@example.invalid -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -qm 2.4.7
git -C "$release" -c tag.gpgsign=false tag 2.4.7
release_revision=$(git -C "$release" rev-parse HEAD)
{
	if [ -f "$HOME/.gitconfig" ]; then printf '[include]\n\tpath = %s\n' "$HOME/.gitconfig"; fi
	printf '[url "%s"]\n\tinsteadOf = https://%s/SafeDI.git\n' "$release" "$host"
} >"$work/gitconfig"
export GIT_CONFIG_GLOBAL="$work/gitconfig"

plugin_file=TuistPlugins/SafeDITuist/ProjectDescriptionHelpers/SafeDI.swift
bundle_in_example=Tuist/.build/artifacts/safedi/SafeDIToolBinary/SafeDITool.artifactbundle

install_and_generate() {
	"$tuist" install >"$log.install" 2>&1 || { tail -30 "$log.install"; exit 1; }
	"$tuist" generate --no-open >"$log.generate" 2>&1 || { tail -30 "$log.generate"; exit 1; }
}
build_count=0
# The deployment target is the example app's own. Tuist 4.183.0 gives the packages' targets their old ones, which
# Xcode 27 refuses.
# Sets built (yes or no) and ran (the targets whose "Generate SafeDI" phase ran, sorted).
build() {
	build_count=$((build_count + 1))
	build_log="$log.build-$build_count"
	built=yes
	xcodebuild build -skipPackagePluginValidation -skipMacroValidation -workspace ExampleTuistIntegration.xcworkspace \
		-scheme ExampleTuistIntegration -configuration Debug -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath DerivedData \
		MACOSX_DEPLOYMENT_TARGET=14.0 SWIFT_TREAT_WARNINGS_AS_ERRORS=NO CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO >"$build_log" 2>&1 || built=no
	ran=$({ grep -E '^PhaseScriptExecution Generate\\ SafeDI ' "$build_log" || true; } | sed -E "s/.*in target '([^']*)'.*/\1/" | sort -u | paste -sd ' ' -)
	[ -n "$ran" ] || ran=none
}
state() { # the generated files' contents, for "stayed" and "written again"
	find DerivedData/Build -name 'Subproject.safedi' -path '*/SafeDI/*' -exec shasum -a 256 {} \; | cut -c1-16
}
start() { # start NAME COMMIT_OF_THE_PLUGIN: a project on the published 2.4.6, built once
	log="$work/$1"
	checkout="$work/$1-checkout"
	mkdir -p "$checkout"
	git -C "$repository" archive "$fixed" Examples/ExampleTuistIntegration TuistPlugins | tar x -C "$checkout"
	git -C "$repository" show "$2:$plugin_file" >"$checkout/$plugin_file"
	cd "$checkout/Examples/ExampleTuistIntegration"
	# The example allows Xcode 26 only.
	sed -i '' '/compatibleXcodeVersions/d' Tuist.swift
	grep -q 'exact: "2.4.6"' Tuist/Package.swift || { echo "the example no longer pins 2.4.6"; exit 1; }
	build_count=0
	install_and_generate
	echo "  inputs that name the tool: $(cat ExampleTuistIntegration.xcodeproj/project.pbxproj Projects/Subproject/Subproject.xcodeproj/project.pbxproj | grep -c 'SafeDITool-macos-[a-z0-9_]*/bin/SafeDITool",\{0,1\}$' || true)"
	build
	[ "$built" = yes ] || { grep -E 'error:' "$build_log" | head -20; tail -20 "$build_log"; echo "the first build failed"; exit 1; }
	check "first build on 2.4.6 runs the script for" "ExampleTuistIntegration Subproject" "$ran"
	install_and_generate
	build
	check "second build, after another tuist install and generate without a change, builds" yes "$built"
	check "and runs the script for" none "$ran"
}
update() {
	before_tool=$(shasum -a 256 "$bundle_in_example/SafeDITool-macos-$(uname -m)/bin/SafeDITool" | cut -c1-16)
	before_state=$(state)
	python3 - "$host" <<'EOF'
import sys
path = "Tuist/Package.swift"
text = open(path).read()
old = '.package(url: "https://github.com/dfed/SafeDI.git", exact: "2.4.6")'
assert old in text
open(path, "w").write(text.replace(old, '.package(url: "https://%s/SafeDI.git", exact: "2.4.7")' % sys.argv[1]))
EOF
	install_and_generate
	after_tool=$(shasum -a 256 "$bundle_in_example/SafeDITool-macos-$(uname -m)/bin/SafeDITool" | cut -c1-16)
	echo "  tuist install put a new tool in the old one's place: $before_tool -> $after_tool"
	[ "$before_tool" != "$after_tool" ] || { echo "the tool did not change"; exit 1; }
}
edit_app() { printf '\n// An edit after the update.\n' >>ExampleTuistIntegration/Views/NotesApp.swift; }
stayed() { if [ "$(state)" = "$before_state" ]; then echo stayed; else echo "written again"; fi; }

echo
echo "== A. WITHOUT the repair"
start without "$base"
echo " update to the newer SafeDI, plugin unchanged, then build"
update
build
check "build after the update builds" yes "$built"
check "and runs the script for (none = the fault)" none "$ran"
check "the library's .safedi of 2.4.6" stayed "$(stayed)"
echo " edit one file of the app, then build"
edit_app
build
check "builds" no "$built"
echo "  what the developer reads: $(grep -m1 -E 'module info file' "$build_log" | cut -c1-420 || true)"
echo " the way out this release gives: take the repaired plugin over these stale files, tuist generate, build, no clean"
git -C "$repository" show "$fixed:$plugin_file" >"$checkout/$plugin_file"
install_and_generate
build
check "builds" yes "$built"
check "and runs the script for" "ExampleTuistIntegration Subproject" "$ran"
check "the library's .safedi of 2.4.6" "written again" "$(stayed)"

echo
echo "== B. WITH the repair"
start with "$fixed"
echo " update to the newer SafeDI, plugin unchanged, then build"
update
build
check "build after the update builds" yes "$built"
check "and runs the script for" "ExampleTuistIntegration Subproject" "$ran"
check "the library's .safedi of 2.4.6" "written again" "$(stayed)"
echo " build again without a change"
build
check "builds" yes "$built"
check "and runs the script for" none "$ran"
echo " edit one file of the app, then build"
edit_app
build
check "builds" yes "$built"
check "and runs the script for" ExampleTuistIntegration "$ran"
echo " the input paths as Xcode has them:"
grep -h 'bin/SafeDITool"' ExampleTuistIntegration.xcodeproj/project.pbxproj Projects/Subproject/Subproject.xcodeproj/project.pbxproj | sed 's/^[[:space:]]*/  /' || true

echo
if [ "$failures" = 0 ]; then echo "RESULT: every check passed"; else echo "RESULT: $failures checks failed"; exit 1; fi
