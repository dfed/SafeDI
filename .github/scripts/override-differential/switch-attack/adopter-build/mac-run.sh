#!/bin/bash
# mac-run.sh SAFEDI_CHECKOUT LABEL OUT
#   SAFEDI_CHECKOUT: a SafeDI checkout as it should ship (for the ship set: 98b4ad784 after `lay-out-mocks.sh all`; for 2.4.5: ae642c3f5).
#   Builds, in debug with the checkout's sourceBuild trait, on this Mac's current Xcode and Swift:
#     1. shopfront (two modules, SwiftPM plugin) and runs its Probe, which calls every mock() once per override field and flat parameter, and once with all of them; output OUT/probe.txt
#     2. Examples/Example Package Integration (swift build)
#     3. Examples/ExampleProjectIntegration and ExampleMultiProjectIntegration (xcodebuild as ci.yml runs it, Debug)
#     4. Examples/ExampleBazelIntegration (bazelisk, ci.yml's two targets, fastbuild and dbg)
#   Compare two labels with: diff OUT_245/probe.txt OUT_ship/probe.txt
set -u
src=$(cd "$1" && pwd); label=$2; out=$(mkdir -p "$3" && cd "$3" && pwd); here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/adopter-$label.XXXX"); mkdir -p "$work/links"; ln -s "$src" "$work/links/SafeDI"
# The Xcode examples name their package "../../../SafeDI", which Xcode resolves from the project's real path, so a symlink
# named SafeDI does not do: they build from a copy of the checkout in a real directory called SafeDI.
rsync -a --exclude .build --exclude .git "$src/" "$work/SafeDI/"
{ sw_vers; xcodebuild -version; swift --version; git -C "$src" rev-parse HEAD; git -C "$src" diff --stat -- Sources Plugins; } > "$out/environment.txt" 2>&1
cp -R "$here/shopfront" "$work/shopfront"; sed "s#@SAFEDI@#$work/links/SafeDI#" "$here/shopfront/Package.swift.in" > "$work/shopfront/Package.swift"; rm "$work/shopfront/Package.swift.in"
(cd "$work/shopfront" && swift build > "$out/shopfront-build.log" 2>&1 && ./.build/debug/Probe > "$out/probe.txt" 2>&1); echo "shopfront exit $?" | tee -a "$out/summary.txt"
cp -R "$src/Examples/Example Package Integration" "$work/pkg"; sed -i '' "s#.package(path: \"../../\"#.package(path: \"$work/links/SafeDI\"#" "$work/pkg/Package.swift"
(cd "$work/pkg" && swift build > "$out/package-example.log" 2>&1); echo "package example exit $?" | tee -a "$out/summary.txt"
for p in ExampleProjectIntegration ExampleMultiProjectIntegration; do  # ci.yml's commands, Debug
  (cd "$work/SafeDI/Examples/$p" && xcrun xcodebuild -resolvePackageDependencies -skipPackagePluginValidation -skipMacroValidation -scheme "$p" > "$out/$p-resolve.log" 2>&1 && xcrun xcodebuild build -skipPackagePluginValidation -skipMacroValidation -scheme "$p" -configuration Debug -derivedDataPath "$work/dd-$p" > "$out/$p.log" 2>&1); echo "$p exit $?" | tee -a "$out/summary.txt"
done
if command -v bazelisk > /dev/null; then  # ci.yml's targets, in fastbuild (as CI) and in dbg (where mocks compile under DEBUG)
  for mode in fastbuild dbg; do
    (cd "$src/Examples/ExampleBazelIntegration" && bazelisk build -c $mode //Subproject:Subproject //ExampleBazelIntegration:ExampleBazelIntegration > "$out/bazel-$mode.log" 2>&1); echo "bazel $mode exit $?" | tee -a "$out/summary.txt"
  done
else echo "bazelisk not installed" | tee -a "$out/summary.txt"; fi
echo "work folder: $work"
