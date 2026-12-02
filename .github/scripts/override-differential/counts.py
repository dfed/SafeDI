import re, sys, subprocess
d = sys.argv[1]
diff = subprocess.run(["diff", f"{d}/b-off/out.txt", f"{d}/b-on/out.txt"], capture_output=True, text=True).stdout
other = [l for l in diff.splitlines() if l[:1] in "<>" and not re.search(r"serial: Swift.Int \d+$", l)]
print(f"  non-serial differing lines: {len(other)}"); [print("   ", l[:200]) for l in other[:8]]
def blocks(side):
    out, cur = [], None
    for line in open(f"{d}/b-{side}/out.txt"):
        if line[:1] not in " \n" and not line.startswith("instances"): cur = [line.split(":")[0], []]; out.append(cur)
        m = re.search(r"serial: Swift.Int (\d+)", line)
        if m and cur: cur[1].append(int(m.group(1)))
    return out
prev = {"off": 0, "on": 0}
for (p, a), (q, b) in zip(blocks("off"), blocks("on")):
    ma, mb = max(a, default=prev["off"]), max(b, default=prev["on"])
    ea, eb = ma - prev["off"], mb - prev["on"]; prev = {"off": ma, "on": mb}
    ra = {v: i for i, v in enumerate(sorted(set(a)))}; rb = {v: i for i, v in enumerate(sorted(set(b)))}
    order = [ra[v] for v in a] == [rb[v] for v in b]
    if ea != eb or not order: print(f"  {p}: evaluations 2.4.5={ea} head={eb}, kept {len(set(a))}/{len(set(b))}, kept order {'same' if order else 'DIFFERS'}")
