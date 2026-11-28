#!/usr/bin/env python3
"""mock-builder-per-type-differences.py [--ignore-holds] BEFORE AFTER [BEFORE AFTER …]

The expectation rewrite of the approved difference "one builder per mocked type". BEFORE is a generated file whose
every `mock()` declares, as local functions, the functions that build what it reaches. AFTER is the same module's file
where a mocked type's function is declared once, as `static func __safeDI_mockBuilder…` in the type's own extension,
and called from each `mock()` and each other builder that reaches the type.

The rewrite puts each called builder back as a local function of the calling `mock()`, removes from each call the
arguments that name the captured bindings, removes the builders, and compares the result with BEFORE byte for byte.
Two facts are read from BEFORE, both checked by that comparison: the local name of each function, and the line of the
`mock()` body where it is declared. A function of AFTER is matched to the function of BEFORE whose text is equal once
every function name is replaced by the text of the function it names.

Anything unexpected fails closed: the pair is printed as unclassified and the exit status is 1. The count of
unclassified pairs is the gate. While `AWAITING_CELLS` is empty the entry is held (exit 1) unless `--ignore-holds`.

What it proves is "at most one builder per type, and the right text where there is one". An after text that keeps
every function local is equal to the before text and passes: that builders exist where the conditions allow is a count
for another gate. What a text comparison cannot show is listed, not assumed: that the type's initializer is not spelled `nonisolated`
(condition 1) is in the type's source, not in the generated text; values are the value and override oracle's.
"""
import hashlib, re, sys

# The value tests that prove a builder call returns what the local function returned. Empty: the entry is held.
AWAITING_CELLS = []

BUILDER = "__safeDI_mockBuilder"
MOCK_START = re.compile(r"^    ((?:\S+ )*)static func mock\(")
BUILDER_START = re.compile(r"^    ((?:\S+ )*)static func (" + BUILDER + r"\w*)\((.*)\) -> (.+) \{$")
LOCAL_START = re.compile(r"^        ((?:@\w+ |nonisolated )*)func (__safeDI_\w+)\(")
LOCAL_CALL = re.compile(r"(?<![\w.])(__safeDI_\w+)\(")
BUILDER_CALL = re.compile(r"(?<![\w.])([\w.]+)\.(" + BUILDER + r"\w*)\(")
ACCESS = re.compile(r"\b(?:public|internal|package|fileprivate|private) ")


class Refused(Exception):
    pass


def refuse(why):
    raise Refused(why)


def split_top_level(text):
    parts, depth, current = [], 0, ""
    for index, character in enumerate(text):
        if character in "(<[": depth += 1
        elif character in ")]": depth -= 1
        elif character == ">" and text[index - 1] != "-": depth -= 1
        if character == "," and depth == 0:
            parts.append(current.strip()); current = ""
        else: current += character
    if current.strip(): parts.append(current.strip())
    return parts


class Function:
    def __init__(self, header, body):
        self.header, self.body = header, body
        self.name = LOCAL_START.match(header).group(2)
        self.sendable = "@Sendable" in LOCAL_START.match(header).group(1)


class Scope:
    """The local functions of one `mock()` body or one builder, and its other lines in order."""

    def __init__(self, lines, where):
        self.functions, self.items, self.memo, self.where = {}, [], {}, where
        index = 0
        while index < len(lines):
            if LOCAL_START.match(lines[index]):
                end = index + 1
                while end < len(lines) and lines[end] != "        }": end += 1
                if end == len(lines): refuse(f"{where}: a local function that does not end")
                function = Function(lines[index], lines[index + 1:end])
                if function.name in self.functions: refuse(f"{where}: two local functions named {function.name}")
                self.functions[function.name] = function
                self.items.append(("function", function.name)); index = end + 1
            else:
                self.items.append(("line", lines[index])); index += 1

    def statements(self):
        return [item for kind, item in self.items if kind == "line"]


