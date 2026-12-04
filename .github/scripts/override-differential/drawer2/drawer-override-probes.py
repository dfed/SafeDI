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
    previous = ""
    for character in text:
        if character in "(<[": depth += 1
        if character in ")]" or (character == ">" and previous != "-"): depth -= 1
        previous = character
        if character == separator and depth == 0:
            parts.append(current.strip()); current = ""
        else:
            current += character
    if current.strip(): parts.append(current.strip())
    return parts


def strip_attributes(type_text):
    type_text = type_text.strip()
    for attribute in ("@escaping ", "@Sendable ", "@autoclosure ", "@MainActor "):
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
    """Classes (name -> initializer parameters), protocols, and forwarded (class -> (module, forwarded type)) for each
    class that forwards one class-typed property, whose instantiators the walk can call with a sample."""
    classes, protocols, forwarded = {}, [], {}
    module, owner, owners_module = "Shop", None, {}
    for line in text.splitlines():
        m = re.match(r"// module: (\w+)", line)
        if m: module = m.group(1)
        m = re.match(r"\s*(?:@Instantiable(?:\([^)]*\))? )?(?:public |package |internal |open )?(?:final )?(?:class|struct|actor) (\w+)\b", line)
        if m: owner = m.group(1); owners_module[owner] = module
        m = re.match(r"\s*@Forwarded (?:public |package )?let \w+: (\S.*?)$", line.rstrip())
        if m and owner: forwarded.setdefault(owner, []).append(m.group(1))
    for line in text.splitlines():
        m = re.match(r"(?:public |package )?protocol (\w+)", line)  # an internal protocol too: main imports each module @testable
        if m: protocols.append(m.group(1))
    current = None  # the class whose initializer is next: the first `init(` after its declaration
    for line in text.splitlines():
        # top-level types only: a nested type's initializer is not its owner's
        m = re.match(r"(?:@\w+(?:\([^)]*\))? )*(?:public |package |internal |open )?(?:final )?(?:class|struct|actor) (\w+)\b", line)
        if m:
            if current: classes.setdefault(current, [])  # no initializer before the next type: the implicit init()
            current = m.group(1)
            if line.rstrip().endswith("{}"): classes.setdefault(current, []); current = None  # an empty class: init()
            continue
        m = re.match(r"\s*(?:@\w+ )*(?:nonisolated )?(?:public |package |internal )?init\((.*)\) \{", line)
        if m and current:
            params = []
            for p in split_top(m.group(1)):
                label, type_text = p.split(":", 1)
                names = label.split()  # the argument label is the first name: `_ value` is unlabeled
                params.append(("_" if names[0] == "_" else names[-1], type_text.strip().rsplit(" = ", 1)[0]))
            classes[current] = params; current = None
    if current: classes.setdefault(current, [])  # the last type, with its init() on its own line (a stamp declaration)
    # A type nested one level in a top-level type or its extension (`Outer.Item`), with its own initializer.
    outer, nested = None, None
    for line in text.splitlines():
        m = re.match(r"(?:@\w+(?:\([^)]*\))? )*(?:public |package |internal |open )?(?:final )?(?:class|struct|actor|enum|extension) (\w+)\b", line)
        if m: outer, nested = m.group(1), None; continue
        m = re.match(r"\s+(?:public |package |internal |open )?(?:final )?(?:class|struct) (\w+)\b", line)
        if m and outer:
            nested = f"{outer}.{m.group(1)}"
            if line.rstrip().endswith("{}"): classes.setdefault(nested, []); nested = None
            continue
        m = re.match(r"\s+(?:@\w+ )*(?:nonisolated )?(?:public |package |internal )?init\((.*)\) \{", line)
        if m and nested:
            params = []
            for p in split_top(m.group(1)):
                label, type_text = p.split(":", 1)
                names = label.split()
                params.append(("_" if names[0] == "_" else names[-1], type_text.strip().rsplit(" = ", 1)[0]))
            classes.setdefault(nested, params); nested = None
    aliases = dict(re.findall(r"(?m)^(?:public |package |internal )?typealias (\w+) = (.+?)\s*$", text))
    classes["__aliases"] = aliases
    single = {owner: (owners_module.get(types[0].rstrip("?"), owners_module.get(owner, "Shop")), types[0]) for owner, types in forwarded.items() if len(types) == 1}
    return classes, protocols, single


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
            m = re.match(r"\s*(?:nonisolated )?(?:public )?(?:nonisolated )?struct (\w+)(?:: [\w, ]+)? \{", line)
            if m and (m.group(1).endswith("_Values") or line.rstrip().endswith("{}")): m = None  # a hole's values, not overrides
            if m:
                name = m.group(1) if line.startswith(("nonisolated public struct __", "public struct __", "struct __")) or extension is None else f"{extension}.{m.group(1)}"
                index += 1
                while not re.match(r"\s*(?:public )?init\((?:\) \{.*)?$", lines[index]): index += 1
                params = []
                has_fields = lines[index].rstrip().endswith("init(")
                if has_fields: index += 1
                while has_fields and not re.match(r"\s*\) \{", lines[index]):
                    p = lines[index].strip().rstrip(",")
                    label, rest = p.split(":", 1)
                    type_text = rest.rsplit(" = ", 1)[0].strip()
                    params.append((label.strip(), type_text))
                    index += 1
                structs.setdefault(name, params)
            if extension and re.match(r"\s*(?:@\w+ )*(?:nonisolated )?(?:public )?(?:nonisolated )?static func mock\(\) -> ", line):
                roots.append((extension, []))  # a mock with no parameters, on one line (a package mock beside a public one is ambiguous, as above)
            m = re.match(r"\s*(?:@\w+ )*(?:nonisolated )?(?:public )?(?:nonisolated )?static func mock\($", line)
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
    def __init__(self, classes, protocols, forwarded=None):
        self.aliases = classes.pop("__aliases", {})
        self.classes, self.protocols, self.forwarded = classes, protocols, forwarded or {}
        self.mockable = set()  # types whose generated mock() takes no required argument

    def build(self, type_text, available, tag, depth=0):
        """An expression of type_text, from the closure arguments `available` (type -> name), marking the class it builds."""
        type_text = strip_attributes(type_text)
        if type_text in available: return available[type_text]
        if type_text in self.aliases and depth < 8: return self.build(self.aliases[type_text], available, tag, depth + 1)
        builder = builder_closure(type_text, self.forwarded)
        if builder: return self.closure(builder, tag)
        m = re.match(r"(?:Swift\.)?Result<(.+)>$", type_text)
        if m:  # a Result: its success, built
            parts = split_top(m.group(1))
            inner = self.build(parts[0], available, tag, depth + 1) if len(parts) == 2 else None
            return f"{type_text}.success({inner})" if inner else None
        if type_text.startswith("(") and matching(type_text, 0) == len(type_text) - 1 and closure_shape(type_text) is None:
            # a tuple: each element built, a closure element as a closure
            elements = []
            for element in split_top(type_text[1:-1]):
                m = re.match(r"(\w+): (.+)$", element)
                label, element_type = (m.group(1), m.group(2)) if m else (None, element)
                value = self.closure(element_type, tag) if closure_shape(element_type) else self.build(element_type, available, tag, depth + 1)
                if value is None: return None
                elements.append(f"{label}: {value}" if label else value)
            return f"({', '.join(elements)})" if len(elements) != 1 else None
        if type_text.endswith("?"):
            inner = type_text[:-1]
            # below the field's own value, a cycle ends at an optional: nil
            # a required optional parameter the writer cannot build (a type that needs itself) takes nil, so its mock root is probed
            return available.get(inner) or self.build(inner, available, tag, depth) or "nil"
        m = re.match(r"(Sendable)?ErasedInstantiator<(.+)>$", type_text)
        if m:
            parts = split_top(m.group(2))
            if len(parts) != 2: return None
            inner = self.build(parts[1], available, tag, depth + 1)
            if inner is None:
                if not tag.startswith("sample"): return None
                inner = 'fatalError("a builder of a probe sample")'
            if parts[0] == "()": return f"{type_text} {{ {inner} }}"
            inner_available = dict(available); inner_available[parts[0]] = "argument"
            inner = self.build(parts[1], inner_available, tag, depth + 1)
            return f"{type_text} {{ argument in {inner} }}" if inner else None
        m = re.match(r"(Sendable)?(Instantiator|LazilyInstantiated)<(.+)>$", type_text)
        if m:
            argument = ""
            built = m.group(3)
            forwarded = self.forwarded.get(built)
            inner_available = available
            if forwarded and m.group(2) == "Instantiator":
                argument = "forwarded in "
                inner_available = dict(available); inner_available[forwarded[1]] = "forwarded"
            inner = self.build(built, inner_available, tag, depth + 1)
            if inner is None:
                # A sample's builders are never called (the walk stops at a sample), so its deepest ones may trap.
                if not tag.startswith("sample"): return None
                inner = 'fatalError("a builder of a probe sample")'
            return f"{type_text}({{ {inner} }})" if m.group(2) == "LazilyInstantiated" else f"{type_text} {{ {argument}{inner} }}"
        literals = {"Bool": "true", "Int": "4242", "String": '"probe"', "Double": "42.5", "Void": "()", "()": "()"}
        literals.update({"Swift." + name: value for name, value in list(literals.items()) if name[0].isupper() and name != "Void"})
        if type_text in literals: return literals[type_text]
        name = type_text[4:] if type_text.startswith("any ") else type_text
        if name in self.protocols: return f'__mark(__Probe{name}(), "{tag}")'
        if name in self.classes:
            # deep in a value, a type with a mock that needs no arguments ends the value there (a cycle has no end otherwise)
            if depth >= 3 and name in self.mockable: return f'__mark({name}.mock(), "{tag}")'
            if depth > 6: return None
            arguments = []
            for label, parameter_type in self.classes[name]:
                value = spell_parameter(self, parameter_type, tag + "/" + label, available, depth + 1)
                if value is None:  # a type its initializer cannot reach the end of: its mock, when that needs no argument
                    return f'__mark({name}.mock(), "{tag}")' if name in self.mockable else None
                arguments.append(value if label == "_" else f"{label}: {value}")
            return f'__mark({name}({", ".join(arguments)}), "{tag}")'
        return None

    def closure(self, type_text, tag):
        type_text = builder_closure(type_text, self.forwarded) or type_text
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


