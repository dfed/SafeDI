#!/usr/bin/env python3
"""probe.py DIR: writes DIR/Probe.swift (stamped copies of the types with a dump walk) from DIR/Types.swift's simple shape."""
import re, sys, os
d = sys.argv[1]
src = open(f"{d}/Types.swift").read()
out = ["import SafeDI\n", "enum Stamps { nonisolated(unsafe) static var count = 0; static func next() -> Int { count += 1; return count } }\n"]
classes = re.findall(r"(@Instantiable[^\n]*\npublic final class (\w+): Instantiable \{\n.*?\n\}\n)", src, re.S)
forwarded = {}
for text, name in classes:
    forwarded[name] = re.findall(r"@Forwarded let (\w+): (\w+)", text)
for text, name in classes:
    props = re.findall(r"@\w+(?:\([^)]*\))? let (\w+): ([^\n]+)", text)
    lines = []
    for label, type_ in props:
        m = re.match(r"(Instantiator|SendableInstantiator)<(\w+)>$", type_)
        if m:
            args = ", ".join(f"{t}()" for _, t in forwarded[m.group(2)])
            lines.append(f'        s += "\\(pad) {label}=>" + (depth > 0 ? {label}.instantiate({args}).dump(depth - 1) : "…") + "\\n"')
        elif type_.startswith("LazilyInstantiated<"):
            lines.append(f'        s += "\\(pad) {label}.instance=" + (depth > 0 ? {label}.instance.dump(depth - 1) : "…") + "\\n"')
        elif type_.endswith("?"):
            lines.append(f'        s += "\\(pad) {label}=" + ({label}.map {{ "#\\($0.stamp)" }} ?? "nil") + "\\n"')
        else:
            lines.append(f'        s += "\\(pad) {label}=" + (depth > 0 ? {label}.dump(depth - 1) : "…") + "\\n"')
    body = "\n".join(lines)
    text = text.rstrip()[:-1] + f"""    let stamp = Stamps.next()
    func dump(_ depth: Int) -> String {{
        let pad = String(repeating: " ", count: 2 * (12 - depth))
        var s = "{name}#\\(stamp) after \\(Stamps.count)\\n"
{body}
        return s
    }}
}}
"""
    out.append(text)
open(f"{d}/Probe.swift", "w").write("\n".join(out))
open(f"{d}/main.swift", "w").write('let before = Stamps.count\nlet root = Root()\nprint("created by Root(): \\(Stamps.count - before)")\nprint(root.dump(%s))\n' % (sys.argv[2] if len(sys.argv) > 2 else "9"))
