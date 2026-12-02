import random, sys
# The valid mode (flag v) repairs a drawn graph so that SafeDI accepts it. Without it about four mock graphs in five are
# refused by both tools for one of three reasons, each a property of a whole path from a root or a mocked type that the draws above make one type at
# a time: a type receives a label in a form no type above it declares (`is not @Instantiated or @Forwarded`), the nearest
# type that declares the label declares it in another form than the reader wants (`is hidden`), or
# a `Sendable` builder or lazy edge lies between a reader and a declaration that is not `Sendable` (`cannot be received
# inside a @Sendable function`). The repair reads every path from `Root` and from each mocked type as SafeDI does, and for the first violation
# takes the first of these that leaves fewer violations: retype the declaration to the form the reader wants, retype the
# reader to the declared form, declare the label on `Root`, make the declaration or the edge's builder `Sendable` or not;
# and otherwise drops the receive. It draws nothing, so both declaration orders repair alike.
WRAPPERS = ("SendableLazilyInstantiated", "LazilyInstantiated", "SendableInstantiator", "Instantiator")
def unwrap(t):
    for w in WRAPPERS:
        if t.startswith(w + "<") and t.endswith(">"): return w, t[len(w) + 1:-1]
    return "", t
def bare(t):
    t = t[:-1] if t.endswith("?") else t
    return t[1:-1] if t.startswith("(") and t.endswith(")") else t
def provides(t):
    # A lazily instantiated declaration gives the types beneath it the instance too.
    w, inner = unwrap(t)
    return {t, inner} if "Lazily" in w else {t}
def is_sendable(t): return unwrap(t)[0] not in ("LazilyInstantiated", "Instantiator")
def reads(dep):
    m, l, t = dep
    if "fulfilledByDependencyNamed" in m: return m.split('"')[1], bare(m.split("ofType: ")[1].split(".self")[0]), "onlyIfAvailable" in m
    return l, bare(t), "onlyIfAvailable" in m
def declaration(c, label):
    for i, (m, l, t) in enumerate(c["deps"]):
        if l == label and (m.startswith("@Instantiated") or m.startswith("@Forwarded") or "fulfilledByDependencyNamed" in m): return i, bare(t)
    return None
def violations(classes):
    found = []
    def visit(name, frames, production):
        c = classes[name]
        for index, dep in enumerate(c["deps"]):
            if dep[0].startswith("@Received"):
                source, wanted, optional = reads(dep)
                crossed = []; nearer = None; settled = False
                # A nearer declaration of the label in another form hides a farther one, for an optional receive too.
                for owner, edge, sendable_edge in reversed(frames):
                    if sendable_edge: crossed.append((owner, edge))
                    declared = declaration(classes[owner], source)
                    if declared is not None:
                        if wanted not in provides(declared[1]): nearer = (owner, declared[0])
                        elif crossed and not is_sendable(declared[1]): found.append(("sendable", name, index, owner, declared[0], tuple(crossed)))
                        settled = True
                        break
                if nearer is not None: found.append(("mismatch", name, index, nearer[0], nearer[1], ()))
                # A mock root takes what nothing above declares as a parameter.
                elif not settled and not optional and production: found.append(("missing", name, index, None, None, ()))
            elif dep[0].startswith("@Instantiated"):
                w, inner = unwrap(dep[2])
                if inner in classes and inner != name and all(inner != f[0] for f in frames):
                    visit(inner, frames + [(name, index, w.startswith("Sendable"))], production)
    visit("Root", [], True)
    for name, c in classes.items():
        if "generateMock: true" in c["attrs"] and name != "Root": visit(name, [], False)
    return found
