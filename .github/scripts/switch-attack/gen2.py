import random, sys
def gen(seed, reverse=False, mocks=False, autoclosure=False):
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
        if reverse and order: deps = list(reversed(deps))
        params = ", ".join([f"{l}: {t}" for _, l, t in deps] + (["pollInterval: @autoclosure @escaping @Sendable () -> Int = 3"] if polls else []))
        body = " ".join([f"self.{l} = {l};" for _, l, t in deps] + (["self.pollInterval = pollInterval();"] if polls else []))
        L.append(f"@Instantiable{attrs} public final class {name}: Instantiable{conf} {{")
        L.append(f"    public init({params}) {{ {body} }}")
        for m, l, t in deps: L.append(f"    {m} let {l}: {t}")
        if polls: L.append("    let pollInterval: Int")
        L.append("}")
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
    def inst(i, form):
        B = base[i]; lab = labels[i]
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
    return "\n".join(L) + "\n"
if __name__ == "__main__":
    flags = "".join(sys.argv[2:])
    print(gen(int(sys.argv[1]), "r" in flags, "m" in flags, "a" in flags), end="")
