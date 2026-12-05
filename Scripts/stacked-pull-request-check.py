#!/usr/bin/env python3
"""
usage: stacked-pull-request-check.py [--all | BRANCH]
       stacked-pull-request-check.py --self-test

A pull request that builds on an open pull request takes that pull request's branch as its base, lands after it and
never contains it, so that its diff shows only its own change; two changes that must land together are one pull
request from the start. A pull request based on main that contains another's commits lands both in one squash commit
under one title, and leaves the other open with nothing to add.

With no argument this checks the branch checked out here, as `.claude/hooks/lint-before-push.sh` does before a push,
and exits 1 when the branch has an open pull request that contains the head commit of another open pull request and
is not based on that one's branch. For a branch with no pull request yet it prints the base its pull request must take
and exits 0. BRANCH checks that branch's pull request as GitHub has it, and --all every open pull request. It exits 2
when GitHub cannot be read, which is no pass: the hook then lets the push through and says the check did not run.
"""

import json
import subprocess
import sys


def check(pulls, target, contains):
    """Returns (whether `target` breaks the rule, the lines to print). `pulls` is the open pull requests as (number,
    head branch, head commit, base branch); `target` is a head branch, with or without a pull request among them;
    `contains(commit)` says whether `target` holds that commit."""
    own = next((pull for pull in pulls if pull[1] == target), None)
    contained = [pull for pull in pulls if pull[1] != target and contains(pull[2])]
    if not contained:
        return False, [f"{target}: contains no other open pull request"]
    if own is None:
        return False, [f"{target}: contains {', '.join(f'#{number}' for number, _, _, _ in contained)}. Open its pull request with the branch of the one it builds on as its base ({' or '.join(branch for _, branch, _, _ in contained)}, whichever contains the other), not main."]
    if any(branch == own[3] for _, branch, _, _ in contained):
        return False, [f"{target} (#{own[0]}): based on {own[3]}, the pull request it builds on"]
    return True, [f"{target} (#{own[0]}, base {own[3]}) contains the head of open pull request #{number} ({branch} {commit[:9]}). Change #{own[0]}'s base to {branch}, so that its diff shows only its own change, or make the two one pull request." for number, branch, commit, _ in contained]


def api(path):
    result = subprocess.run(["gh", "api", f"repos/{{owner}}/{{repo}}/{path}"], capture_output=True, text=True)
    if result.returncode != 0:
        print(f"stacked-pull-request-check.py did NOT run: GitHub could not be read ({path}): {result.stderr.strip()[:300]}", file=sys.stderr)
        raise SystemExit(2)
    return json.loads(result.stdout)


def contains_on_github(inner, outer):
    """Whether commit `inner` is `outer` or an ancestor of it, as GitHub has them."""
    return api(f"compare/{inner}...{outer}")["behind_by"] == 0


def contains_here(commit, branch):
    """Whether `commit` is HEAD or an ancestor of it, fetching its branch when the commit is not in this clone."""
    if subprocess.run(["git", "cat-file", "-e", f"{commit}^{{commit}}"], capture_output=True).returncode != 0:
        subprocess.run(["git", "fetch", "--quiet", "origin", branch], capture_output=True)
    return subprocess.run(["git", "merge-base", "--is-ancestor", commit, "HEAD"], capture_output=True).returncode == 0


def self_test():
    failures = []

    def expect(name, pulls, target, held, expected_failure, expected_text):
        failed, lines = check(pulls, target, lambda commit: commit in held)
        if failed != expected_failure or expected_text not in "\n".join(lines):
            failures.append(f"{name}: expected {'a failure' if expected_failure else 'a pass'} that says {expected_text!r}, got {failed} and {lines}")

    first = (11, "first", "a" * 40, "main")
    on_main = (12, "second", "b" * 40, "main")
    on_first = (12, "second", "b" * 40, "first")
    expect("a pull request on main that holds another's head", [first, on_main], "second", {first[2]}, True, "Change #12's base to first")
    expect("a pull request based on the one it holds", [first, on_first], "second", {first[2]}, False, "based on first")
    expect("a pull request that holds no other", [first, on_main], "second", set(), False, "contains no other open pull request")
    expect("the pull request another one holds", [first, on_main], "first", set(), False, "contains no other open pull request")
    expect("a branch with no pull request that holds one", [first], "third", {first[2]}, False, "Open its pull request with the branch of the one it builds on as its base (first")
    expect("a branch with no pull request that holds none", [first], "third", set(), False, "contains no other open pull request")
    expect("a pull request on main that holds two, one of them its base's own base", [first, on_first, (13, "third", "c" * 40, "main")], "third", {first[2], on_first[2]}, True, "Change #13's base to second")
    expect("a pull request based on the outer of the two it holds", [first, on_first, (13, "third", "c" * 40, "second")], "third", {first[2], on_first[2]}, False, "based on second")
    if failures:
        print("\n".join(failures))
        return 1
    print("self-test passed")
    return 0


def main(arguments):
    if arguments == ["--self-test"]:
        return self_test()
    if len(arguments) > 1 or (arguments and arguments[0].startswith("-") and arguments[0] != "--all"):
        sys.exit(__doc__)
    listed = [pull for page in (1, 2) for pull in api(f"pulls?state=open&per_page=100&page={page}")]
    # An open pull request whose head is already on main holds nothing a branch could wrongly contain.
    pulls = [(pull["number"], pull["head"]["ref"], pull["head"]["sha"], pull["base"]["ref"]) for pull in listed if not contains_on_github(pull["head"]["sha"], "main")]
    branches = {branch: commit for _, branch, commit, _ in pulls}
    names = {commit: branch for branch, commit in branches.items()}
    if not arguments:
        targets = [(subprocess.run(["git", "rev-parse", "--abbrev-ref", "HEAD"], capture_output=True, text=True).stdout.strip(), lambda commit: contains_here(commit, names[commit]))]
    else:
        chosen = sorted(branches) if arguments[0] == "--all" else [arguments[0]]
        missing = [branch for branch in chosen if branch not in branches]
        if missing:
            sys.exit(f"stacked-pull-request-check.py: {missing[0]} has no open pull request with commits of its own")
        targets = [(branch, lambda commit, head=branches[branch]: contains_on_github(commit, head)) for branch in chosen]
    failed = False
    for target, contains in targets:
        target_failed, lines = check(pulls, target, contains)
        failed = failed or target_failed
        print("\n".join(("FAIL " if target_failed else "") + line for line in lines))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