def spell_parameter(maker, type_text, tag, available=None, depth=0):
    """A mock() parameter's argument: an @autoclosure takes the expression itself, any other closure a closure, a value
    a value. (Spelling every closure bare, as bare-autoclosures.py did after the fact, dropped every probe of a builder
    parameter such as `apiSendableBuilder: (@Sendable () -> any Api)?`, the kind lane 7's defect hid in.)"""
    type_text = builder_closure(type_text, maker.forwarded) or type_text
    shape = closure_shape(type_text)
    if shape is None: return maker.build(type_text, available or {}, tag, depth)
    if "@autoclosure" in type_text: return maker.build(shape[1], available or {}, tag, depth)
    return maker.closure(type_text, tag)


def builder_closure(type_text, forwarded):
    """`Instantiator<X>.Builder` or `ErasedInstantiator<A, R>.Builder` (SafeDI's typealiases of a builder's closure)
    spelled as the closure it names: `(forwarded property) -> X`, or `(A) -> R`; None for any other type."""
    text = strip_attributes(type_text)
    optional = text.endswith("?") and text.startswith("(") and matching(text, 0) == len(text) - 2
    if optional: text = text[1:-2].strip()
    m = re.match(r"(Sendable)?Instantiator<(.+)>\.Builder$", text)
    if m:
        argument = forwarded.get(m.group(2), (None, None))[1]
        closure = f"({argument or ''}) -> {m.group(2)}"
    else:
        m = re.match(r"(Sendable)?ErasedInstantiator<(.+)>\.Builder$", text)
        if not m: return None
        parts = split_top(m.group(2))
        if len(parts) != 2: return None
        closure = f"({'' if parts[0] == '()' else parts[0]}) -> {parts[1]}"
    return f"({closure})?" if optional else closure


