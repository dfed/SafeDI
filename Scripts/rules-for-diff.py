#!/usr/bin/env python3
"""rules-for-diff.py BASE HEAD: the instruction files that apply to the files BASE...HEAD changes.

Prints one line per file: its path, its size in characters, and how many of the changed files it applies to.
A `.claude/rules/*.md` file applies when a glob of its `paths:` front matter matches a changed file, as it would
load for a session that edits that file; a `CLAUDE.md` applies to every changed file in its directory or below.
Both are read as HEAD has them. `--self-test` checks the glob matching.
"""
import os, re, subprocess, sys

def git(*arguments):
    return subprocess.run(["git", *arguments], check=True, capture_output=True, text=True).stdout

def glob_to_regex(glob):
    out, i = "", 0
    while i < len(glob):
        c = glob[i]
        if glob.startswith("**/", i): out += "(?:.*/)?"; i += 3; continue
        if glob.startswith("**", i): out += ".*"; i += 2; continue
        if c == "*": out += "[^/]*"
        elif c == "?": out += "[^/]"
        elif c == "{":
            end = glob.index("}", i); out += "(?:" + "|".join(re.escape(part) for part in glob[i + 1:end].split(",")) + ")"; i = end
        else: out += re.escape(c)
        i += 1
    return re.compile(out + r"\Z")

def rule_paths(text):
    if not text.startswith("---"): return []
    front = text.split("---", 2)[1]
    return [m.group(1) for m in re.finditer(r'^\s*-\s*"?([^"\n]+?)"?\s*$', front, re.M)]

def applicable(base, head):
    changed = [line for line in git("diff", "--name-only", f"{base}...{head}").splitlines() if line]
    found = {}
    for name in sorted(n for n in git("ls-tree", "-r", "--name-only", head, ".claude/rules").splitlines() if n.endswith(".md")):
        patterns = [glob_to_regex(g) for g in rule_paths(git("show", f"{head}:{name}"))]
        hits = [f for f in changed if any(p.match(f) for p in patterns)]
        if hits: found[name] = hits
    tracked = set(git("ls-tree", "-r", "--name-only", head).splitlines())
    for f in changed:
        d = os.path.dirname(f)
        while True:
            candidate = os.path.join(d, "CLAUDE.md") if d else "CLAUDE.md"
            if candidate in tracked: found.setdefault(candidate, []).append(f)
            if not d: break
            d = os.path.dirname(d)
    return changed, found

def self_test():
    cases = [("Sources/SafeDICore/Generators/**/*", "Sources/SafeDICore/Generators/A/B.swift", True),
             ("Sources/SafeDICore/Generators/**/*", "Sources/SafeDICore/Generators/B.swift", True),
             ("Sources/SafeDICore/Generators/**/*", "Sources/SafeDICore/Models/B.swift", False),
             ("Sources/Models/{Scope,SeamAccess}.swift", "Sources/Models/SeamAccess.swift", True),
             ("Sources/Models/{Scope,SeamAccess}.swift", "Sources/Models/Seam.swift", False),
             ("Scripts/*", "Scripts/a/b.py", False), ("**/*.md", "README.md", True), ("Tests/**/*Fuzzer*", "Tests/A/GraphFuzzerB.swift", True)]
    wrong = [case for case in cases if bool(glob_to_regex(case[0]).match(case[1])) != case[2]]
    assert rule_paths('---\npaths:\n  - "A/**/*"\n  - B/*.swift\n---\ntext\n  - "not a path"\n') == ["A/**/*", "B/*.swift"]
    if wrong:
        sys.exit(f"rules-for-diff self-test: wrong for {wrong}")
    print("rules-for-diff self-test: ok")

if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]:
        self_test(); sys.exit(0)
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    base, head = sys.argv[1], sys.argv[2]
    changed, found = applicable(base, head)
    for name in sorted(found):
        size = len(git("show", f"{head}:{name}"))
        print(f"{name}\t{size}\t{len(found[name])} of {len(changed)} changed files")
