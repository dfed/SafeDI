import re, sys
# drawer-override-probes.py GRAPH GENERATED...: prints the Swift lines of value probes that set an override at every
# field of every mock root a gen3.py graph's generated code offers. GRAPH is gen3.py's text (both modules);
# GENERATED are the files one tool wrote for those modules (read for the configuration structs and the mock()
# signatures; run it on the switches-off output, so both sides are called through the same spelling). Each probe calls
# one mock root with one field set, down any path of nested configurations (a public mock's configuration inside a
# consumer's overrides, a seam's configuration, a builder's configuration), to a closure that builds its type from the
# closure's arguments, matched by type, and marks what it built with the field's path. A probe whose value is built
# by the default path shows `[generated]` where the marked value should be; comparing two tools' runs of the same
# probes shows where an override is honored on one side and not the other. Lines before `// probes` are declarations
# (stand-ins for the protocols a graph declares).


def split_top(text, separator=","):
    parts, depth, current = [], 0, ""
    for character in text:
        if character in "(<[": depth += 1
        if character in ")>]": depth -= 1
        if character == separator and depth == 0:
            parts.append(current.strip()); current = ""
        else:
            current += character
    if current.strip(): parts.append(current.strip())
    return parts


def strip_attributes(type_text):
    type_text = type_text.strip()
    for attribute in ("@escaping ", "@Sendable "):
        type_text = type_text.replace(attribute, "")
    return type_text.strip()


def closure_shape(type_text):
    """`((A, B) -> R)?` or `@escaping (A) -> R` -> ([A, B], R); None when not a closure."""
    text = strip_attributes(type_text)
    if text.endswith("?") and text.startswith("(") and matching(text, 0) == len(text) - 2:
        text = strip_attributes(text[1:-2])
    if not text.startswith("("): return None
    end = matching(text, 0)
    rest = text[end + 1:].strip()
    if not rest.startswith("->"): return None
    return [strip_attributes(p) for p in split_top(text[1:end])], rest[2:].strip()


def matching(text, start):
    depth = 0
    for index in range(start, len(text)):
        if text[index] == "(": depth += 1
        elif text[index] == ")":
            depth -= 1
            if depth == 0: return index
    return -1


def parse_graph(text):
    classes, protocols = {}, []
    for line in text.splitlines():
        m = re.match(r"public protocol (\w+)", line)
        if m: protocols.append(m.group(1))
    for m in re.finditer(r"public final class (\w+):[^\n]*\n\s*(?:public )?init\((.*?)\) \{", text):
        params = []
        for p in split_top(m.group(2)):
            label, type_text = p.split(":", 1)
            params.append((label.strip(), type_text.strip()))
        classes[m.group(1)] = params
    return classes, protocols


def parse_generated(paths):
    structs, roots = {}, []  # structs: name -> [(label or "_", type)]; roots: (type, [(label, type, has default)])
    for path in paths:
        lines = open(path).read().splitlines()
        extension = None
        index = 0
        while index < len(lines):
            line = lines[index]
            m = re.match(r"extension (\w+) \{", line)
            if m: extension = m.group(1)
            elif line.startswith("}"): extension = None
            m = re.match(r"\s*(?:nonisolated )?(?:public )?struct (\w+) \{", line)
            if m:
                name = m.group(1) if line.startswith(("nonisolated public struct __", "public struct __", "struct __")) or extension is None else f"{extension}.{m.group(1)}"
                index += 1
                while not re.match(r"\s*(?:public )?init\($", lines[index]): index += 1
                params = []
                index += 1
                while not re.match(r"\s*\) \{", lines[index]):
                    p = lines[index].strip().rstrip(",")
                    label, rest = p.split(":", 1)
                    type_text = rest.rsplit(" = ", 1)[0].strip()
                    params.append((label.strip(), type_text))
                    index += 1
                structs.setdefault(name, params)
            m = re.match(r"\s*(?:public )?static func mock\($", line)
            if m and extension:
                params = []
                index += 1
                while not re.match(r"\s*\) -> ", lines[index]):
                    p = lines[index].strip().rstrip(",")
                    label, rest = p.split(":", 1)
                    has_default = " = " in rest
                    params.append((label.strip(), rest.rsplit(" = ", 1)[0].strip() if has_default else rest.strip(), has_default))
                    index += 1
                roots.append((extension, params))
            index += 1
    return structs, roots


