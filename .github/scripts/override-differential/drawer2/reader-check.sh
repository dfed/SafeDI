#!/bin/bash
# reader-check.sh REPOSITORY_URL COMMIT [SCRATCH_DIRECTORY]
# Prints whether COMMIT, the commit a byte run tested and whose readers judged it, contains every commit of the seam
# line's that changed the readers of approved differences (Tests/SafeDIToolTestSupport/ApprovedDifferences.swift, the
# *Rewrite.swift files beside it and Scripts/node-records-mock-approved-differences.py). A run of a commit that misses
# one judged with older readers than the line's, so its read doesn't count. Merge commits are left out: what they merge
# is listed. A cherry-picked commit counts as missing. Exits 0 either way, 2 where it cannot tell.
set -u
url=$1 commit=$2 scratch=${3:-$(mktemp -d)}
line=claude/project-thread-7m497r
git clone --quiet --bare --filter=blob:none --single-branch --branch "$line" "$url" "$scratch/line.git" &&
  git -C "$scratch/line.git" fetch --quiet --filter=blob:none origin "$commit" || { echo "Reader check: the seam line or $commit could not be fetched."; exit 2; }
git=(git -C "$scratch/line.git")
missing=()
while read -r change; do
  "${git[@]}" merge-base --is-ancestor "$change" "$commit" || missing+=("$change")
done < <("${git[@]}" log --no-merges --format=%H "$line" -- Tests/SafeDIToolTestSupport/ApprovedDifferences.swift 'Tests/SafeDIToolTestSupport/*Rewrite.swift' Scripts/node-records-mock-approved-differences.py)
tip=$("${git[@]}" rev-parse --short=9 "$line")
if [ ${#missing[@]} -eq 0 ]; then
  echo "Reader check: ${commit:0:9} contains every reader commit of the seam line $tip, so this read counts."
else
  echo "Reader check: THIS READ DOESN'T COUNT. ${commit:0:9} misses ${#missing[@]} reader commit(s) of the seam line $tip:"
  for change in "${missing[@]}"; do "${git[@]}" log -1 --format='- %h %s' "$change"; done
fi
