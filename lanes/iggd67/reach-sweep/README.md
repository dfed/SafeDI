# Probe sweep: does any graph reach a line?

Used for NodeRecords+OnlyIfAvailable.swift:535 (iggd67, 12-08) and NodeRecords+FilledCall.swift 809-810 and 858 (place tree, 12-09).

1. In a checkout of the line, make each line you ask about print a marker (`markers-233d128b0.diff` is the one for FilledCall 809/858: a `print` through a tiny private helper, since 810 is a branch of a switch expression and 858 is inside a `guard`). Build a release `SafeDITool` and copy it out: `build.sh` (about 10 minutes on 4 cores).
2. Graphs:
   - the four value corpora, 16,768 JSON graphs: `/root/.cache/value-corporb/{base,seam,public,loops}/` in a container where value-kit is set up (`value-kit.sh setup`); the list is every file of those four folders, `LC_ALL=C sort`ed.
   - VH1's unit-test graphs, 6,220 JSON graphs: `/mnt/project-files/lanes/value-harness/corpora/unit-6220-final.tgz`, extracted; the list is `final/*.json`.
3. `corpus-one.sh REL` prepares one corpus graph as value-kit's touched-one.sh does (one Swift file per module) and runs `~/.cache/value-kit-vh/lpb/gen-g-deps.sh` with the tool; `unit-one.sh REL` runs `unit-one.py`, which keeps a unit graph's files apart (a test can declare one type in two files of different variants) and runs `generate` per module in dependency order. Each prints `REL<TAB>reach|none<TAB>exit codes<TAB>markers seen`.
4. `all.sh` runs both with `xargs -P 4`: about 20 minutes for the corpora and 6 for the unit graphs.

A unit graph whose module fails to generate (227 of 6,220 on 1c17f202c: error tests, and tests whose variants were merged into one graph) still counts a marker printed before the failure. A unit graph runs with no active compilation conditions.
