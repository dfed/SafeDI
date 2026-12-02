import re, sys
# stamp.py FILE [--no-decl]: gives the init of every @Instantiable type a counted default,
# `defaultStamp: DefaultStamp = DefaultStamp()`, stored, so each evaluation of a default shows as a serial.
text = open(sys.argv[1]).read().split("\n")
no_decl = "--no-decl" in sys.argv
import os
# With DRAWER_CREATION_STEPS=1, every stamped type also stores `creationStep`, the order its initializer ran in, which the
# describer prints, so a value built at another step (a lazy value read early) differs.
creation = os.environ.get("DRAWER_CREATION_STEPS") == "1"
out, state, count, declared = [], 0, 0, no_decl
decl = ["public enum DefaultStampCount { nonisolated(unsafe) public static var value = 0 }",
        "public enum CreationStepCount { nonisolated(unsafe) static var value = 0; public static func next() -> Int { value += 1; return value } }",
        "public final class DefaultStamp: Sendable { public let serial: Int; public init() { DefaultStampCount.value += 1; serial = DefaultStampCount.value } }"]
type_line = re.compile(r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:public |package |internal |fileprivate |private |open )?(?:final )?(?:class|struct|actor|extension|enum|protocol) \w")
i = 0
while i < len(text):
    line = text[i]
    if line.lstrip().startswith("@Instantiable"):
        # `@Instantiable public final class X: ...` on one line (gen2's graphs) is the type itself: its init is next.
        # Read as an attribute line alone, every gen2 graph went unstamped.
        state = 2 if re.search(r"\b(?:class|struct|actor) \w", line) else 1
        if not declared: out.extend(decl if creation else [decl[0], decl[2]]); declared = True
    elif type_line.match(line):
        state = 2 if state == 1 else 0
    one = re.match(r"^(\s*)(public |package |)init\((.*)\) \{(.*)\}\s*$", line)
    multi = re.match(r"^(\s*)(public |package |)init\((.*)\) \{\s*$", line)
    if state == 2 and (one or multi) and "defaultStamp" not in line:
        indent, access, params = (one or multi).groups()[:3]
        params = (params + ", " if params.strip() else "") + "defaultStamp: DefaultStamp = DefaultStamp()"
        out.append(f"{indent}public let defaultStamp: DefaultStamp")
        if creation: out.append(f"{indent}public let creationStep = CreationStepCount.next()")
        if one:
            body = one.group(4).strip().rstrip(";")
            out.append(f"{indent}{access}init({params}) {{ {body + '; ' if body else ''}self.defaultStamp = defaultStamp }}")
        else:
            out.append(f"{indent}{access}init({params}) {{")
            out.append(f"{indent}    self.defaultStamp = defaultStamp")
        state = 0; count += 1; i += 1; continue
    out.append(line); i += 1
open(sys.argv[1], "w").write("\n".join(out))
print(count, file=sys.stderr)
