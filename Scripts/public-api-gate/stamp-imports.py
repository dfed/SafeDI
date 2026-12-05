import sys, re
# Adds `import <module declaring DefaultStamp>` to every other module section, for graphs whose modules do not all import it directly.
import os
if not os.path.exists(sys.argv[1]): sys.exit(0)
p = sys.argv[1]; lines = open(p).read().split("\n")
mod = None; decl = None
for l in lines:
    m = re.match(r"^// module: (\S+)", l)
    if m: mod = m.group(1)
    if "public final class DefaultStamp" in l: decl = mod; break
if decl is None: sys.exit(0)
out = []; cur = None
for l in lines:
    out.append(l)
    m = re.match(r"^// module: (\S+)", l)
    if m:
        cur = m.group(1)
        if cur != decl: out.append(f"import {decl}")
open(p, "w").write("\n".join(out))
