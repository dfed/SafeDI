#!/bin/bash
# usage: xcode-compile-check-identity.sh DIRECTORY TEST_ARGUMENT…
#
# On Linux, prints the compile check identity a macOS job computes for this
# checkout with TEST_ARGUMENT…, given what Xcode's compiler and SDK answered on
# a macOS runner (DIRECTORY, which record-xcode-toolchain.sh wrote).
# "Choose How the Xcode 26 Tests Run" counts macOS's passed checks under it.
#
# It runs compile-check-identity.sh itself, unchanged, with an `xcrun` first on
# PATH that answers from DIRECTORY, so the two can never hash different things:
# that script asks `xcrun` for the compiler when one is there, and hashes files
# with `sha256sum`, whose lines are spelled as `shasum -a 256` spells them.
# Changing compile-check-identity.sh instead would change every identity and
# compile every check again on each platform.
#
# The answers are those of the newest macOS run this job can read. After a new
# Xcode or runner image they are the old image's until a macOS job records the
# new ones, and each macOS part compares this identity with its own.
set -euo pipefail
directory=$(cd "$1" && pwd)
shift
for answer in swiftc-version swiftc-print-target-info show-sdk-version show-sdk-build-version; do
	if [ ! -s "$directory/$answer.txt" ]; then
		echo "xcode-compile-check-identity.sh: $directory holds no $answer.txt." >&2
		exit 1
	fi
done
here=$(cd "$(dirname "$0")" && pwd)
# Under the checkout's own ignored build directory, never the system temporary directory.
shim="$here/../../.build/xcode-compile-check-identity"
rm -rf "$shim"
mkdir -p "$shim"
cat > "$shim/xcrun" <<SHIM
#!/bin/bash
case "\$*" in
	'swiftc --version') cat '$directory/swiftc-version.txt' ;;
	'swiftc -print-target-info') cat '$directory/swiftc-print-target-info.txt' ;;
	'--show-sdk-version') cat '$directory/show-sdk-version.txt' ;;
	'--show-sdk-build-version') cat '$directory/show-sdk-build-version.txt' ;;
	*)
		echo "xcrun stand-in: compile-check-identity.sh asked '\$*', which xcode-compile-check-identity.sh does not know." >&2
		exit 1
		;;
esac
SHIM
chmod +x "$shim/xcrun"
identity=$(PATH="$shim:$PATH" "$here/compile-check-identity.sh" "$@")
rm -rf "$shim"
echo "$identity"