def repair(classes, labels, base):
    if "Root" not in classes: return
    for _ in range(400):
        found = violations(classes)
        if not found: return
        kind, name, index, owner, declared_index, crossed = found[0]
        dep = classes[name]["deps"][index]
        source, wanted, optional = reads(dep)
        renamed = "fulfilledByDependencyNamed" in dep[0]
        candidates = []   # each a list of (class name, dependency index or None to append, new dependency)
        if kind == "mismatch":
            declared = classes[owner]["deps"][declared_index]
            if declared[0].startswith("@Instantiated") and source in labels and unwrap(wanted)[1] == base[labels.index(source)] and unwrap(declared[2])[1] == base[labels.index(source)]:
                candidates.append([(owner, declared_index, [declared[0], declared[1], wanted])])
            if not renamed and " " not in declared[2]:
                candidates.append([(name, index, [dep[0], dep[1], declared[2] + ("?" if optional else "")])])
        elif kind == "missing":
            if source in labels and unwrap(wanted)[1] == base[labels.index(source)] and declaration(classes["Root"], source) is None:
                b = base[labels.index(source)]
                candidates.append([("Root", None, ['@Instantiated(fulfilledByType: "X' + b[1:] + '")' if b.startswith("Q") else "@Instantiated", source, wanted])])
        else:
            declared = classes[owner]["deps"][declared_index]
            if declared[0].startswith("@Instantiated") and not renamed and bare(dep[2]) == declared[2]:
                candidates.append([(owner, declared_index, [declared[0], declared[1], "Sendable" + declared[2]]), (name, index, [dep[0], dep[1], "Sendable" + dep[2]])])
            candidates.append([(o, e, [classes[o]["deps"][e][0], classes[o]["deps"][e][1], classes[o]["deps"][e][2][len("Sendable"):]]) for o, e in crossed])
        count = len(found)
        for candidate in candidates:
            before = {n: [list(d) for d in classes[n]["deps"]] for n, _, _ in candidate}
            for n, i, new in candidate:
                if i is None: classes[n]["deps"].append(new)
                else: classes[n]["deps"][i] = new
            if len(violations(classes)) < count: break
            for n in before: classes[n]["deps"] = before[n]
        else:
            del classes[name]["deps"][index]