class Maker:
    def __init__(self, classes, protocols):
        self.classes, self.protocols = classes, protocols

    def build(self, type_text, available, tag, depth=0):
        """An expression of type_text, from the closure arguments `available` (type -> name), marking the class it builds."""
        type_text = strip_attributes(type_text)
        if type_text in available: return available[type_text]
        if type_text.endswith("?"):
            inner = type_text[:-1]
            return available.get(inner) or self.build(inner, available, tag, depth)
        m = re.match(r"(Sendable)?(Instantiator|LazilyInstantiated)<(.+)>$", type_text)
        if m:
            inner = self.build(m.group(3), available, tag, depth + 1)
            return f"{type_text}({{ {inner} }})" if m.group(2) == "LazilyInstantiated" else f"{type_text} {{ {inner} }}"
        name = type_text[4:] if type_text.startswith("any ") else type_text
        if name in self.protocols: return f'__mark(__Probe{name}(), "{tag}")'
        if name in self.classes:
            if depth > 6: return None
            arguments = []
            for label, parameter_type in self.classes[name]:
                value = self.build(parameter_type, available, tag + "/" + label, depth + 1)
                if value is None: return None
                arguments.append(f"{label}: {value}")
            return f'__mark({name}({", ".join(arguments)}), "{tag}")'
        return None

    def closure(self, type_text, tag):
        shape = closure_shape(type_text)
        if shape is None: return None
        parameters, result = shape
        names = [f"a{i}" for i in range(len(parameters))]
        available = {}
        for name, parameter_type in zip(names, parameters):
            available.setdefault(parameter_type, name)
        body = self.build(result, available, tag)
        if body is None: return None
        head = ", ".join(names) + " in " if names else ""
        return f"{{ {head}{body} }}"


def struct_of(type_text, structs):
    type_text = strip_attributes(type_text)
    return type_text if type_text in structs else None


def field_paths(struct_name, structs, seen, maker, path):
    """Yields (label path, argument expression) for every closure field below struct_name."""
    for label, type_text in structs[struct_name]:
        positional = label.startswith("_ ")
        tag = ".".join(path + [label.split()[-1]])
        nested = struct_of(type_text, structs)
        if nested:
            if nested in seen or len(path) >= 5: continue
            for inner_tag, inner in field_paths(nested, structs, seen | {nested}, maker, path + [label]):
                yield inner_tag, f"{label}: .init({inner})"
            continue
        value = maker.closure(type_text, tag)
        if value is None: continue
        yield tag, (value if positional else f"{label}: {value}")


def main():
    graph = open(sys.argv[1]).read()
    classes, protocols = parse_graph(graph)
    structs, roots = parse_generated(sys.argv[2:])
    maker = Maker(classes, protocols)
    for protocol in protocols:
        print(f"final class __Probe{protocol}: {protocol}, @unchecked Sendable {{}}")
    print("// probes")
    counts = {}
    for root, params in roots:
        counts[root] = counts.get(root, 0) + 1
    for root, params in roots:
        if counts[root] > 1: continue  # one module's mock of a type another module mocks too: the call is ambiguous
        required = []
        for label, type_text, has_default in params:
            if has_default: continue
            value = maker.closure(type_text, label) if closure_shape(type_text) else maker.build(type_text, {}, label)
            if value is None: break
            required.append(f"{label}: {value}")
        else:
            prefix = ", ".join(required)
            print(f'_ = __probe("{root}.mock()", showsMarks: true) {{ {root}.mock({prefix}) }}')
            overrides = [(l, t) for l, t, d in params if l == "safeDIOverrides"]
            if not overrides: continue
            struct_name = struct_of(overrides[0][1], structs) or struct_of(f"{root}.{overrides[0][1]}", structs)
            if not struct_name: continue
            for tag, argument in field_paths(struct_name, structs, {struct_name}, maker, []):
                call = (prefix + ", " if prefix else "") + f"safeDIOverrides: .init({argument})"
                print(f'_ = __probe("{root}.mock({tag})", showsMarks: true) {{ {root}.mock({call}) }}')


if __name__ == "__main__":
    main()