class Builder:
    def __init__(self, type_name, attributes, name, parameters, returns, lines, conditions):
        self.type_name, self.attributes, self.name, self.returns = type_name, attributes, name, returns
        self.parameters = [tuple(parameter.split(": ", 1)) for parameter in split_top_level(parameters)]
        self.key, self.conditions, self.calls, self.captures = (type_name, name), conditions, 0, None
        self.scope = Scope(lines, f"{type_name}.{name}")


class Mock:
    def __init__(self, type_name, attributes, signature, lines, conditions):
        self.type_name, self.attributes, self.signature, self.lines, self.conditions = type_name, attributes, signature, lines, conditions


REMOVED = "\0a builder was here"


def parse(text):
    """The file as pieces: ('text', lines), ('mock', Mock) and ('builder', Builder). A declaration's attributes are
    those on its own line and on the lines directly above it; its conditions are the `#if` lines it stands inside."""
    lines, pieces, index, extension, plain, conditions = text.split("\n"), [], 0, None, [], []
    def attributes_above(prefix):
        above = []
        while plain and re.match(r"^    @\S", plain[-1]): above.insert(0, plain.pop().strip())
        return " ".join(above + [prefix.strip()]).strip()
    while index < len(lines):
        line = lines[index]
        if line.startswith("#if "): conditions.append(line)
        elif line.startswith("#else"): conditions[-1:] = [conditions[-1] + "\n" + line]
        elif line == "#endif": conditions.pop()
        match = re.match(r"^extension ([\w.]+)", line)
        if match: extension = match.group(1)
        elif line == "}": extension = None
        mock, builder = MOCK_START.match(line), BUILDER_START.match(line)
        if mock and extension:
            attributes, start = attributes_above(mock.group(1)), index
            while not lines[index].endswith("{"): index += 1
            end = index + 1
            while lines[end] != "    }": end += 1
            pieces.append(("text", plain)); plain = []
            pieces.append(("mock", Mock(extension, attributes, lines[start:index + 1], lines[index + 1:end], tuple(conditions))))
            index = end
            plain.append(lines[index])
        elif builder:
            if extension is None: refuse(f"a builder outside an extension: {line.strip()[:80]}")
            attributes, end = attributes_above(builder.group(1)), index + 1
            while lines[end] != "    }": end += 1
            pieces.append(("text", plain)); plain = [REMOVED]
            pieces.append(("builder", Builder(extension, attributes, builder.group(2), builder.group(3), builder.group(4), lines[index + 1:end], tuple(conditions))))
            index = end
        elif BUILDER in line and "static func" in line: refuse(f"a builder declaration this script cannot read: {line.strip()[:80]}")
        else: plain.append(line)
        index += 1
    pieces.append(("text", plain))
    return pieces


def bound_in(lines, label, indentation):
    pattern = re.compile(r"^" + indentation + r"(?:let|var) " + re.escape(label) + r"\b")
    return sum(1 for line in lines if pattern.match(line))