def gen(seed, reverse=False, mocks=False, autoclosure=False, valid=False):
    r = random.Random(seed)
    # The autoclosure mode (flag a) gives half the X types, from a stream of its own so every other draw is as without
    # it, a default-valued `@Sendable` `@autoclosure` parameter, which a mock reads from its configuration.
    pr = random.Random(seed ^ 0x61757463)
    # The mocks mode decides which types generate a mock from a stream of its own, so every other draw is the
    # production mode's: most types are mocked, the parents and the root too, which the production mode never mocks.
    mr = random.Random(seed ^ 0x6D6F636B)
    # Difference 52's shapes come from a stream of their own too, so every graph drawn before them is unchanged: a rename
    # of a concrete type that keeps its label and retypes it to the protocol the type conforms to, and a child beneath a
    # reader that renames the reader's rename.
    ar = random.Random(seed ^ 0x52)
    def mocked(production_chance):
        drawn = r.random() < production_chance if production_chance is not None else False
        if mocks: return "(generateMock: true)" if mr.random() < 0.7 else ""
        return "(generateMock: true)" if drawn else ""
    L = ["import SafeDI"]
    def cls(name, deps, attrs="", conf=", Sendable", order=True, polls=False):
        # A class is kept as its parts until the whole graph is drawn, so that the valid mode can repair its
        # dependencies first; `render` writes the text every mode wrote before.
        L.append({"name": name, "deps": [list(d) for d in deps], "attrs": attrs, "conf": conf, "order": order, "polls": polls})
    def render(c):
        name, deps, attrs, conf, polls = c["name"], c["deps"], c["attrs"], c["conf"], c["polls"]
        if reverse and c["order"]: deps = list(reversed(deps))
        params = ", ".join([f"{l}: {t}" for _, l, t in deps] + (["pollInterval: @autoclosure @escaping @Sendable () -> Int = 3"] if polls else []))
        body = " ".join([f"self.{l} = {l};" for _, l, t in deps] + (["self.pollInterval = pollInterval();"] if polls else []))
        lines = [f"@Instantiable{attrs} public final class {name}: Instantiable{conf} {{", f"    public init({params}) {{ {body} }}"]
        for m, l, t in deps: lines.append(f"    {m} let {l}: {t}")
        if polls: lines.append("    let pollInterval: Int")
        return lines + ["}"]
    nx = r.randint(1, 2)
    labels = [f"x{i}" for i in range(nx)]
    base = []   # per label: ("X", type) or ("P", protocol)
    for i in range(nx):
        L.append(f"public protocol Q{i}: Sendable {{}}")
        cls(f"X{i}", [], conf=f", Q{i}", polls=autoclosure and pr.random() < 0.5)
        base.append(f"Q{i}" if r.random() < 0.25 else f"X{i}")
    cls("Other", [])
    fam = [("builder" if r.random() < 0.25 else "value") for _ in range(nx)]
    mix = r.random() < 0.12
    # The macro rejects `fulfilledByType:` on an `Instantiator`, and a protocol is not `Instantiable`, so a label drawn as
    # a protocol is never built or received through a builder: a builder-family label takes its concrete type, and a
    # mixed draw reads a builder form of a protocol label as the value. Neither draws from `r`, so every other graph of
    # a seed is the one it was.
    for i in range(nx):
        if base[i].startswith("Q") and fam[i] == "builder" and not mix: base[i] = f"X{i}"
    def inst(i, form):
        B = base[i]; lab = labels[i]
        if B.startswith("Q") and form in ("builder", "sbuilder"): form = "val"
        m = f'@Instantiated(fulfilledByType: "X{i}")' if B.startswith("Q") else "@Instantiated"
        T = {"val": B, "lazy": f"LazilyInstantiated<{B}>", "slazy": f"SendableLazilyInstantiated<{B}>",
             "builder": f"Instantiator<{B}>", "sbuilder": f"SendableInstantiator<{B}>"}[form]
        return (m, lab, T)
    readers = []
    for k in range(r.randint(1, 3)):
        deps = []
        for i, lab in enumerate(labels):
            B = base[i]
            if mix: pool = ["none", "req", "reqlazy", "reqbuilder", "opt", "opt", "optlazy", "optslazy", "optbuilder", "optsbuilder", "rename", "optrename", "optrename"]
            elif fam[i] == "value": pool = ["none", "req", "opt", "opt", "optlazy", "optslazy", "rename", "rename", "optrename", "optrename", "reqlazy"]
            else: pool = ["none", "reqbuilder", "optbuilder", "optbuilder", "optsbuilder"]
            c = r.choice(pool)
            if B.startswith("Q"): c = {"reqbuilder": "req", "optbuilder": "opt", "optsbuilder": "opt"}.get(c, c)
            O = "@Received(onlyIfAvailable: true)"
            if c == "req": deps.append(("@Received", lab, B))
            elif c == "reqlazy": deps.append(("@Received", lab, f"LazilyInstantiated<{B}>"))
            elif c == "reqbuilder": deps.append(("@Received", lab, f"Instantiator<{B}>"))
            elif c == "opt": deps.append((O, lab, B + "?"))
            elif c == "optlazy": deps.append((O, lab, f"LazilyInstantiated<{B}>?"))
            elif c == "optslazy": deps.append((O, lab, f"SendableLazilyInstantiated<{B}>?"))
            elif c == "optbuilder": deps.append((O, lab, f"Instantiator<{B}>?"))
            elif c == "optsbuilder": deps.append((O, lab, f"SendableInstantiator<{B}>?"))
            elif c == "rename":
                if ar.random() < 0.3 and B.startswith("X"): deps.append((f'@Received(fulfilledByDependencyNamed: "{lab}", ofType: {B}.self)', lab, f"any Q{i}"))
                else: deps.append((f'@Received(fulfilledByDependencyNamed: "{lab}", ofType: {B}.self)', f"r{k}{lab}", B))
            elif c == "optrename":
                if ar.random() < 0.3 and B.startswith("X"): deps.append((f'@Received(fulfilledByDependencyNamed: "{lab}", ofType: {B}?.self, onlyIfAvailable: true)', lab, f"(any Q{i})?"))
                else: deps.append((f'@Received(fulfilledByDependencyNamed: "{lab}", ofType: {B}.self, onlyIfAvailable: true)', f"r{k}{lab}", B + "?"))
        if deps and r.random() < 0.25:
            # a child beneath the reader that reads the rename or the label again
            m, l, t = r.choice(deps)
            if m.startswith("@Received(fulfilledByDependencyNamed:") and ar.random() < 0.4:
                t_self = f"({t})" if t.startswith("any ") else t
                if "onlyIfAvailable" in m: cls(f"S{k}", [(f'@Received(fulfilledByDependencyNamed: "{l}", ofType: {t_self}.self, onlyIfAvailable: true)', f"s{k}{l}", t)])
                else: cls(f"S{k}", [(f'@Received(fulfilledByDependencyNamed: "{l}", ofType: {t_self}.self)', f"s{k}{l}", t)])
            elif "onlyIfAvailable" in m: cls(f"S{k}", [("@Received(onlyIfAvailable: true)", l, t)])
            else: cls(f"S{k}", [("@Received", l, t)])
            deps.append(("@Instantiated", f"s{k}", f"S{k}"))
        cls(f"R{k}", deps, attrs=mocked(0.1))
        readers.append(f"R{k}")
    def child(kid):
        w = r.choice(["val", "val", "val", "inst", "lazy", "sinst", "slazy"])
        lab = kid.lower()
        return {"val": ("@Instantiated", lab, kid), "inst": ("@Instantiated", lab + "Builder", f"Instantiator<{kid}>"),
                "sinst": ("@Instantiated", lab + "Builder", f"SendableInstantiator<{kid}>"), "lazy": ("@Instantiated", lab, f"LazilyInstantiated<{kid}>"),
                "slazy": ("@Instantiated", lab, f"SendableLazilyInstantiated<{kid}>")}[w]
    mids = []
    for k in range(r.randint(1, 3)):
        deps = [child(kid) for kid in r.sample(readers, r.randint(1, len(readers))) + (r.sample(mids, 1) if mids and r.random() < 0.5 else [])]
        if r.random() < 0.25:
            i = r.randrange(nx)
            deps.insert(r.randrange(len(deps) + 1), inst(i, r.choice(["val", "lazy", "slazy", "builder"] if mix else (["val", "lazy", "slazy"] if fam[i] == "value" else ["builder", "sbuilder"]))))
        cls(f"M{k}", deps, attrs=mocked(0.1))
        mids.append(f"M{k}")
    parents = []; rootdeps = []
    for k in range(r.randint(2, 4)):
        deps = []; forwarded = r.random() < 0.15
        for i, lab in enumerate(labels):
            c = r.choice(["absent", "val", "val", "lazy", "slazy", "builder", "sbuilder", "other"] if mix else (["absent", "val", "val", "lazy", "lazy", "slazy"] if fam[i] == "value" else ["absent", "builder", "builder", "sbuilder"]))
            if forwarded and r.random() < 0.6: deps.append(("@Forwarded", lab, base[i]))
            elif c == "other": deps.append(("@Instantiated", lab, "Other"))
            elif c != "absent": deps.append(inst(i, c))
        for kid in r.sample(mids, r.randint(1, len(mids))):
            deps.insert(r.randrange(len(deps) + 1), child(kid))
        cls(f"P{k}", deps, attrs=mocked(None))
        if any(m == "@Forwarded" for m, _, _ in deps):
            fw = ", ".join(t for m, _, t in deps if m == "@Forwarded")
            rootdeps.append(("@Instantiated", f"p{k}Builder", f"Instantiator<P{k}>"))
        else:
            rootdeps.append(r.choice([("@Instantiated", f"p{k}", f"P{k}"), ("@Instantiated", f"p{k}", f"P{k}"), ("@Instantiated", f"p{k}Builder", f"Instantiator<P{k}>")]))
    for i, lab in enumerate(labels):
        c = r.choice(["absent", "absent", "val", "lazy", "slazy", "builder"] if mix else (["absent", "absent", "val", "lazy", "slazy"] if fam[i] == "value" else ["absent", "absent", "builder"]))
        if c != "absent": rootdeps.insert(r.randrange(len(rootdeps) + 1), inst(i, c))
    root_mock = mocked(None)
    cls("Root", rootdeps, "(isRoot: true, generateMock: true)" if root_mock else "(isRoot: true)")
    # One graph in sixteen, from a stream of its own so that every other draw stays as it was: a second root that builds
    # one type in two forms, the second erased (`fulfilledByType:` and `erasedToConcreteExistential: true`), and
    # instantiates a builder of the type, which the type receives, half the time through a rename. Records that keyed
    # both forms as one place wrote one function for both, where the tree writes a function per form.
    fr = random.Random(seed ^ 0x54776F466F726D73)
    if fr.random() < 1 / 16:
        builder = fr.choice(["Instantiator", "SendableInstantiator"])
        first, second = fr.choice([("FormsChild", "LazilyInstantiated<AnyFormsChild>"), ("FormsChild", "AnyFormsChild"),
                                   ("LazilyInstantiated<FormsChild>", "LazilyInstantiated<AnyFormsChild>"),
                                   ("SendableLazilyInstantiated<FormsChild>", "SendableLazilyInstantiated<AnyFormsChild>")])
        if fr.random() < 0.5: cls("FormsChild", [(f'@Received(fulfilledByDependencyNamed: "formsChildBuilder", ofType: {builder}<FormsChild>.self)', "formsChildBuilderAlias", f"{builder}<FormsChild>")])
        else: cls("FormsChild", [("@Received", "formsChildBuilder", f"{builder}<FormsChild>")])
        L.append("public final class AnyFormsChild: Sendable { public init(_ child: FormsChild) { self.child = child }; let child: FormsChild }")
        formsdeps = [("@Instantiated", "formsChildBuilder", f"{builder}<FormsChild>")]
        if fr.random() < 0.5: formsdeps.append(("@Instantiated", "otherBuilder", f"{builder}<Other>"))
        formsdeps += [("@Instantiated", "formsChild", first), ('@Instantiated(fulfilledByType: "FormsChild", erasedToConcreteExistential: true)', "formsAnyChild", second)]
        cls("FormsRoot", formsdeps, "(isRoot: true)")
    # One graph in sixteen, from a stream of its own, so that every other draw stays as it was: difference 56's shape. A
    # type on a cycle of builders (`ReuseB`) is built at a second place inside the cycle, under another label, where the
    # tree declares a fresh copy of its function and node records call the function of its first place. The tree lays a
    # root out by path where the root declares a loop of builders and a type on the cycle reads a member of it (seeds 742
    # and 2590), so the root draws both most of the time, and otherwise lays out one function per type, as node records do.
    ur = random.Random(seed ^ 0x5265757365)
    if ur.random() < 1 / 16:
        erased = ur.random() < 0.5
        loop = ur.random() < 0.75
        reads = loop and ur.random() < 0.75
        first = ur.choice([("reuseB", "ReuseB"), ("reuseB", "LazilyInstantiated<ReuseB>")])
        second = ur.choice([("reuseSecondBuilder", "Instantiator<ReuseB>"), ("reuseSecondBuilder", "Instantiator<ReuseB>"),
                            ("reuseSecond", "LazilyInstantiated<ReuseB>")])
        if erased:
            L.append("public final class AnyReuseA: Sendable { public init(_ a: ReuseA) { self.a = a }; let a: ReuseA }")
            entry = ('@Instantiated(fulfilledByType: "ReuseA", erasedToConcreteExistential: true)', "anyReuseABuilder", "ErasedInstantiator<(), AnyReuseA>")
        else:
            entry = ("@Instantiated", "reuseABuilder", "Instantiator<ReuseA>")
        rootdeps2 = [entry]
        if loop:
            cls("ReuseLoop", [("@Received(onlyIfAvailable: true)", entry[1], entry[2] + "?")])
            rootdeps2.insert(ur.randrange(2), ("@Instantiated", "reuseLoopBuilder", "Instantiator<ReuseLoop>"))
        cls("ReuseA", [("@Instantiated", first[0], first[1])])
        bdeps = [("@Instantiated", "reuseCBuilder", "Instantiator<ReuseC>")]
        if reads: bdeps.insert(ur.randrange(2), ("@Received(onlyIfAvailable: true)", "reuseLoopBuilder", "Instantiator<ReuseLoop>?"))
        cls("ReuseB", bdeps)
        cdeps = [("@Instantiated", "reuseABuilder" if not erased else "reuseAAgainBuilder", "Instantiator<ReuseA>"), ("@Instantiated", second[0], second[1])]
        cls("ReuseC", cdeps)
        cls("ReuseRoot", rootdeps2, "(isRoot: true)")
    # One graph in sixteen, from a stream of its own, so that every other draw stays as it was: an alias whose label a
    # shadowing receive of another type hides. A mocked type holds `hidden` as one type and receives a type that, or a type
    # in whose tree one, receives `hidden` as another type and renames `hidden` of the first type only if available. The
    # mock takes the other type's `hidden` as a parameter, which shadows the first; records bound the alias from that
    # parameter, where the walk binds `nil` or the mock's own value: seed 206 (mocks mode) bound the mock root's value
    # where a required receive of the other type pins the label, before the records bound such a rename as the walk does.
    hr = random.Random(seed ^ 0x48696464656E)
    if hr.random() < 1 / 16:
        held = hr.choice(["@Instantiated", "@Received"])
        position = hr.choice(["promoted", "inside", "beside"])
        shadow = hr.choice([("@Received", "hidden", "HiddenOther"), ("@Received(onlyIfAvailable: true)", "hidden", "HiddenOther?")])
        alias = ('@Received(fulfilledByDependencyNamed: "hidden", ofType: HiddenLeaf.self, onlyIfAvailable: true)', "hiddenAlias", "HiddenLeaf?")
        L.append("public final class HiddenOther: Sendable { public init() {} }")
        cls("HiddenLeaf", [])
        if position == "promoted":
            cls("HiddenPromoted", [shadow, alias])
        elif position == "inside":
            cls("HiddenChild", [alias])
            cls("HiddenPromoted", [shadow, ("@Instantiated", "hiddenChild", "HiddenChild")])
        else:
            cls("HiddenChild", [alias, shadow])
            cls("HiddenPromoted", [("@Instantiated", "hiddenChild", "HiddenChild")])
        cls("HiddenScreen", [(held, "hidden", "HiddenLeaf"), ("@Received", "hiddenPromoted", "HiddenPromoted")], "(generateMock: true)")
    # One graph in sixteen, from a stream of its own, so that every other draw stays as it was: difference 69's shape. A
    # root builds `ReenterOffice`, which a twin of it built again beneath `ReenterMiddle`'s builder re-enters on two paths,
    # one through `ReenterOwner` and one through `ReenterScreen`, which forwards `reenterTag`; the twin takes another value
    # for a label the first place takes: `reenterTag`, `nil` at the root, and `reenterLogger` where `ReenterMiddle`
    # declares it again. The tree declares the root's place apart and a family of functions per path (`__safeDI_…_`), and
    # node records one function a variant, called from every path (the cycleVariantsPartitionApart guard lets the call close
    # on the place above). A second re-entry through `ReenterRelay` puts the twin two laps deep.
    er = random.Random(seed ^ 0x5265656E746572)
    if er.random() < 1 / 16:
        builder = er.choice(["Instantiator", "Instantiator", "SendableInstantiator"])
        redeclares = er.random() < 0.75
        relay = er.random() < 0.5
        owner_lazy = er.random() < 0.25
        # The other shapes the commit that brought difference 69 lays out (a member built two ways reading a value only
        # if available), as the guard review found them: the root's office lazy, a tag of the root's before or after
        # its office, a second label received only if available, the office built again beside the root by a spare
        # type, and the logger received only if available.
        root_office_lazy = er.random() < 0.25
        root_tag = er.choice([None, None, "before", "after"])
        mode = er.random() < 0.25
        spare = er.random() < 0.25
        logger_optional = er.random() < 0.2
        logger = ("@Received(onlyIfAvailable: true)", "reenterLogger", "ReenterLogger?") if logger_optional else ("@Received", "reenterLogger", "ReenterLogger")
        mode_received = [("@Received(onlyIfAvailable: true)", "reenterMode", "ReenterMode?")] if mode else []
        if mode:
            cls("ReenterMode", [])
        cls("ReenterLogger", [])
        cls("ReenterTag", [])
        office = [("@Instantiated", "reenterOwnerBuilder", f"{builder}<ReenterOwner>"), ("@Instantiated", "reenterScreenBuilder", f"{builder}<ReenterScreen>"),
                  ("@Received(onlyIfAvailable: true)", "reenterTag", "ReenterTag?"), logger] + mode_received
        cls("ReenterOffice", office)
        cls("ReenterOwner", [("@Instantiated", "reenterService", "LazilyInstantiated<ReenterService>" if owner_lazy else "ReenterService")])
        cls("ReenterScreen", [("@Forwarded", "reenterTag", "ReenterTag")] + ([("@Forwarded", "reenterMode", "ReenterMode")] if mode else []) + [("@Instantiated", "reenterService", "ReenterService")])
        cls("ReenterService", [("@Instantiated", "reenterMiddle", "ReenterMiddle"), ("@Received(onlyIfAvailable: true)", "reenterTag", "ReenterTag?"), logger] + mode_received)
        middle = ([("@Instantiated", "reenterLogger", "ReenterLogger")] if redeclares else []) + [("@Instantiated", "reenterOfficeBuilder", f"{builder}<ReenterOffice>")]
        if relay:
            middle.append(("@Instantiated", "reenterRelayBuilder", f"{builder}<ReenterRelay>"))
            cls("ReenterRelay", [("@Instantiated", "reenterLogger", "ReenterLogger"), ("@Instantiated", "reenterOfficeBuilder", f"{builder}<ReenterOffice>")])
        cls("ReenterMiddle", middle)
        root_logger = ("@Instantiated", "reenterLogger", "ReenterLogger")
        root_office = ("@Instantiated", "reenterOffice", "LazilyInstantiated<ReenterOffice>" if root_office_lazy else "ReenterOffice")
        root = [root_office, root_logger] if logger_optional else [root_logger, root_office]
        if root_tag == "before":
            root.insert(0, ("@Instantiated", "reenterTag", "ReenterTag"))
        elif root_tag == "after":
            root.append(("@Instantiated", "reenterTag", "ReenterTag"))
        if spare:
            cls("ReenterSpare", [("@Instantiated", "reenterLogger", "ReenterLogger"), ("@Instantiated", "reenterOffice", "ReenterOffice")])
            root.append(("@Instantiated", "reenterSpare", "ReenterSpare"))
        cls("ReenterRoot", root, "(isRoot: true)")
    if valid: repair({c["name"]: c for c in L if isinstance(c, dict)}, labels, base)
    return "\n".join(line for c in L for line in (render(c) if isinstance(c, dict) else [c])) + "\n"
if __name__ == "__main__":
    flags = "".join(sys.argv[2:])
    print(gen(int(sys.argv[1]), "r" in flags, "m" in flags, "a" in flags, "v" in flags), end="")
