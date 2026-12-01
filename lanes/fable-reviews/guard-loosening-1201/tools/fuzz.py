#!/usr/bin/env python3
"""fuzz.py START COUNT OUT: random one-module graphs of types re-entered beneath themselves; generates each with 2.4.5 and the head,
and records per seed: rejected | equal | differ, with the head's forcer line."""
import os, random, subprocess, sys, shutil
B="/root/.cache/SafeDIReleaseTools/2.4.5/SafeDITool.artifactbundle/SafeDITool-linux-x86_64/bin/SafeDITool"
H="/home/user/SafeDI/.claude/worktrees/guard-review/.build/debug/SafeDITool"
I="@Instantiated"; R="@Received"; O="@Received(onlyIfAvailable: true)"; F="@Forwarded"
def cls(name, deps, extra=""):
    params = ", ".join(f"{l}: {t}" for _, l, t in deps)
    assigns = "\n".join(f"        self.{l} = {l}" for _, l, t in deps)
    props = "\n".join(f"    {a} let {l}: {t}" for a, l, t in deps)
    return f"@Instantiable{extra}\npublic final class {name}: Instantiable {{\n    public init({params}) {{\n{assigns}\n    }}\n\n{props}\n}}\n"
def graph(seed):
    r = random.Random(seed)
    n = r.randint(4, 8)
    labels = ["alpha", "beta", "gamma"][: r.randint(1, 3)]
    leaf = {"alpha": "Alpha", "beta": "Beta", "gamma": "Gamma"}
    forwards = {}
    for i in range(1, n):
        if r.random() < 0.3:
            forwards[i] = r.choice(labels)
    classes = []
    for i in range(n):
        deps = []
        used = set()
        if i in forwards:
            deps.append((F, forwards[i], leaf[forwards[i]])); used.add(forwards[i])
        for label in labels:
            if label in used: continue
            x = r.random()
            if i == 0 and x < 0.38: continue
            if x < 0.30: deps.append((O, label, leaf[label] + "?"))
            elif x < 0.38: deps.append((R, label, leaf[label]))
            elif x < 0.48: deps.append((I, label, leaf[label]))
            elif x < 0.53: deps.append((I, label, f"LazilyInstantiated<{leaf[label]}>"))
        children = []
        for j in range(n):
            if j == 0: continue
            x = r.random()
            if j > i and j not in forwards and x < 0.30:
                children.append((I, f"t{j}", f"T{j}"))
            elif j > i and j not in forwards and x < 0.36:
                children.append((I, f"t{j}", f"LazilyInstantiated<T{j}>"))
            elif x < (0.55 if j > i else 0.25):
                children.append((I, f"t{j}Builder", f"Instantiator<T{j}>"))
        r.shuffle(children)
        both = deps + children
        if r.random() < 0.5: both = children + deps
        classes.append(cls(f"T{i}", both, "(isRoot: true)" if i == 0 else ""))
    for label in labels:
        classes.append(cls(leaf[label], []))
    return "import SafeDI\n\n" + "\n".join(classes)
start, count, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
os.makedirs(out, exist_ok=True)
tally = {}
for seed in range(start, start + count):
    d = f"{out}/g{seed}"; os.makedirs(d, exist_ok=True)
    open(f"{d}/Types.swift", "w").write(graph(seed).replace("public final class T0", "public final class Root"))
    open(f"{d}/files.csv", "w").write(os.path.abspath(f"{d}/Types.swift"))
    b = subprocess.run([B, "generate", f"{d}/files.csv", "--module-name", "M", "--combined-output", f"{d}/out-2.4.5.swift"], capture_output=True, text=True)
    if b.returncode != 0:
        tally["rejected"] = tally.get("rejected", 0) + 1; shutil.rmtree(d); continue
    h = subprocess.run([H, "generate", f"{d}/files.csv", "--module-name", "M", "--combined-output", f"{d}/out-head.swift", "--tree-forcers-output", f"{d}/forcers.txt"], capture_output=True, text=True)
    if h.returncode != 0:
        key = "HEAD FAILED"; print(seed, key, h.stderr[:300], flush=True)
    else:
        forcer = open(f"{d}/forcers.txt").readline().strip().split("\t", 1)[1]
        same = open(f"{d}/out-2.4.5.swift").read() == open(f"{d}/out-head.swift").read()
        key = ("equal " if same else "DIFFER ") + forcer
        if not same: print(seed, key, flush=True)
    tally[key] = tally.get(key, 0) + 1
    if key.startswith("equal"): shutil.rmtree(d)
for k in sorted(tally): print(f"{tally[k]:6d} {k}")