class File:
    def __init__(self, before_text, after_text):
        self.before, self.after = parse(before_text), parse(after_text)
        self.builders = {}
        for kind, piece in self.after:
            if kind == "builder":
                if piece.key in self.builders: refuse(f"two builders named {piece.type_name}.{piece.name}")
                self.builders[piece.key] = piece
        if any(kind == "builder" for kind, _ in self.before): refuse("the before text declares a builder")
        self.mocks_of = {}
        for kind, piece in self.after:
            if kind == "mock": self.mocks_of.setdefault(piece.type_name, []).append(piece)
        for builder in self.builders.values():
            where = f"{builder.type_name}.{builder.name}"
            if builder.returns != builder.type_name: refuse(f"{where} is not in the extension of the type it returns ({builder.returns})")
            if builder.type_name not in self.mocks_of: refuse(f"a builder for {builder.type_name}, whose mock() this file does not hold (condition 4)")
            if ACCESS.search(builder.attributes + " "): refuse(f"{where} states an access level ('{builder.attributes}')")
            spelled = sorted(set(ACCESS.sub("", mock.attributes + " ").strip() for mock in self.mocks_of[builder.type_name]))
            if builder.attributes not in spelled: refuse(f"{where} spells '{builder.attributes}', its type's mock() spells {spelled}")
            if builder.conditions not in [mock.conditions for mock in self.mocks_of[builder.type_name]]:
                refuse(f"{where} is not inside the conditions its type's mock() is inside")
            if builder.parameters[-1] != ("safeDIOverrides", f"{builder.type_name}.SafeDIMockConfiguration"):
                refuse(f"{where}'s last parameter is not its type's configuration")
            for label, type_ in builder.parameters:
                if not re.match(r"^\w+$", label) or re.match(r"^(?:sending|isolated|inout|borrowing|consuming|__owned|__shared|@\w+) ", type_) or " = " in type_:
                    refuse(f"{where}'s parameter '{label}: {type_}' is more than a label and a type")
            builder.scope.key = builder.key
            reached, pending = set(), [m.group(1) for line in builder.scope.statements() for m in LOCAL_CALL.finditer(line)]
            while pending:
                name = pending.pop()
                if name in reached or name not in builder.scope.functions: continue
                reached.add(name); pending += [m.group(1) for line in builder.scope.functions[name].body for m in LOCAL_CALL.finditer(line)]
            stale = set(builder.scope.functions) - reached
            if stale: refuse(f"{where}: nothing reaches its local function {sorted(stale)[0]}")
        self.find_captures()
        self.builder_memo, self.reached_builders = {}, set()
        for builder in self.builders.values():
            lines = builder.scope.statements() + [line for function in builder.scope.functions.values() for line in function.body]
            for label in builder.captures:
                if not any(re.search(r"(?<![\w.`])" + re.escape(label) + r"(?![\w`:])", line) for line in lines):
                    refuse(f"{builder.type_name}.{builder.name} takes '{label}' and never reads it")
        forms = {}
        for key in self.builders:
            form = (key[0], self.builder_normal_form(key))
            if form in forms: refuse(f"{key[0]}.{key[1]} and {forms[form]} are one builder written twice")
            forms[form] = key[1]
        self.counts = dict(builders=len(self.builders), calls_unfolded=0, mocks_rewritten=0)

    def all_scopes(self):
        for kind, piece in self.after:
            if kind == "mock": yield piece.scope
            elif kind == "builder": yield piece.scope

    def find_captures(self):
        """A builder's captures: its longest run of leading parameters every call hands as `label: label`."""
        for kind, piece in self.after:
            if kind == "mock": piece.scope = Scope(piece.lines, piece.type_name + ".mock()")
        runs = {}
        for scope in self.all_scopes():
            texts = scope.statements() + [line for function in scope.functions.values() for line in function.body]
            for line in texts:
                for match in BUILDER_CALL.finditer(line):
                    key = (match.group(1), match.group(2))
                    if key not in self.builders: refuse(f"{scope.where} calls {key[0]}.{key[1]}, which this file does not declare")
                    builder, rest, run = self.builders[key], line[match.end():], 0
                    builder.calls += 1
                    for label, _ in builder.parameters[:-1]:
                        if rest.startswith(f"{label}: {label}, "):
                            rest = rest[len(f"{label}: {label}, "):]; run += 1
                        else: break
                    runs[key] = min(runs.get(key, run), run)
        for key, builder in self.builders.items():
            if builder.calls == 0: refuse(f"nothing calls {key[0]}.{key[1]}")
            builder.captures = [label for label, _ in builder.parameters[:runs[key]]]

    # Normal forms: a function's text with every function name replaced by the text of the function it names.

    def render(self, lines, scope, local_name, builder_name, caller_attributes, sendable, bound):
        """`lines` with local calls renamed and builder calls put back as calls of a local function."""
        def builder_call(match):
            key = (match.group(1), match.group(2))
            builder = self.builders[key]
            if sendable: refuse(f"{scope.where} calls {key[0]}.{key[1]} beneath a @Sendable function (condition 3)")
            if builder.attributes not in ("", ACCESS.sub("", caller_attributes + " ").strip()):
                refuse(f"{scope.where}, spelling '{caller_attributes}', calls {key[0]}.{key[1]}, spelling '{builder.attributes}' (condition 2)")
            bound(builder.captures, f"{key[0]}.{key[1]}")
            return builder_name(key) + "("
        def local_call(match):
            return (local_name(match.group(1)) if match.group(1) in scope.functions else match.group(1)) + "("
        return [LOCAL_CALL.sub(local_call, BUILDER_CALL.sub(builder_call, line)) for line in lines]

    def strip_captures(self, line, scope):
        """Fails unless every builder call of `line` hands its captures as `label: label`, and removes them."""
        position = 0
        while True:
            match = BUILDER_CALL.search(line, position)
            if not match: return line
            builder = self.builders[(match.group(1), match.group(2))]
            arguments = "".join(f"{label}: {label}, " for label in builder.captures)
            if not line[match.end():].startswith(arguments): refuse(f"{scope.where}: a call of {builder.type_name}.{builder.name} does not hand its captures by their own names")
            line = line[:match.end()] + line[match.end() + len(arguments):]
            position = match.end()

    def function_text(self, scope, function, own_name, local_name, builder_name, caller_attributes, sendable, bound):
        header = function.header.replace(f"func {function.name}(", f"func {own_name}(", 1)
        body = [self.strip_captures(line, scope) for line in function.body]
        declared = set(re.findall(r"^\s+(?:let|var) (\w+)\b", "\n".join(function.body), re.M)) | set(re.findall(r"[(,] ?(?:\w+ )?(\w+): ", function.header.split("(", 1)[1]))
        def bound_here(captures, callee):
            for label in captures:
                if label in declared: refuse(f"{scope.where}: {function.name} binds '{label}' itself and hands it to {callee}, which read the mock()'s")
                if hasattr(scope, "key") and label not in self.builders[scope.key].captures: refuse(f"{scope.where} hands {callee} '{label}', which it did not capture")
            bound(captures, callee)
        return [header] + self.render(body, scope, local_name, builder_name, caller_attributes, sendable or function.sendable, bound_here) + ["        }"]

    def builder_as_function(self, builder, own_name, local_name, builder_name, bound):
        """The builder as the local function it replaced: no captures, no attributes, its own lines one level in."""
        own = ", ".join(f"{label}: {type_}" for label, type_ in builder.parameters[len(builder.captures):])
        statements = [self.strip_captures(line, builder.scope) for line in builder.scope.statements()]
        if statements and not statements[0].startswith("            "): statements = ["    " + line if line else line for line in statements]
        declared = set(re.findall(r"^            (?:let|var) (\w+)\b", "\n".join(statements), re.M)) | {label for label, _ in builder.parameters[len(builder.captures):]}
        def bound_here(captures, callee):
            for label in captures:
                if label in declared: refuse(f"{builder.type_name}.{builder.name} binds '{label}' itself and hands it to {callee}, which read the mock()'s")
                if label not in builder.captures: refuse(f"{builder.type_name}.{builder.name} hands {callee} '{label}', which it did not capture")
            bound(captures, callee)
        return [f"        func {own_name}({own}) -> {builder.returns} {{"] + self.render(statements, builder.scope, local_name, builder_name, builder.attributes, False, bound_here) + ["        }"]

    def normal_form(self, scope, name, attributes):
        if name in scope.memo: return scope.memo[name]
        scope.memo[name] = f"<recursive {name}>"
        text = self.function_text(scope, scope.functions[name], "§", lambda callee: "<" + self.normal_form(scope, callee, attributes) + ">",
                                  lambda key: "<" + self.builder_normal_form(key) + ">", attributes, False, lambda captures, callee: None)
        scope.memo[name] = hashlib.sha1("\n".join(text).encode()).hexdigest()
        return scope.memo[name]

    def builder_normal_form(self, key):
        if key in self.builder_memo: return self.builder_memo[key]
        self.builder_memo[key] = f"<recursive {key[0]}.{key[1]}>"
        builder = self.builders[key]
        text = self.builder_as_function(builder, "§", lambda callee: "<" + self.normal_form(builder.scope, callee, builder.attributes) + ">",
                                        lambda callee: "<" + self.builder_normal_form(callee) + ">", lambda captures, callee: None)
        self.builder_memo[key] = hashlib.sha1("\n".join(text).encode()).hexdigest()
        return self.builder_memo[key]

    # The rewrite of one mock().

    def rewrite_mock(self, before, after):
        where = after.type_name + ".mock()"
        before_scope, scope = Scope(before.lines, where + " (before)"), after.scope
        names = {}
        for name in before_scope.functions:
            form = self.normal_form(before_scope, name, before.attributes)
            if form in names: refuse(f"{where}: the before text declares one function twice, as {names[form]} and {name}")
            names[form] = name
        def bound(captures, callee):
            for label in captures:
                count = bound_in(scope.statements(), label, "        ") + sum(1 for line in after.signature if re.match(r"^\s+(?:\w+ )?" + re.escape(label) + r": ", line))
                if count != 1: refuse(f"{where}: '{label}', which {callee} captured, is bound {count} times by the mock()")
        def name_of(form, what):
            if form not in names: refuse(f"{where}: the before text declares no function equal to {what}")
            return names[form]
        # Every function the after text gives this mock(): its own reachable ones, and each builder it reaches unfolded.
        sources, pending, reached_own = {}, [], set()
        def reach(lines, in_scope):
            for line in lines:
                for match in LOCAL_CALL.finditer(line):
                    if match.group(1) in in_scope.functions: pending.append(("local", in_scope, match.group(1)))
                for match in BUILDER_CALL.finditer(line): pending.append(("builder", (match.group(1), match.group(2))))
        reach(scope.statements(), scope)
        seen = set()
        while pending:
            item = pending.pop()
            identity = (item[0], id(item[1]), item[2]) if item[0] == "local" else item
            if identity in seen: continue
            seen.add(identity)
            if item[0] == "local":
                _, in_scope, name = item
                attributes = after.attributes if in_scope is scope else self.builders[in_scope.key].attributes
                if in_scope is scope: reached_own.add(name)
                sources.setdefault(self.normal_form(in_scope, name, attributes), item)
                reach(in_scope.functions[name].body, in_scope)
            else:
                builder = self.builders[item[1]]
                sources.setdefault(self.builder_normal_form(item[1]), item)
                self.reached_builders.add(item[1])
                reach(builder.scope.statements(), builder.scope)
                self.counts["calls_unfolded"] += 1
        stale = set(scope.functions) - reached_own
        if stale: refuse(f"{where}: nothing reaches its local function {sorted(stale)[0]}")
        missing = set(names) - set(sources)
        if missing: refuse(f"{where}: the after text gives nothing equal to the before text's {names[sorted(missing)[0]]}")
        for form, item in sources.items(): name_of(form, item[2] if item[0] == "local" else ".".join(item[1]))
        builder_name = lambda key: name_of(self.builder_normal_form(key), ".".join(key))
        out, statements = list(after.signature), iter(self.render([self.strip_captures(line, scope) for line in scope.statements()], scope,
            lambda callee: name_of(self.normal_form(scope, callee, after.attributes), callee), builder_name, after.attributes, False, bound))
        for kind, item in before_scope.items:
            if kind == "line":
                line = next(statements, None)
                if line is None: refuse(f"{where}: fewer statements than the before text")
                out.append(line)
            else:
                source = sources[self.normal_form(before_scope, item, before.attributes)]
                if source[0] == "local":
                    _, in_scope, name = source
                    attributes = after.attributes if in_scope is scope else self.builders[in_scope.key].attributes
                    out += self.function_text(in_scope, in_scope.functions[name], item, lambda callee, s=in_scope, a=attributes: name_of(self.normal_form(s, callee, a), callee), builder_name, attributes, False, bound)
                else:
                    builder = self.builders[source[1]]
                    out += self.builder_as_function(builder, item, lambda callee, b=builder: name_of(self.normal_form(b.scope, callee, b.attributes), callee), builder_name, bound)
        if next(statements, None) is not None: refuse(f"{where}: more statements than the before text")
        return out

    def rewrite(self):
        before_mocks = [piece for kind, piece in self.before if kind == "mock"]
        after_mocks = [piece for kind, piece in self.after if kind == "mock"]
        if [mock.type_name for mock in before_mocks] != [mock.type_name for mock in after_mocks]: refuse("the two texts do not hold the same mock()s in the same order")
        out, mocks = [], iter(zip(before_mocks, after_mocks))
        for kind, piece in self.after:
            if kind == "text": out += piece
            elif kind == "mock":
                before, after = next(mocks)
                if before.signature + before.lines == after.signature + after.lines: out += after.signature + after.lines
                else:
                    out += self.rewrite_mock(before, after); self.counts["mocks_rewritten"] += 1
        unreached = sorted(set(self.builders) - self.reached_builders)
        if unreached: refuse(f"no mock() reaches {unreached[0][0]}.{unreached[0][1]}")
        text = "\n".join(out)
        # An extension left holding nothing but the builders that were removed goes with them, and so does a
        # condition left holding nothing but that extension. An extension that never held a builder stays.
        removed = "(?:" + re.escape(REMOVED) + "\n)+"
        text = re.sub(r"\n\n#if [^\n]+\nextension [\w.]+ \{\n" + removed + r"\}\n#endif", "", text)
        text = re.sub(r"\n\nextension [\w.]+ \{\n" + removed + r"\}", "", text)
        text = text.replace(REMOVED + "\n", "")
        return text


