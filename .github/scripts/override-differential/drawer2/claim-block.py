#!/usr/bin/env python3
"""The claim block: what a gate writes about its own run, which hand-backs, relays and cuts quote in place of a word.

  claim-block.py write GATE key=value ...     prints one block (and nothing else) on standard output
  claim-block.py record TOOL CHECKOUT         writes TOOL.build-record: the binary's sha256, CHECKOUT's HEAD, and the
                                              hash of its uncommitted changes under Sources and Plugins (`none` when
                                              clean). Run it in the same command as the build (build-tool.sh does),
                                              never later: a record written after another commit names the wrong one.
  claim-block.py build TOOL                   prints the block's `build` value for TOOL: its hash and the commit its
                                              record names, or `unknown build` where there is no record or the binary
                                              is no longer the one recorded. A prebuilt tool travels with its record.
  claim-block.py check FILE [HEAD]            exits 0 when every block in FILE is whole (its seal matches its lines)
                                              and, with HEAD, names that full sha as its head and as the commit
                                              its tool was built from (`unknown build` is refused); prints why not

Keys, in this order, all required but `note`: head (the full 40-character sha the tool was built from), build (what
`claim-block.py build TOOL` printed), base (what it
was compared with: a full sha, or a release such as 2.4.5), switches (the switches on, or `none`), seeds (as the gate
names them, such as 0...9999), expected and judged (graphs, draws or probes asked for and judged), same, approved (a
count, with `by entry` detail after it if the gate has it: `8986 24=8986`), diff, err, fault (counts; 0 where the gate
has no such outcome), reader (the blob or path of the reader of approved differences, or `none`), verdict (CLEAN or
NOT CLEAN and why). The block's last line seals its lines: a block retyped or trimmed by hand does not check.
Why: "green", "DIFF 0" and "proved" travelled as words and outran the run they came from (systems note 6, 2026-12-01).
"""
import datetime, hashlib, re, sys

KEYS = ["head", "build", "base", "switches", "seeds", "expected", "judged", "same", "approved", "diff", "err", "fault", "reader", "verdict", "note"]


def seal(lines):
    return hashlib.sha256("\n".join(lines).encode()).hexdigest()[:16]


def write(gate, pairs):
    values = dict(pair.split("=", 1) for pair in pairs)
    unknown = sorted(set(values) - set(KEYS))
    missing = [key for key in KEYS if key != "note" and key not in values]
    if unknown or missing:
        sys.exit(f"claim-block.py: unknown keys {unknown}, missing keys {missing}")
    if not re.fullmatch(r"[0-9a-f]{40}", values["head"]):
        sys.exit("claim-block.py: head must be the full 40-character sha the tool was built from")
    lines = [f"=== CLAIM {gate} {datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%MZ')} ==="]
    lines += [f"{key}: {values[key]}" for key in KEYS if key in values]
    print("\n".join(lines + [f"=== END CLAIM {seal(lines)} ==="]))


def file_hash(path):
    digest = hashlib.sha256()
    with open(path, "rb") as file:
        for chunk in iter(lambda: file.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def record(tool, checkout):
    import subprocess
    commit = subprocess.run(["git", "-C", checkout, "rev-parse", "HEAD"], capture_output=True, text=True, check=True).stdout.strip()
    changes = subprocess.run(["git", "-C", checkout, "diff", "HEAD", "--", "Sources", "Plugins"], capture_output=True, text=True, check=True).stdout
    uncommitted = hashlib.sha256(changes.encode()).hexdigest()[:16] if changes else "none"
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%MZ")
    with open(tool + ".build-record", "w") as file:
        file.write(f"sha256 {file_hash(tool)}\ncommit {commit}\nuncommitted {uncommitted}\nrecorded {stamp}\n")
    print(build(tool))


def build(tool):
    import os
    if not os.path.isfile(tool + ".build-record"):
        return "unknown build (no build record beside the tool)"
    fields = dict(line.split(" ", 1) for line in open(tool + ".build-record").read().splitlines() if " " in line)
    if fields.get("sha256") != file_hash(tool):
        return "unknown build (the tool is not the binary its build record names)"
    changes = "" if fields.get("uncommitted") == "none" else f" with uncommitted changes {fields.get('uncommitted')}"
    return f"tool sha256 {fields['sha256'][:16]} built from {fields.get('commit')}{changes}, recorded {fields.get('recorded')}"


def check(path, head):
    text = open(path).read().split("\n")
    problems, blocks, index = [], 0, 0
    while index < len(text):
        if text[index].startswith("=== CLAIM "):
            end = next((row for row in range(index + 1, len(text)) if text[row].startswith("=== END CLAIM ")), None)
            if end is None:
                problems.append(f"line {index + 1}: a block with no END CLAIM line")
                break
            blocks += 1
            lines = [line.rstrip() for line in text[index:end]]
            if text[end].split()[3] != seal(lines):
                problems.append(f"line {index + 1}: the block was changed after its gate wrote it (the seal does not match)")
            named = next((line[6:] for line in lines if line.startswith("head: ")), "")
            if head and named != head:
                problems.append(f"line {index + 1}: the block is of head {named or '?'}, not {head}")
            built = next((line[7:] for line in lines if line.startswith("build: ")), "unknown build (the block has no build line)")
            if head and (built.startswith("unknown build") or f"built from {head}" not in built):
                problems.append(f"line {index + 1}: the tool was not recorded as built from {head} ({built})")
            index = end
        index += 1
    if not blocks:
        problems.append("no claim block")
    for problem in problems:
        print(f"{path}: {problem}")
    print(f"{path}: {blocks} claim block(s), {'all whole' + (' and of ' + head if head else '') if not problems else 'NOT ACCEPTED'}")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "write":
        write(sys.argv[2], sys.argv[3:])
    elif len(sys.argv) == 4 and sys.argv[1] == "record":
        record(sys.argv[2], sys.argv[3])
    elif len(sys.argv) == 3 and sys.argv[1] == "build":
        print(build(sys.argv[2]))
    elif len(sys.argv) in (3, 4) and sys.argv[1] == "check":
        check(sys.argv[2], sys.argv[3] if len(sys.argv) == 4 else "")
    else:
        sys.exit(__doc__)