def parameter_kind(type_text):
    """The spelling a parameter's type asks for, which names a probe's kind (dropped-kinds.py counts them)."""
    shape = closure_shape(builder_closure(type_text, {}) or type_text)
    if shape is None: return "value"
    return "autoclosure" if "@autoclosure" in type_text else "closure"


def struct_of(type_text, structs):
    type_text = strip_attributes(type_text)
    return type_text if type_text in structs else None


def field_paths(struct_name, structs, seen, maker, path):
    """Yields (label path, argument expression, nested labels, leaf argument, kind) for every field below struct_name."""
    for label, type_text in structs[struct_name]:
        positional = label.startswith("_ ")
        tag = ".".join(path + [label.split()[-1]])
        nested = struct_of(type_text, structs)
        if nested:
            if nested in seen or len(path) >= 5: continue
            for inner_tag, inner, labels, leaf, kind in field_paths(nested, structs, seen | {nested}, maker, path + [label]):
                yield inner_tag, f"{label}: .init({inner})", [label] + labels if leaf is not None else [], leaf, kind
            continue
        shape = closure_shape(type_text)
        returned = struct_of(shape[1], structs) if shape and not shape[0] else None
        if returned and returned not in seen and len(path) < 5:
            # A closure that returns a nested mock's overrides (a public mock's `widget`): a closure returning each of
            # its fields alone, then every field at once. Only the last joins the mock's every-field probe.
            inner_fields = list(field_paths(returned, structs, seen | {returned}, maker, path + [label]))
            name = label.split()[-1]
            for inner_tag, inner, _, _, kind in inner_fields:
                argument = f"{label}: {{ .init({inner}) }}"
                yield inner_tag, argument, [], None, kind + ", override closure returning overrides"
            if inner_fields:
                every = merged([(labels, leaf) for _, _, labels, leaf, _ in inner_fields if leaf is not None])
                argument = f"{label}: {{ .init({every}) }}"
                yield ".".join(path + [name, "every field"]), argument, [], argument, "override closure returning overrides, every field"
            continue
        if closure_shape(type_text) is None:  # a stored value (a hand-written default parameter): a value unlike its default
            value = maker.build(type_text, {}, tag)
        elif "@autoclosure" in type_text:  # an autoclosure field takes the expression itself
            shape = closure_shape(type_text)
            value = maker.build(shape[1], {}, tag) if shape else None
        else:
            value = maker.closure(type_text, tag)
        if value is None:
            print(f"// skipped: an override {tag}: {type_text} cannot be spelled")
            continue
        argument = value if positional else f"{label}: {value}"
        name = label.split()[-1]
        kind = "override " + (name if name in ("safeDIBuilder", "defaultStamp") else parameter_kind(type_text) + " field")
        shape = closure_shape(type_text)
        if name not in ("safeDIBuilder", "defaultStamp") and shape and strip_attributes(shape[1]).rstrip("?") in maker.classes:
            # a child whose configuration is its bare builder (a type with nothing to configure beneath it): the shape
            # stamps hid, and #1209 handed on as `isLeftOut ? nil : nil` in an entered place
            kind = "override leaf builder" + (" (@Sendable)" if "@Sendable" in type_text else "")
        yield tag, argument, [], argument, kind + (", override nested field" if path else "")


