#!/bin/bash

# What release acceptance compares with and which seeds a release cut draws,
# read from two tracked files so that neither is written into a workflow:
#
#   .github/last-stable-release.txt            the last stable release, one line.
#       Scripts/update-version.sh writes it when a stable release is
#       published, so the publish commit moves the comparison to the release
#       it tags.
#   .github/release-acceptance-seed-ranges.tsv the seed range of every release
#       cut's run, one row a run: first seed, count, label. A run of a cut
#       draws seeds no run judged before; a pull request draws the corpora's
#       own (no starting seed).
#
# Usage:
#   release-acceptance-inputs.sh last-release
#       Prints `OLDER_RELEASE=<release>` and `OLDER_RELEASE_COMMIT=<commit its
#       tag names>`, for "$GITHUB_ENV". Fails when the file does not name one
#       stable release, when the repository has no such tag, or when a newer
#       stable tag exists: a branch cut before a release merges main, whose
#       publish commit names the new release, before it is compared.
#   release-acceptance-inputs.sh check-seeds [STARTING_SEED]
#       Passes with no starting seed or 0. Otherwise the seed must be the
#       first seed of the file's last row, that row must overlap no other, and
#       the checked-out commit must be the one that added the row: a commit
#       made after a run needs a new row, so a fix is never judged again on
#       the seeds that found the defect alone. Needs the commit's parent
#       (`fetch-depth: 2`).
#   release-acceptance-inputs.sh next-seeds LABEL
#       Appends the next unused range and prints its first seed. Commit the
#       file as the cut's last commit, then dispatch
#       `gh workflow run graph-fuzzer.yml --ref <branch> -f release_acceptance=true -f starting_seed=<seed>`.
#   release-acceptance-inputs.sh judged-commit VERSION COMMIT WORKFLOW
#       Passes when the file's last row is labelled VERSION and a run of
#       WORKFLOW (a workflow's file name) on exactly COMMIT passed with a
#       passed "Release Acceptance from Seed <the row's first seed> / Check
#       Release Acceptance on Linux" job: the commit about to be published is
#       the one judged on its cut's new seeds. Reads the runs with `gh api`
#       (GH_TOKEN, GITHUB_REPOSITORY).
#   release-acceptance-inputs.sh --self-test
#
# RELEASE_ACCEPTANCE_ROOT names another directory holding the two files,
# RELEASE_ACCEPTANCE_TAGS a file of `git ls-remote --tags` lines, and
# RELEASE_ACCEPTANCE_RUNS a directory holding `runs.tsv` (a run's id and
# conclusion a line) and each run's `jobs-<id>.tsv` (a job's name and
# conclusion a line), for the self-test.

set -euo pipefail

root=${RELEASE_ACCEPTANCE_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}
release_file=$root/.github/last-stable-release.txt
ranges_file=$root/.github/release-acceptance-seed-ranges.tsv
# Every corpus counts from the same first seed, and the largest draws 5000.
range_count=5000
# Clear of the seeds the corpora and the refusal hunts have drawn.
first_range_start=100000000

fail() {
    echo "::error::$1" >&2
    exit 1
}

tags() {
    if [ -n "${RELEASE_ACCEPTANCE_TAGS:-}" ]; then
        cat "$RELEASE_ACCEPTANCE_TAGS"
    else
        git -c safe.directory="$root" -C "$root" ls-remote --tags origin
    fi
}

# The file's rows: `start<TAB>count<TAB>label`, comments and blank lines left out.
rows() {
    grep -v -E '^(#|$)' "$ranges_file" || true
}

check_rows() {
    rows | awk -F '\t' '
        NF != 3 || $1 !~ /^[0-9]+$/ || $2 !~ /^[0-9]+$/ || $3 == "" { print "row " NR " is not `first seed<TAB>count<TAB>label`: " $0; bad = 1; next }
        { start[NR] = $1; end[NR] = $1 + $2 }
        END {
            for (i = 1; i <= NR; i++) for (j = i + 1; j <= NR; j++)
                if (i in start && j in start && start[i] < end[j] && start[j] < end[i]) { print "rows " i " and " j " overlap"; bad = 1 }
            exit bad
        }'
}

