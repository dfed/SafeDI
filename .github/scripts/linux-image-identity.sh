#!/bin/bash
# usage: linux-image-identity.sh [DIRECTORY]
#
# Prints 16 hexadecimal digits that name the container image a job runs in: a hash of the path, size and
# modification time of every file under /usr, or under DIRECTORY. A file of an image keeps its time in every job that
# pulls it, and an image built again brings new files or new times.
#
# A cache key for a build directory holds it, because the version of the compiler does not tell two images of one tag
# apart. `swift:6.2` named another image from a day between 2026-12-14 and 2026-12-21, with the same `swift --version`:
# every build restored from the older image then compiled swift-syntax again, about 4.5 minutes, and a run on main whose
# commit already had a build saved none, since its key was found.
#
# Run it before a step installs a package, which changes what is under /usr.
set -euo pipefail
directory=${1:-/usr}
# Assigned first, so that a failure to list stops the job.
files=$(find "$directory" \( -type f -o -type l \) -printf '%P %s %T@\n' | LC_ALL=C sort)
if [ -z "$files" ]; then
	echo "::error::No file under ${directory} names the image." >&2
	exit 1
fi
identity=$(printf '%s\n' "$files" | sha256sum | cut -c1-16)
test "${#identity}" -eq 16
echo "$identity"