def merged(fields):
    """Every field's argument at once: (nested labels, leaf argument) pairs merged into one argument list, each
    struct's arguments in the order its initializer declares them (the order field_paths yields them)."""
    tree = {}
    for labels, leaf in fields:
        if leaf is None: continue  # one of several closures for one field: only its every-field closure merges
        node = tree
        for label in labels: node = node.setdefault(("struct", label), {})
        node[("leaf", leaf)] = None
    def render(node):
        parts = []
        for (kind, text), child in node.items():
            parts.append(text if kind == "leaf" else f"{text}: .init({render(child)})")
        return ", ".join(parts)
    return render(tree)


def main():
    graph = open(sys.argv[1]).read()
    classes, protocols, forwarded = parse_graph(graph)
    structs, roots = parse_generated(sys.argv[2:])
    maker = Maker(classes, protocols, forwarded)
    for protocol in protocols:
        print(f"final class __Probe{protocol}: {protocol}, @unchecked Sendable {{}}")
    for owner, (module, argument) in sorted(forwarded.items()):
        callers = " ?? ".join(f"(value as? {wrapper}<{owner}>).map {{ builder in {{ builder.instantiate($0 as! {argument}) }} }}" for wrapper in ("Instantiator", "SendableInstantiator"))
        print(f'__forwardedCallers.append(("{module}.{argument}", {{ value -> ((Any) -> Any)? in {callers} }}))')
    # an erased builder that forwards: called with a sample of its argument, as an Instantiator is
    keys = set(forwarded.values())
    default_module = forwarded and sorted(forwarded.values())[0][0] or "Shop"
    erased = sorted(set(re.findall(r"(?:Sendable)?ErasedInstantiator<([^<>]+?), ((?:any )?\w+)>", graph)))
    for argument, result in erased:
        argument = argument.strip()
        if argument == "()" or "(" in argument: continue
        key = (default_module, argument); keys.add(key)
        callers = " ?? ".join(f"(value as? {wrapper}<{argument}, {result}>).map {{ builder in {{ builder.instantiate($0 as! {argument}) }} }}" for wrapper in ("ErasedInstantiator", "SendableErasedInstantiator"))
        print(f'__forwardedCallers.append(("{key[0]}.{argument}", {{ value -> ((Any) -> Any)? in {callers} }}))')
    for module, argument in sorted(keys):
        sample = maker.build(argument, {}, "sample")
        if sample and "fatalError" in sample and "Instantiat" in argument: sample = None  # a forwarded builder is called by the walk, so it would trap: the walk takes a seen value instead
        if not sample: continue
        if sample != "nil" and strip_attributes(argument).rstrip("?") in maker.classes: sample = f"__sample({sample} as {strip_attributes(argument).rstrip('?')})"
        print(f'__constructedSamples["{module}.{argument}"] = {sample} as {argument}')  # a value, a literal or a builder: no sample object
    print("// probes")
    counts = {}
    for root, params in roots:
        counts[root] = counts.get(root, 0) + 1
    maker.mockable = {root for root, params in roots if counts[root] == 1 and all(d for _, _, d in params)}
    for root, params in roots:
        if counts[root] > 1: continue  # one module's mock of a type another module mocks too: the call is ambiguous
        required, required_by_label, required_kinds = [], {}, []
        for label, type_text, has_default in params:
            if has_default: continue
            if parameter_kind(type_text) != "value": required_kinds.append(f"required {parameter_kind(type_text)} parameter")
            value = spell_parameter(maker, type_text, label)
            if value is None:  # said, never silent: dropped-kinds.py lists every mock root no probe reached
                print(f"// skipped: {root}.mock(): its required {label}: {type_text} cannot be spelled")
                break
            required.append(f"{label}: {value}"); required_by_label[label] = f"{label}: {value}"
        else:
            prefix = ", ".join(required)
            # Each probe line ends with its kinds, which dropped-kinds.py counts, so a kind dropped in every graph fails.
            print(f'_ = __probe("{root}.mock()", showsMarks: true) {{ {root}.mock({prefix}) }} // kind: ' + ", ".join(["mock() with no override"] + sorted(set(required_kinds))))
            # A flat parameter with a default (a promoted dependency or a hand-written default): a supplied value,
            # alone, then with every other flat parameter and override at once. Parameters are in declaration order.
            flat = []
            for label, type_text, has_default in params:
                if not has_default or label == "safeDIOverrides": continue
                value = spell_parameter(maker, type_text, "flat." + label)
                if value is None:
                    print(f"// skipped: {root}.mock(flat.{label}): {type_text} cannot be spelled")
                    continue
                flat.append((label, f"{label}: {value}", "flat defaultStamp" if label == "defaultStamp" else f"flat {parameter_kind(type_text)} parameter"))
            def call_with(flat_arguments, overrides_argument):
                """Arguments in the mock's declared order: every required one, and the given flat ones and overrides."""
                ordered = []
                for label, type_text, has_default in params:
                    if not has_default: ordered.append(required_by_label[label])
                    elif label == "safeDIOverrides":
                        if overrides_argument: ordered.append(overrides_argument)
                    else: ordered += [a for l, a, _ in flat_arguments if l == label]
                return ", ".join(ordered)
            for label, argument, kind in flat:
                print(f'_ = __probe("{root}.mock(flat.{label})", showsMarks: true) {{ {root}.mock({call_with([(label, argument, kind)], None)}) }} // kind: {kind}')
            overrides = [(l, t) for l, t, d in params if l == "safeDIOverrides"]
            struct_name = None
            if overrides:
                struct_name = struct_of(overrides[0][1], structs) or struct_of(f"{root}.{overrides[0][1]}", structs)
            fields = list(field_paths(struct_name, structs, {struct_name}, maker, [])) if struct_name else []
            for tag, argument, _, _, kind in fields:
                print(f'_ = __probe("{root}.mock({tag})", showsMarks: true) {{ {root}.mock({call_with([], f"safeDIOverrides: .init({argument})")}) }} // kind: {kind}')
            if len(fields) + len(flat) > 1:  # every flat parameter and every field at once
                every = f"safeDIOverrides: .init({merged([(labels, leaf) for _, _, labels, leaf, _ in fields])})" if fields else None
                print(f'_ = __probe("{root}.mock(every field)", showsMarks: true) {{ {root}.mock({call_with(flat, every)}) }} // kind: every field')


if __name__ == "__main__":
    main()