last_release() {
    [ -f "$release_file" ] || fail "$release_file is missing."
    release=$(cat "$release_file")
    [[ $release =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail ".github/last-stable-release.txt must hold one stable release such as 2.4.6 on one line; it holds: $release"
    listed=$(tags)
    commit=$(awk -v ref="refs/tags/$release" '$2 == ref { print $1 }' <<< "$listed")
    # An annotated tag lists the commit it names on a second line.
    peeled=$(awk -v ref="refs/tags/$release^{}" '$2 == ref { print $1 }' <<< "$listed")
    commit=${peeled:-$commit}
    [[ $commit =~ ^[0-9a-f]{40}$ ]] || fail "The repository has no tag $release, which .github/last-stable-release.txt names."
    newest=$(awk '{ sub("refs/tags/", "", $2); print $2 }' <<< "$listed" | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -t . -k 1,1n -k 2,2n -k 3,3n | tail -n 1)
    [ "$newest" = "$release" ] || fail "Release acceptance compares with the last stable release. .github/last-stable-release.txt names $release, and $newest has been published since: merge main, whose publish commit names $newest, into this branch."
    echo "OLDER_RELEASE=$release"
    echo "OLDER_RELEASE_COMMIT=$commit"
}

check_seeds() {
    seed=${1:-}
    if [ -z "$seed" ] || [ "$seed" = 0 ]; then
        echo "No starting seed: the corpora's own seeds."
        return 0
    fi
    [[ $seed =~ ^[0-9]+$ ]] || fail "The starting seed must be a whole number; it is: $seed"
    problems=$(check_rows) || fail ".github/release-acceptance-seed-ranges.tsv: $problems"
    last=$(rows | tail -n 1)
    [ "$(cut -f 1 <<< "$last")" = "$seed" ] || fail "Starting seed $seed is not the first seed of the last row of .github/release-acceptance-seed-ranges.tsv ($last). A release cut's run draws seeds no run judged before: run .github/scripts/release-acceptance-inputs.sh next-seeds <label>, commit the file, and dispatch with the seed it prints."
    [ "$(cut -f 2 <<< "$last")" = "$range_count" ] || fail "The last row of .github/release-acceptance-seed-ranges.tsv must count $range_count seeds: $last"
    if [ -z "${RELEASE_ACCEPTANCE_ROOT:-}" ]; then
        git -c safe.directory="$root" -C "$root" rev-parse -q --verify 'HEAD^' > /dev/null || fail "This check needs the commit's parent: check out with fetch-depth 2."
        added=$(git -c safe.directory="$root" -C "$root" diff 'HEAD^' HEAD -- .github/release-acceptance-seed-ranges.tsv | grep -E '^\+[0-9]' | cut -c 2- || true)
        [ "$added" = "$last" ] || fail "The commit being judged must be the one that added the row $last to .github/release-acceptance-seed-ranges.tsv. A commit made since then is judged on a new range: run next-seeds again as the cut's last commit."
    fi
    echo "Seeds $seed to $((seed + range_count - 1)), recorded as: $last"
}

next_seeds() {
    label=${1:-}
    [[ $label =~ ^[A-Za-z0-9._-]+$ ]] || fail "next-seeds needs a label of letters, digits, dots, hyphens and underscores, such as the version being cut."
    problems=$(check_rows) || fail ".github/release-acceptance-seed-ranges.tsv: $problems"
    next=$(rows | awk -F '\t' -v first="$first_range_start" 'BEGIN { next_start = first } $1 + $2 > next_start { next_start = $1 + $2 } END { print next_start }')
    printf '%s\t%s\t%s\n' "$next" "$range_count" "$label" >> "$ranges_file"
    echo "$next"
}

# A run of the workflow on the commit a line: id, conclusion.
runs_of() {
    if [ -n "${RELEASE_ACCEPTANCE_RUNS:-}" ]; then
        cat "$RELEASE_ACCEPTANCE_RUNS/runs.tsv"
    else
        gh api --paginate "repos/$GITHUB_REPOSITORY/actions/workflows/$2/runs?head_sha=$1&per_page=100" --jq '.workflow_runs[] | [.id, .conclusion // "none"] | @tsv'
    fi
}

# A job of the run's latest attempt a line: name, conclusion.
jobs_of() {
    if [ -n "${RELEASE_ACCEPTANCE_RUNS:-}" ]; then
        cat "$RELEASE_ACCEPTANCE_RUNS/jobs-$1.tsv"
    else
        gh api --paginate "repos/$GITHUB_REPOSITORY/actions/runs/$1/jobs?filter=latest&per_page=100" --jq '.jobs[] | [.name, .conclusion // "none"] | @tsv'
    fi
}

judged_commit() {
    version=${1:-}
    commit=${2:-}
    workflow=${3:-}
    [ -n "$version" ] || fail "judged-commit needs the version being published."
    [[ $commit =~ ^[0-9a-f]{40}$ ]] || fail "judged-commit needs the full commit being published; it got: $commit"
    [[ $workflow =~ ^[A-Za-z0-9._-]+$ ]] || fail "judged-commit needs the file name of the workflow whose runs judge a cut."
    problems=$(check_rows) || fail ".github/release-acceptance-seed-ranges.tsv: $problems"
    last=$(rows | tail -n 1)
    how="Run .github/scripts/release-acceptance-inputs.sh next-seeds $version, commit the file as the cut's last commit, dispatch $workflow with release_acceptance and the seed it prints, and publish that commit once the run passes."
    [ -n "$last" ] && [ "$(cut -f 3 <<< "$last")" = "$version" ] || fail "The last row of .github/release-acceptance-seed-ranges.tsv is not labelled $version (${last:-the file has no row}), so no run judged this release on seeds of its own. $how"
    seed=$(cut -f 1 <<< "$last")
    verdict="Release Acceptance from Seed $seed / Check Release Acceptance on Linux"
    runs=$(runs_of "$commit" "$workflow")
    seen=""
    while IFS=$'\t' read -r run conclusion; do
        [ -n "$run" ] || continue
        jobs=$(jobs_of "$run")
        state=$(awk -F '\t' -v name="$verdict" '$1 == name { print $2 }' <<< "$jobs" | tail -n 1)
        [ -n "$state" ] || continue
        if [ "$conclusion" = success ] && [ "$state" = success ]; then
            echo "Run $run of $workflow judged $commit on seeds $seed to $((seed + range_count - 1)) and passed."
            return 0
        fi
        seen="$seen run $run (run: $conclusion, its check: $state)"
    done <<< "$runs"
    fail "No run of $workflow on $commit passed release acceptance from seed $seed, the range .github/release-acceptance-seed-ranges.tsv records for $version.${seen:+ Found:$seen.} A commit is published only after the run that judged that exact commit on its cut's seeds passed. $how"
}

self_test() {
    script=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
    scratch=$(mktemp -d "${RUNNER_TEMP:-$HOME}/release-acceptance-inputs.XXXXXX")
    trap 'rm -rf "$scratch"' EXIT
    mkdir -p "$scratch/.github"
    export RELEASE_ACCEPTANCE_ROOT=$scratch RELEASE_ACCEPTANCE_TAGS=$scratch/tags
    printf '%s\trefs/tags/%s\n' aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa 2.4.5 bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb 2.4.6 cccccccccccccccccccccccccccccccccccccccc 2.5.0-rc-1 dddddddddddddddddddddddddddddddddddddddd 2.4.10-alpha-1 > "$scratch/tags"
    printf '# comment\n' > "$scratch/.github/release-acceptance-seed-ranges.tsv"
    expect() {
        wanted=$1
        shift
        if "$script" "$@" > "$scratch/out" 2> "$scratch/err"; then got=pass; else got=fail; fi
        [ "$got" = "$wanted" ] || { echo "self-test: \`$*\` should $wanted and did $got:"; cat "$scratch/out" "$scratch/err"; exit 1; }
    }
    echo 2.4.6 > "$scratch/.github/last-stable-release.txt"
    expect pass last-release
    grep -q -x 'OLDER_RELEASE=2.4.6' "$scratch/out" && grep -q -x 'OLDER_RELEASE_COMMIT=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb' "$scratch/out" || { echo "self-test: last-release printed:"; cat "$scratch/out"; exit 1; }
    # A prerelease tag is never the newest stable release; an older file is behind.
    echo 2.4.5 > "$scratch/.github/last-stable-release.txt"
    expect fail last-release
    grep -q 'merge main' "$scratch/err" || { echo "self-test: the behind message is missing"; exit 1; }
    echo 2.4.7 > "$scratch/.github/last-stable-release.txt"
    expect fail last-release
    echo 2.5.0-rc-1 > "$scratch/.github/last-stable-release.txt"
    expect fail last-release
    # 2.4.10 sorts after 2.4.6 by number, not by text.
    printf '%s\trefs/tags/%s\n' eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee 2.4.10 >> "$scratch/tags"
    echo 2.4.6 > "$scratch/.github/last-stable-release.txt"
    expect fail last-release
    echo 2.4.10 > "$scratch/.github/last-stable-release.txt"
    expect pass last-release
    expect pass check-seeds
    expect pass check-seeds 0
    expect fail check-seeds 100000000
    expect pass next-seeds 2.4.7
    grep -q -x 100000000 "$scratch/out" || { echo "self-test: the first range should start at 100000000"; exit 1; }
    expect pass next-seeds 2.4.7
    grep -q -x 100005000 "$scratch/out" || { echo "self-test: the second range should follow the first"; exit 1; }
    expect pass check-seeds 100005000
    # Only the last row's seed is new.
    expect fail check-seeds 100000000
    expect fail check-seeds 100002500
    expect fail next-seeds 'a label'
    printf '100002500\t5000\toverlap\n' >> "$scratch/.github/release-acceptance-seed-ranges.tsv"
    expect fail check-seeds 100002500
    expect fail next-seeds 2.4.8
    # A publish: the last row is the version's, and a run on that commit passed from its seed.
    commit=ffffffffffffffffffffffffffffffffffffffff
    export RELEASE_ACCEPTANCE_RUNS=$scratch/runs
    mkdir -p "$scratch/runs"
    printf '# comment\n100000000\t5000\t2.4.6\n100005000\t5000\t2.4.7\n' > "$scratch/.github/release-acceptance-seed-ranges.tsv"
    passed='Release Acceptance from Seed 100005000 / Check Release Acceptance on Linux'
    printf '11\tsuccess\n' > "$scratch/runs/runs.tsv"
    printf 'Fuzz Dependency Graphs on Linux\tskipped\n%s\tsuccess\n' "$passed" > "$scratch/runs/jobs-11.tsv"
    expect pass judged-commit 2.4.7 "$commit" judging.yml
    # Another version's row, an older row's seeds, and a short commit are no record.
    expect fail judged-commit 2.4.8 "$commit" judging.yml
    grep -q 'not labelled 2.4.8' "$scratch/err" || { echo "self-test: the unlabelled message is missing"; exit 1; }
    expect fail judged-commit 2.4.7 ffffffff judging.yml
    printf 'Release Acceptance from Seed 100000000 / Check Release Acceptance on Linux\tsuccess\n' > "$scratch/runs/jobs-11.tsv"
    expect fail judged-commit 2.4.7 "$commit" judging.yml
    # A run that failed, was cancelled or is in flight is no record, and neither is no run at all.
    printf '%s\tfailure\n' "$passed" > "$scratch/runs/jobs-11.tsv"
    printf '11\tfailure\n' > "$scratch/runs/runs.tsv"
    expect fail judged-commit 2.4.7 "$commit" judging.yml
    grep -q 'run 11 (run: failure, its check: failure)' "$scratch/err" || { echo "self-test: the failed run is not named"; exit 1; }
    printf '%s\tsuccess\n' "$passed" > "$scratch/runs/jobs-11.tsv"
    printf '11\tcancelled\n' > "$scratch/runs/runs.tsv"
    expect fail judged-commit 2.4.7 "$commit" judging.yml
    printf '11\tnone\n' > "$scratch/runs/runs.tsv"
    expect fail judged-commit 2.4.7 "$commit" judging.yml
    : > "$scratch/runs/runs.tsv"
    expect fail judged-commit 2.4.7 "$commit" judging.yml
    # A later run that passed counts beside an earlier one that failed.
    printf '11\tfailure\n12\tsuccess\n' > "$scratch/runs/runs.tsv"
    printf '%s\tfailure\n' "$passed" > "$scratch/runs/jobs-11.tsv"
    printf '%s\tsuccess\n' "$passed" > "$scratch/runs/jobs-12.tsv"
    expect pass judged-commit 2.4.7 "$commit" judging.yml
    echo "release-acceptance-inputs.sh: self-test passed"
}

case "${1:-}" in
    last-release) last_release ;;
    check-seeds) check_seeds "${2:-}" ;;
    next-seeds) next_seeds "${2:-}" ;;
    judged-commit) judged_commit "${2:-}" "${3:-}" "${4:-}" ;;
    --self-test) self_test ;;
    *)
        sed -n '3,46p' "$0" >&2
        exit 2
        ;;
esac
