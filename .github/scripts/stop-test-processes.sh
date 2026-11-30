#!/bin/bash
# usage: stop-test-processes.sh DIRECTORY
#
# After a test step, ends what it left running and returns once nothing has
# written under DIRECTORY for five seconds, or after a minute. A test step
# stopped at its time limit leaves its test process and that process's
# compilers and programs running: they were still writing
# `.compile-check-cache/value-outputs` when "Save Passed Compile Checks" read it
# (`gtar: … file changed as we read it`, run 46364212946), so the part lost the
# cache of every check it had compiled. Never fails: the cache only saves time.
directory="$1"
for name in swift-test swiftpm-testing-helper xctest; do
	pkill -TERM -x "$name" 2>/dev/null || true
done
sleep 2
# What the test process started: Xcode's compilers, and the programs the value
# comparison runs from the tests' temporary directory.
for name in swift-test swiftpm-testing-helper xctest swift-frontend swiftc swift-driver clang ld; do
	pkill -KILL -x "$name" 2>/dev/null || true
done
pkill -KILL -f '/SafeDITests/test-run-' 2>/dev/null || true
# On Linux the test process is the bundle itself, `SafeDIPackageTests.xctest`,
# whose name the kernel cuts to fifteen characters, so it is found by its path.
pkill -KILL -f '/SafeDIPackageTests\.xctest' 2>/dev/null || true
marker="$directory/.quiet-since"
for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
	touch "$marker" 2>/dev/null || exit 0
	sleep 5
	if [ -z "$(find "$directory" -newer "$marker" ! -name .quiet-since -print -quit 2>/dev/null)" ]; then
		break
	fi
done
rm -f "$marker"
exit 0
