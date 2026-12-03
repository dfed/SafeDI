---
paths:
  - "Scripts/**/*"
  - "CLI/**/*"
  - ".claude/hooks/**/*"
  - ".claude/skills/**/*"
---

# Scripts, hooks and skills

What each script is for. Read this before running or changing one, and before writing a new one that an existing one already is.

- `./CLI/lint.sh --check` reports what SwiftFormat would change and changes nothing. The committed `PreToolUse` hook (`.claude/hooks/lint-before-push.sh`, wired in `.claude/settings.json`) runs it before `git push`, `gh stack` and `gh pr create`, in the worktree the command runs in, and blocks the command when it fails.
- `.claude/hooks/pre-push` is the same check as a git hook, for a session that started outside the checkout, where Claude Code loads no hook: `git config core.hooksPath .claude/hooks` in a clone (never `--global`, which replaces every other repository’s hooks) makes git refuse a push while `./CLI/lint.sh --check` fails or cannot run. `--self-test` runs inside `pre-review.py --self-test`.
- `Scripts/stacked-pull-request-check.py [--all | BRANCH]` exits 1 when a branch's open pull request contains the head commit of another open pull request and is not based on that one's branch. The rule: a pull request that builds on an open pull request takes that one's branch as its base, lands after it and never contains it, so that its diff shows only its own change, and two changes that must land together are one pull request from the start; `--all` checks every open pull request as GitHub has it. `lint-before-push.sh` runs it on the branch being pushed and blocks the push at exit 1; when GitHub cannot be read (exit 2) the push goes through with a line that the check did not run. The git hook does not run it.
- `Scripts/changed-line-coverage.sh [--full] [--first REGEX]… [--no-rest] [--debug] [BASE]` runs the suites the change touches with coverage (every other test only for lines those leave, `--full` for the whole suite at once; `--first OneTest --no-rest --debug` is the loop for covering a line, seconds a try; generated code is not compiled unless `--compile-checks`), and prints every added or changed line under `Sources/` and `Plugins/` that no test executed (default base `upstream/main` where that remote exists, else `origin/main`).
- `Scripts/fuzz-corpus.sh [--features …] [--seed N] [--iterations M|corpus] [--seeds N,N…] [--release]` runs the graph fuzzer's long run and prints its pin lines.
- `Scripts/fuzzer-coverage-report.sh RUN [BASE]` lists the changed generator lines no fuzzer corpus graph executed, from a run's `fuzzer-coverage` artifact, against another base; `graph-fuzzer.yml`'s `coverage` input makes the report for a commit before review ("Coverage of a change" in `.claude/rules/fuzzer-corpora.md`).
- `Scripts/multi-module-repro.sh [--conditions DEBUG,X] ROOT MODULE…` runs `generate` per module as Bazel and Tuist do and compiles the modules in order.
- `Scripts/unexecuted-lines.py` is "Check Line Coverage on Linux": it needs both test jobs' reports, so it cannot check a local run. `.claude/rules/ci.md` says how to read a CI run's result locally.
- Tools only agents run are skills under `.claude/skills/`: `verify-touched` runs the suites a branch touches, before any full Verify. Before a review, run `pre-review` on the final head and put its block in the hand-back: lint, the touched suites, every fuzzer corpus with its pins on CI when the change owes them, and the lists a reviewer would otherwise ask for (32 of the 49 findings of one day's review rounds were ones an existing command shows).
- `Scripts/generate-time-check.py BASE_TOOL HEAD_TOOL DIRECTORY` is "Check Generate Time on Linux": it times two builds of `SafeDITool` generating synthetic seam, inline and public mock graphs in alternating runs. It fails when the head tool cannot generate a shape; under `--report-measures`, which CI passes, a measure over its limit (wall time, peak memory, `.safedi` size, a growth row) is reported and fails nothing ("Performance measures are reported" in `.claude/rules/ci.md`). `--growth-instructions HEAD_TOOL DIRECTORY` counts the instructions the tool executes generating each growth row at its two sizes (callgrind) against the row's limit.
- `Scripts/perf-watch.py [--before EARLIER_REPORT] REPORT`, or `--commit SHA [--before-commit SHA]`, reads that check's report (a file, or the artifact of a commit's newest CI run) and lists every row over its limit with its ratio and limit, how it moved since the earlier run, and every other row that got worse.
- `Scripts/check-claude-instruction-files.sh` fails when an instruction file could be truncated or would load at launch by mistake, when a rules file is missing from the table under "Where the rest lives", when an instruction file names a Swift symbol no other tracked file contains (`Scripts/check-instruction-symbols.py`), or when reading one tracked file would load more rules than a budget allows (`Scripts/check-instruction-load.py`, whose `--report FILE…` prints what a file loads); "Check Markdown links" runs it.

## CI from a branch

The rules for CI itself are in `.claude/rules/ci.md`, which loads when you read a workflow or a file under `.github/`: which runner a job uses, macOS steps, managing runs, timeouts, containers, `verify.yml`, the coverage gate, stand-ins for required checks. Read it before proposing a CI change from another file. `gh workflow run verify.yml --ref <branch> -f filter=<swift test filter>` runs the Linux test job's build for one branch. `-f switches='SAFEDI_NAME'` sets an environment switch the tests read (`.github/scripts/apply-test-switches.sh`).
