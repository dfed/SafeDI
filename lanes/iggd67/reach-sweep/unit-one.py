import json, os, shutil, subprocess, sys
# reach-unit-one.py JSON TOOL WORK: generate each module of a unit graph, files kept apart; print rel<TAB>reach|none<TAB>codes
path, tool, work = sys.argv[1:4]
graph = json.load(open(path))
modules = {m["name"]: m for m in graph["modules"]}
order, seen = [], set()
def visit(name, stack=()):
    if name in seen or name not in modules or name in stack: return
    for d in modules[name]["dependencies"]: visit(d, stack + (name,))
    seen.add(name); order.append(name)
for m in graph["modules"]: visit(m["name"])
os.makedirs(work, exist_ok=True)
safedi, codes, reached = {}, [], set()
for name in order:
    m = modules[name]; d = os.path.join(work, "m_" + str(len(codes)))
    os.makedirs(d, exist_ok=True)
    paths = []
    for i, (fname, body) in enumerate(sorted(m["files"].items())):
        p = os.path.join(d, f"{i:03d}_" + os.path.basename(fname).replace("/", "_"))
        if not p.endswith(".swift"): p += ".swift"
        open(p, "w").write(body); paths.append(p)
    csv = os.path.join(d, "in.csv"); open(csv, "w").write(",".join(paths))
    out = os.path.join(d, "out.swift"); info = os.path.join(d, "m.safedi")
    args = [tool, "generate", csv, "--combined-output", out, "--compiler-receives-input-paths-unchanged", "--module-info-output", info, "--module-name", name, "--package-name", m.get("packageName") or "shop"]
    prev = [safedi[x] for x in m["dependencies"] if x in safedi]
    if prev:
        dc = os.path.join(d, "deps.csv"); open(dc, "w").write(",".join(prev)); args += ["--dependent-module-info-file-path", dc]
    try:
        r = subprocess.run(args, capture_output=True, text=True, timeout=120)
        text, code = r.stdout + r.stderr, r.returncode
    except subprocess.TimeoutExpired:
        text, code = "", "timeout"
    for line in text.splitlines():
        if "PROBEFC8" in line: reached.add(line.strip())
    codes.append(str(code))
    if code == 0: safedi[name] = info
shutil.rmtree(work, ignore_errors=True)
print(f"{sys.argv[4]}\t{'reach' if reached else 'none'}\t{','.join(codes)}\t{' '.join(sorted(reached))}")