def classify(before_path, after_path):
    before_text, after_text = open(before_path).read(), open(after_path).read()
    if before_text == after_text: return "equal", None, {}
    try:
        file = File(before_text, after_text)
        rewritten = file.rewrite()
    except Refused as refusal:
        return "unclassified", str(refusal), {}
    if rewritten == before_text: return "equal after rewrite", None, file.counts
    before_lines, rewritten_lines = before_text.split("\n"), rewritten.split("\n")
    for index, (left, right) in enumerate(zip(before_lines, rewritten_lines)):
        if left != right: return "unclassified", f"line {index + 1} still differs:\n  before:    {left[:200]}\n  rewritten: {right[:200]}", file.counts
    return "unclassified", f"the texts differ in length ({len(before_lines)} lines before, {len(rewritten_lines)} rewritten)", file.counts


def main():
    arguments = [argument for argument in sys.argv[1:] if argument != "--ignore-holds"]
    if not arguments or len(arguments) % 2: sys.exit(__doc__)
    tally = {"equal": 0, "equal after rewrite": 0, "unclassified": 0}
    for before_path, after_path in zip(arguments[::2], arguments[1::2]):
        status, why, counts = classify(before_path, after_path)
        tally[status] += 1
        print(f"{status}: {after_path} {counts if counts else ''}")
        if why: print(f"  {why}")
    held = not AWAITING_CELLS and "--ignore-holds" not in sys.argv and tally["equal after rewrite"] > 0
    print(f"pairs {sum(tally.values())}: equal {tally['equal']}, equal after rewrite {tally['equal after rewrite']}, unclassified {tally['unclassified']}" + (", held: no value test is named for this entry" if held else ""))
    sys.exit(1 if tally["unclassified"] or held else 0)


main()
