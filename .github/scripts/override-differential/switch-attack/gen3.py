import random, sys
# gen3.py SEED [FLAGS]: the second drawer, two-module graphs. gen2.py draws one module, so no gate run saw a seam's hole
# filled from another module, or a consumer's mock that calls another module's public mock, the shapes 2.4.6's mock
# switches change most across a module boundary. Each graph is two modules, printed as one text whose `// module: NAME`
# lines start each module's file (split-modules.py writes them apart):
#   Lib  (package shop): `FeatureSeam`, a seam (`generateDependencyTree: true`), whose tree holds a place of `HoleApi`,
#        a protocol only App fulfills (a hole), on the seam itself or on `FeaturePanel`, built by value, through an
#        instantiator or lazily; `Widget`, a `.public` mock whose initializer App cannot call, holding `WidgetPart`, a
#        place of `GadgetApi` now and then, and building itself again through `WidgetStep` now and then; shared values
#        (`Session`, `Token`) read required or only if available.
#   App  (package shop, or `other` one graph in four): `HoleImpl` and now and then `GadgetImpl` fill the holes, reading
#        a value or nothing; `AppRoot` builds the seam; mocked consumers (`AppScreen`, `AppHub`) build `Widget`, the seam
#        or both, so their mocks call `Widget`'s public mock and fill or pass up its place.
# Flags: `r` reverses every type's declaration order (as gen2.py's `r`); `m` mocks more types (the seam, the panel, the
# root), as gen2.py's mock mode; `w` widens the public mock's draws from a stream of its own (so a graph without `w`
# is unchanged): `Widget` is `.public` or a plain mock with a public initializer, its token is held by value or lazily,
# and `WidgetStep` builds it again through either instantiator, held by value or lazily; `e` adds, from a stream of its
# own, to Lib or App: `Gizmo`, a mocked type (`generateMock: true`, or `.public` in Lib) reading a value from above,
# itself or through an unmocked `GizmoPart`; `GizmoHost`, a mock that builds it erased (`fulfilledByType: "Gizmo"`, as
# `any GizmoApi`, or with `erasedToConcreteExistential: true` as `AnyGizmo`), by value or through an erased instantiator
# (taking a forwarded `label` now and then), and now and then also as itself; and `GizmoShelf`, a mock that builds the
# host, so one module's mock worlds share `Gizmo`'s row with `Gizmo`'s own mock (life-like 5's F0 failed to compile
# there: a shared builder returned the existential where `Gizmo.mock()` returns `Gizmo`). Every draw is from the
# seed's own streams, so a seed names one graph on every machine. Last, the eraser is now and then a struct whose
# initializer numbers its calls, and the existential's protocol class-bound. `c` adds, from a stream of its own, to Lib or
# App: `Screen`, a mock that builds itself again through an instantiator and holds `Leaf` (by value or through a
# builder); `LeafHost`, a mock that builds `Leaf` away from the cycle; now and then `LeafHub`, a mock that builds both;
# and now and then `ReadLeaf`, which `Screen` builds and which reads `token`, a label `Screen` declares, required or
# only if available; `Leaf` holds a numbered `LeafPart` now and then, and `LeafShelf` builds `LeafHost` now and
# then. Every leaf and screen numbers its constructions (`call`), so a merged or skipped one shifts them.
# `l` adds, from a stream of its own, the value harness's two cells no drawer drew (cells-1202): `WidgetShelf`, in Lib
# or App, a mock, an unmocked type, a `.public` mock or (in Lib) a seam, holding `Widget` through either family's lazy
# wrapper, or in Lib by value; `ShelfHost`, a mock that builds the shelf by value, through an instantiator or lazily,
# always when the shelf is unmocked, and through a `@Sendable` wrapper whenever the shelf holds `Widget` by value, so
# that value is built inside a `@Sendable` function in `Widget`'s own module.
# `s` adds, from a stream of its own, to Lib or App: `Tag`, a leaf whose configuration is its bare builder (now and then
# with a hand-written mock, now and then reading `token`), held by value or through any wrapper by `EnteredChild`;
# `EnteredParent` and `EnteredChild`, which open each other (one or both with a parameter that has a default value,
# which marks the places a mock enters left out); and `EnteredRoot`, a mock that opens both, so the child is entered
# through the parent with the root's configuration of it left out.
WRAP_PLAIN = ("Instantiator", "LazilyInstantiated")
WRAP_SENDABLE = ("SendableInstantiator", "SendableLazilyInstantiated")


def gen(seed, reverse=False, mocks=False, wide=False, erased=False, cycle_leaf=False, holder=False, public_rows=False, widget_cells=False, entered_cells=False):
    r = random.Random(seed ^ 0x47656E33)
    sendable = r.random() < 0.3  # every wrapper `Sendable`, so a place can be in the `@Sendable` family
    wrappers = WRAP_SENDABLE if sendable else WRAP_PLAIN
    mr = random.Random(seed ^ 0x6D6F636B33)
    wr = random.Random(seed ^ 0x57696465)  # `w` only
    er = random.Random(seed ^ 0x45726173)  # `e` only
    cr = random.Random(seed ^ 0x43796C65)  # `c` only
    hr = random.Random(seed ^ 0x486F6C64)  # `h` only
    pr = random.Random(seed ^ 0x50756273)  # `p` only
    lr = random.Random(seed ^ 0x4C617A79)  # `l` only
    sr = random.Random(seed ^ 0x456E7472)  # `s` only

    def mocked(chance):
        return mr.random() < (0.7 if mocks else chance)

    modules = {"Lib": ["import SafeDI"], "App": ["import SafeDI", "import Lib"]}
    drawn = []

    def form(label, type_name, choices):
        kind = r.choice(choices)
        if kind == "val": return ("@Instantiated", label, type_name)
        if kind == "inst": return ("@Instantiated", label + "Builder", f"{wrappers[0]}<{type_name}>")
        return ("@Instantiated", label, f"{wrappers[1]}<{type_name}>")

    def cls(module, name, deps, attrs="", conformances="", access="public"):
        if reverse: deps = list(reversed(deps))
        params = ", ".join(f"{l}: {t}" for _, l, t in deps)
        body = " ".join(f"self.{l} = {l};" for _, l, t in deps)
        lines = [f"@Instantiable{attrs}", f"public final class {name}: Instantiable{conformances}, @unchecked Sendable {{",
                 f"    {access + ' ' if access else ''}init({params}) {{ {body} }}"]
        lines += [f"    {m} let {l}: {t}" for m, l, t in deps]
        modules[module] += lines + ["}"]

    def gizmo(module):
        """Declares in module `Gizmo` (mocked), built erased by `GizmoHost` (mocked), which `GizmoShelf` (mocked) builds
        now and then, so the row of `Gizmo` is reached from several of the module's mock worlds."""
        reads = er.choice(["none", "session", "token", "tokenIfAvailable"])
        read = {"session": ("@Received", "session", "Session"), "token": ("@Received", "token", "Token"),
                "tokenIfAvailable": ("@Received(onlyIfAvailable: true)", "token", "Token?")}.get(reads)
        deps = []
        part = read is not None and er.random() < 0.5  # the read on an unmocked part of Gizmo's, as a view model's
        if part:
            cls(module, "GizmoPart", [read]); deps.append(("@Instantiated", "gizmoPart", "GizmoPart"))
        elif read: deps.append(read)
        public_mock = module == "Lib" and er.random() < 0.3
        forwards = er.random() < 0.25  # only a builder can hand a forwarded value
        if forwards: deps.insert(er.randrange(len(deps) + 1), ("@Forwarded", "label", "String"))
        existential = er.random() < 0.6  # `any GizmoApi` in place of the concrete `AnyGizmo`
        modules[module] += ["public protocol GizmoApi: Sendable {}"]
        cls(module, "Gizmo", deps, attrs="(generateMock: .public)" if public_mock else "(generateMock: true)", conformances=", GizmoApi", access="" if public_mock else "public")
        if not existential:
            modules[module] += ["public final class AnyGizmo: @unchecked Sendable {",
                                "    public init(_ value: Gizmo) { self.value = value }", "    public let value: Gizmo", "}"]
        kind = "builder" if forwards else er.choice(["value", "builder", "builder"])
        erased = "any GizmoApi" if existential else "AnyGizmo"
        argument = "String" if forwards else "()"
        erased_type = erased if kind == "value" else ("SendableErasedInstantiator" if sendable else "ErasedInstantiator") + f"<{argument}, {erased}>"
        attribute = '@Instantiated(fulfilledByType: "Gizmo")' if existential else '@Instantiated(fulfilledByType: "Gizmo", erasedToConcreteExistential: true)'
        host = [(attribute, "anyGizmo" if kind == "value" else "anyGizmoBuilder", erased_type)]
        drawn.extend([f"gizmoIn:{module}", "gizmoReads:" + reads, "gizmoErased:" + kind] + (["gizmoReadByPart"] if part else [])
                     + (["gizmoPublicMock"] if public_mock else []) + (["gizmoForwards"] if forwards else []) + (["gizmoExistential"] if existential else []))
        if er.random() < 0.3:  # the concrete place too, before or after the erased one
            host.insert(er.randrange(2), ("@Instantiated", "gizmoBuilder" if forwards else "gizmo", f"{wrappers[0]}<Gizmo>" if forwards else "Gizmo")); drawn.append("gizmoAlsoConcrete")
        if read and er.random() < 0.25:  # the host declares what Gizmo reads, so the row reads it from the host
            host.insert(er.randrange(len(host) + 1), ("@Instantiated", read[1], read[2].rstrip("?"))); drawn.append("gizmoHostDeclaresRead")
        cls(module, "GizmoHost", host, attrs="(generateMock: true)")
        if er.random() < 0.8:
            shelf = er.choice(["val", "inst"])
            cls(module, "GizmoShelf", [("@Instantiated", "gizmoHost", "GizmoHost") if shelf == "val" else ("@Instantiated", "gizmoHostBuilder", f"{wrappers[0]}<GizmoHost>")], attrs="(generateMock: true)")
            drawn.append("gizmoShelf:" + shelf)
        # Drawn last, so the draws above name the same graph as before: the eraser a struct whose initializer numbers
        # its calls (each erased place builds its own, so the numbers show a call one side skips or repeats), or the
        # existential class-bound, so the walk tells the instances apart by identity.
        if not existential and er.random() < 0.5:
            at = modules[module].index("public final class AnyGizmo: @unchecked Sendable {")
            modules[module][at:at + 4] = ["public enum AnyGizmoCount { nonisolated(unsafe) public static var calls = 0 }",
                                          "public struct AnyGizmo: @unchecked Sendable {",
                                          "    public init(_ value: Gizmo) { AnyGizmoCount.calls += 1; self.value = value; self.call = AnyGizmoCount.calls }",
                                          "    public let value: Gizmo", "    public let call: Int", "}"]
            drawn.append("gizmoErasingStructCounts")
        if existential and er.random() < 0.5:
            at = modules[module].index("public protocol GizmoApi: Sendable {}")
            modules[module][at] = "public protocol GizmoApi: AnyObject, Sendable {}"
            drawn.append("gizmoApiClassBound")

    def counted(module, name, deps, attrs=""):
        """A class whose initializer numbers its calls from a counter of its own, stored as `call`."""
        if reverse: deps = list(reversed(deps))
        params = ", ".join(f"{l}: {t}" for _, l, t in deps)
        body = " ".join(f"self.{l} = {l};" for _, l, t in deps)
        modules[module] += [f"public enum {name}Count {{ nonisolated(unsafe) public static var calls = 0 }}",
                            f"@Instantiable{attrs}", f"public final class {name}: Instantiable, @unchecked Sendable {{",
                            f"    public init({params}) {{ {body} {name}Count.calls += 1; call = {name}Count.calls }}",
                            "    public let call: Int"] + [f"    {m} let {l}: {t}" for m, l, t in deps] + ["}"]

    def cycle_leaf_cells(module):
        """`Screen` builds itself again through an instantiator and holds `Leaf`, which `LeafHost` builds away from the
        cycle; `ReadLeaf` reads a label `Screen` declares. Each leaf numbers its constructions."""
        self_builder = cr.choice(wrappers[:1] + (("SendableInstantiator",) if not sendable else ("Instantiator",)))
        leaf_mocked = cr.random() < 0.3
        counted(module, "Leaf", [], attrs="(generateMock: true)" if leaf_mocked else "")
        leaf_form = cr.choice(["val", "val", "inst"])
        leaf_place = ("@Instantiated", "leaf", "Leaf") if leaf_form == "val" else ("@Instantiated", "leafBuilder", f"{wrappers[0]}<Leaf>")
        screen = [("@Instantiated", "screenBuilder", f"{self_builder}<Screen>"), leaf_place]
        reads = cr.choice(["required", "ifAvailable", "none"])
        if reads != "none":
            screen.insert(cr.randrange(len(screen) + 1), ("@Instantiated", "token", "Token"))
            read = ("@Received", "token", "Token") if reads == "required" else ("@Received(onlyIfAvailable: true)", "token", "Token?")
            counted(module, "ReadLeaf", [read])
            screen.insert(cr.randrange(len(screen) + 1), ("@Instantiated", "readLeaf", "ReadLeaf"))
        counted(module, "Screen", screen, attrs="(generateMock: true)")
        counted(module, "LeafHost", [("@Instantiated", "leaf", "Leaf")] + ([("@Instantiated", "token", "Token")] if cr.random() < 0.3 else []), attrs="(generateMock: true)")
        hub = cr.random() < 0.5  # one world that builds the screen and the leaf beside it
        if hub:
            counted(module, "LeafHub", [("@Instantiated", "screen", "Screen"), ("@Instantiated", "leaf", "Leaf")], attrs="(generateMock: true)")
        # Drawn last, so the draws above keep their graph: `Leaf` holds a numbered part, so its mock configuration has a
        # field and its row can have a shared builder (a type with nothing to configure keeps a local function), and
        # `LeafShelf` builds `LeafHost`, so a second world reaches `Leaf` away from the cycle.
        if cr.random() < 0.8:
            at = modules[module].index("public final class Leaf: Instantiable, @unchecked Sendable {")
            modules[module][at + 1:at + 3] = ["    public init(leafPart: LeafPart) { self.leafPart = leafPart; LeafCount.calls += 1; call = LeafCount.calls }",
                                              "    public let call: Int", "    @Instantiated let leafPart: LeafPart"]
            counted(module, "LeafPart", [])
            drawn.append("leafHoldsPart")
        if cr.random() < 0.6:
            counted(module, "LeafShelf", [("@Instantiated", "leafHost", "LeafHost") if cr.random() < 0.5 else ("@Instantiated", "leafHostBuilder", f"{wrappers[0]}<LeafHost>")], attrs="(generateMock: true)")
            drawn.append("leafShelf")
        drawn.extend([f"cycleLeafIn:{module}", "selfBuilder:" + self_builder, "leafOnCycle:" + leaf_form, "readLeaf:" + reads]
                     + (["leafMocked"] if leaf_mocked else []) + (["leafHub"] if hub else []))

    gizmo_module = er.choice(["Lib", "App"]) if erased else None
    if cycle_leaf: cycle_leaf_cells(cr.choice(["Lib", "App"]))
    lib = modules["Lib"]
    lib += ["public protocol HoleApi: Sendable {}", "public protocol GadgetApi: Sendable {}"]
    cls("Lib", "Session", [])
    cls("Lib", "Token", [])

    # The seam's tree.
    session_read = r.choice(["required", "optional", "none", "none"])
    seam = []
    if session_read == "required": seam.append(("@Received", "session", "Session"))
    elif session_read == "optional": seam.append(("@Received(onlyIfAvailable: true)", "session", "Session?"))
    place = r.choice(["seam", "panel", "panel", "both"])
    panel = []
    if place in ("panel", "both"):
        panel.append(("@Instantiated", "holeApi", "any HoleApi"))
        if r.random() < 0.5:
            panel.append(("@Received(onlyIfAvailable: true)", "token", "Token?")); drawn.append("panelReadsToken")
        seam.append(form("featurePanel", "FeaturePanel", ["val", "val", "inst", "lazy"]))
        drawn.append("placeOnPanel:" + ("value" if seam[-1][2] == "FeaturePanel" else seam[-1][2].split("<")[0]))
    if place in ("seam", "both"):
        seam.append(("@Instantiated", "holeApi" if place == "seam" else "seamHoleApi", "any HoleApi")); drawn.append("placeOnSeam")
    if r.random() < 0.5:
        seam.insert(r.randrange(len(seam) + 1), ("@Instantiated", "token", "Token")); drawn.append("seamDeclaresToken")
    if panel: cls("Lib", "FeaturePanel", panel, attrs="(generateMock: true)" if mocked(0.2) else "")
    cls("Lib", "FeatureSeam", seam, attrs="(generateDependencyTree: true" + (", generateMock: true)" if mocked(0.3) else ")"))

    # The public mock's tree.
    part = []
    if r.random() < 0.6: part.append(("@Received(onlyIfAvailable: true)", "token", "Token?")); drawn.append("widgetPartReadsToken")
    if r.random() < 0.3: part.append(("@Received(onlyIfAvailable: true)", "session", "Session?")); drawn.append("widgetPartReadsSession")
    cls("Lib", "WidgetPart", part)
    widget = [form("widgetPart", "WidgetPart", ["val", "val", "inst", "lazy"])]
    gadget = r.random() < 0.5
    if gadget:
        widget.append(("@Instantiated", "gadget", "any GadgetApi")); drawn.append("widgetHoldsPlace")
    if r.random() < 0.4:
        token = ("@Instantiated", "token", "Token")
        if wide and wr.random() < 0.5: token = ("@Instantiated", "token", f"{wrappers[1]}<Token>"); drawn.append("widgetTokenLazy")
        widget.insert(r.randrange(len(widget) + 1), token); drawn.append("widgetDeclaresToken")
    if r.random() < 0.25:
        widget.append(("@Instantiated", "widgetStep", "WidgetStep")); drawn.append("widgetBuildsItselfAgain")
        step_wrapper = wrappers[0]
        if wide:  # only an instantiator closes the cycle; the step itself may be held lazily
            step_wrapper = wr.choice((WRAP_PLAIN[0], WRAP_SENDABLE[0])); drawn.append("stepWrapper:" + step_wrapper)
            if wr.random() < 0.4:
                widget[-1] = ("@Instantiated", "widgetStep", wr.choice((WRAP_PLAIN[1], WRAP_SENDABLE[1])) + "<WidgetStep>"); drawn.append("widgetStepLazy")
        cls("Lib", "WidgetStep", [("@Instantiated", "widgetBuilder", f"{step_wrapper}<Widget>")])
    if gizmo_module == "Lib": gizmo("Lib")
    plain_mock = wide and wr.random() < 0.5
    if plain_mock: drawn.append("widgetPlainMock")
    cls("Lib", "Widget", widget, attrs="(generateMock: true)" if plain_mock else "(generateMock: .public)", access="public" if plain_mock else "")

    # App: the fills, the root and the mocked consumers.
    other_package = r.random() < 0.25
    if other_package: drawn.append("appInOtherPackage")
    hole_reads = r.choice(["none", "none", "session", "token"])
    fill = []
    if hole_reads == "session": fill.append(("@Received(onlyIfAvailable: true)", "session", "Session?"))
    elif hole_reads == "token": fill.append(("@Received(onlyIfAvailable: true)", "token", "Token?"))
    drawn.append("holeFillReads:" + hole_reads)
    cls("App", "HoleImpl", fill, attrs="(fulfillingAdditionalTypes: [HoleApi.self])", conformances=", HoleApi")
    gadget_filled = gadget and r.random() < 0.6
    if gadget_filled:
        cls("App", "GadgetImpl", [], attrs="(fulfillingAdditionalTypes: [GadgetApi.self])", conformances=", GadgetApi"); drawn.append("gadgetFilled")
    elif gadget: drawn.append("gadgetPassedUp")
    root = [("@Instantiated", "session", "Session")] if session_read == "required" or r.random() < 0.5 else []
    root.append(form("featureSeam", "FeatureSeam", ["val", "val", "inst"]))
    cls("App", "AppRoot", root, attrs="(isRoot: true" + (", generateMock: true)" if mocked(0.3) else ")"))
    screen = []
    if r.random() < 0.6: screen.append(("@Instantiated", "session", "Session"))
    if r.random() < 0.4: screen.append(("@Instantiated", "token", "Token"))
    screen.append(form("widget", "Widget", ["val", "val", "inst"]))
    drawn.append("screenBuildsWidget:" + ("value" if screen[-1][2] == "Widget" else "instantiator"))
    if r.random() < 0.4 and (session_read != "required" or screen[0][1] == "session"):
        screen.append(form("featureSeam", "FeatureSeam", ["val", "inst"])); drawn.append("screenBuildsSeam")
    if gizmo_module == "App": gizmo("App")
    cls("App", "AppScreen", screen, attrs="(generateMock: true)")
    if r.random() < 0.3:
        cls("App", "AppHub", [("@Instantiated", "appScreen", "AppScreen"), form("widget", "Widget", ["val", "inst"])], attrs="(generateMock: true)")
        drawn.append("hubBuildsScreenAndWidget")
    if holder:
        # An unmocked type between a mock and the public mock's call, built through a wrapper of either family whatever
        # the graph's own: the call is then made inside a `@Sendable` function, or not, apart from its family (a filled
        # call inside a `@Sendable` function read its own family's builder and override, lane 7's shape).
        holder_wrapper = hr.choice(WRAP_PLAIN + WRAP_SENDABLE + ("value",))
        holds = [("@Instantiated", "widget", "Widget") if hr.random() < 0.75 else ("@Instantiated", "widgetBuilder", hr.choice(WRAP_PLAIN[:1] + WRAP_SENDABLE[:1]) + "<Widget>")]
        if hr.random() < 0.3: holds.insert(0, ("@Received(onlyIfAvailable: true)", "token", "Token?")); drawn.append("holderReadsToken")
        if hr.random() < 0.6:
            # A public mock whose only dependency is a place App fills: its call's override is a builder of the filled
            # value (`plug: { plugApi in … }`), the form whose `@Sendable` family a call inside a `@Sendable` function reads.
            modules["Lib"].append("public protocol PlugApi: Sendable {}")
            cls("Lib", "Plug", [("@Instantiated", "plugApi", "any PlugApi")], attrs="(generateMock: .public)", access="")
            cls("App", "PlugImpl", [], attrs="(fulfillingAdditionalTypes: [PlugApi.self])", conformances=", PlugApi")
            holds.insert(hr.randrange(len(holds) + 1), ("@Instantiated", "plug", "Plug")); drawn.append("holderHoldsPlug")
        holder_mocked = hr.random() < 0.2
        cls("App", "WidgetHolder", holds, attrs="(generateMock: true)" if holder_mocked else "")
        drawn.append("holderWrapper:" + holder_wrapper + (":mocked" if holder_mocked else ""))
        host = [("@Instantiated", "widgetHolder", "WidgetHolder") if holder_wrapper == "value" else
                ("@Instantiated", "widgetHolderBuilder" if "Instantiator" in holder_wrapper else "widgetHolder", f"{holder_wrapper}<WidgetHolder>")]
        if hr.random() < 0.3:
            cls("App", "Gauge", [])
            host.append(("@Instantiated", hr.choice(["plugApiSendableBuilder", "plugApiBuilder", "gadgetApiSendableBuilder"]), "Gauge")); drawn.append("hostLabelTaken:" + host[-1][1])
        cls("App", "HolderHost", host, attrs="(generateMock: true)")
        if hr.random() < 0.5:
            cls("App", "HolderSibling", [("@Instantiated", "widgetHolder", "WidgetHolder")], attrs="(generateMock: true)"); drawn.append("holderSibling")
        if hr.random() < 0.5:
            # A public mock's filled call beneath a cycle's closed-on place, an unmocked type between: `Ring` builds
            # itself again through an instantiator of either family (directly, or through `RingStep`), and holds
            # `RingInner`, which holds `Plug`. A cycle's call edge decides whether the call is inside a `@Sendable` function.
            if "holderHoldsPlug" not in drawn:
                modules["Lib"].append("public protocol PlugApi: Sendable {}")
                cls("Lib", "Plug", [("@Instantiated", "plugApi", "any PlugApi")], attrs="(generateMock: .public)", access="")
                cls("App", "PlugImpl", [], attrs="(fulfillingAdditionalTypes: [PlugApi.self])", conformances=", PlugApi")
            ring_wrapper = hr.choice((WRAP_SENDABLE[0], WRAP_SENDABLE[0], WRAP_PLAIN[0]))
            cls("App", "RingInner", [("@Instantiated", "plug", "Plug")])
            ring = [("@Instantiated", "ringInner", "RingInner")]
            if hr.random() < 0.5:
                cls("App", "RingStep", [("@Instantiated", "ringBuilder", f"{ring_wrapper}<Ring>")]); ring.append(("@Instantiated", "ringStep", "RingStep")); drawn.append("ringThroughStep")
            else:
                ring.append(("@Instantiated", "ringBuilder", f"{ring_wrapper}<Ring>"))
            hr.shuffle(ring)
            cls("App", "Ring", ring)
            cls("App", "RingHost", [("@Instantiated", "ring", "Ring")], attrs="(generateMock: true)")
            drawn.append("ringCycle:" + ring_wrapper)
    if public_rows:
        # The table's public mock rows: `Socket`, a public mock in Lib, holds a mock, another public mock and now and then
        # the seam, each by value, through an instantiator or lazily, of either family; App reaches `Socket` lazily or by
        # value inside a `@Sendable` function, from a mock and from an unmocked type, in either module.
        def held(label, type_name):
            kind = pr.choice(["val", "inst", "lazy"]); family = pr.choice([WRAP_PLAIN, WRAP_SENDABLE])
            drawn.append(f"socketHolds:{type_name}:{kind}:{family[0][:8]}")
            if kind == "val": return ("@Instantiated", label, type_name)
            if kind == "inst": return ("@Instantiated", label + "Builder", f"{family[0]}<{type_name}>")
            return ("@Instantiated", label, f"{family[1]}<{type_name}>")
        cls("Lib", "SocketPart", [("@Received(onlyIfAvailable: true)", "token", "Token?")] if pr.random() < 0.4 else [], attrs="(generateMock: true)")
        cls("Lib", "SocketPlug", [], attrs="(generateMock: .public)", access="")
        socket = [held("socketPart", "SocketPart"), held("socketPlug", "SocketPlug")]
        if pr.random() < 0.3 and session_read != "required": socket.append(held("featureSeam", "FeatureSeam"))
        pr.shuffle(socket)
        cls("Lib", "Socket", socket, attrs="(generateMock: .public)", access="")
        lib_reach = pr.choice(WRAP_PLAIN[1:] + WRAP_SENDABLE[1:] + ("sendableValue",))
        def reach(kind):
            if kind == "sendableValue": return ("@Instantiated", "socketHolderBuilder", "SendableInstantiator<SocketHolder>")
            return ("@Instantiated", "socket", f"{kind}<Socket>")
        app_reach = pr.choice(WRAP_PLAIN[1:] + WRAP_SENDABLE[1:] + ("sendableValue",))
        if app_reach == "sendableValue": cls("App", "SocketHolder", [("@Instantiated", "socket", "Socket")])
        cls("App", "SocketHost", [reach(app_reach)], attrs="(generateMock: true)" if pr.random() < 0.7 else "")
        drawn.append("socketReach:" + app_reach)
        if pr.random() < 0.5:
            cls("App", "SocketShelf", [("@Instantiated", "socketHost", "SocketHost")], attrs="(generateMock: true)"); drawn.append("socketShelf")
        if pr.random() < 0.5:
            cls("Lib", "LibSocketHost", [("@Instantiated", "socket", f"{lib_reach}<Socket>") if lib_reach != "sendableValue" else ("@Instantiated", "socketBuilder", "SendableInstantiator<Socket>")], attrs="(generateMock: true)")
            drawn.append("libSocketReach:" + lib_reach)
    if widget_cells:
        # Cells no drawer drew before (the value harness's table of 2026-12-02): a parent of every kind that builds Lib's
        # public mock `Widget` lazily, through a plain or a `Sendable` lazy wrapper, from Lib or from App; and a parent in Lib
        # that builds it by value inside a `@Sendable` function, under a mock that builds the parent through a `Sendable`
        # wrapper. App builds no seam of its own here: its production tree would call `Widget`'s initializer, which App
        # cannot call.
        module = lr.choice(["Lib", "App"])
        cell = "lazy" if module == "App" else lr.choice(["lazy", "sendableValue"])
        kind = lr.choice(["mock", "unmocked", "publicMock"] + (["seam"] if module == "Lib" else []))
        lazy = lr.choice(WRAP_PLAIN[1:] + WRAP_SENDABLE[1:])
        shelf = [("@Instantiated", "widget", f"{lazy}<Widget>" if cell == "lazy" else "Widget")]
        if lr.random() < 0.3:
            shelf.insert(lr.randrange(2), ("@Instantiated", "token", "Token")); drawn.append("shelfDeclaresToken")
        attrs = {"mock": "(generateMock: true)", "unmocked": "", "publicMock": "(generateMock: .public)",
                 "seam": "(generateDependencyTree: true" + (", generateMock: true)" if lr.random() < 0.5 else ")")}[kind]
        cls(module, "WidgetShelf", shelf, attrs=attrs, access="" if kind == "publicMock" else "public")
        drawn.extend([f"shelfIn:{module}", "shelfKind:" + kind, "shelfCell:" + cell] + (["shelfLazy:" + lazy] if cell == "lazy" else []))
        # A mock that builds the shelf: an unmocked shelf needs one to be reached, and the `@Sendable` cell needs one that
        # opens the function; any other shelf has one now and then.
        if kind == "unmocked" or cell == "sendableValue" or lr.random() < 0.5:
            wrapper = lr.choice(WRAP_SENDABLE) if cell == "sendableValue" else lr.choice(("value",) + WRAP_PLAIN + WRAP_SENDABLE)
            host = [("@Instantiated", "widgetShelf", "WidgetShelf") if wrapper == "value" else
                    ("@Instantiated", "widgetShelfBuilder" if "Instantiator" in wrapper else "widgetShelf", f"{wrapper}<WidgetShelf>")]
            cls(module, "ShelfHost", host, attrs="(generateMock: true)")
            drawn.append("shelfHost:" + wrapper)
    if entered_cells:
        # A leaf whose configuration is its bare builder (it instantiates nothing), built in a place a mock may enter left
        # out: `EnteredRoot` opens `EnteredParent` and `EnteredChild`, which open each other, so the child is entered
        # through the parent, where the root's configuration of the child is left out. #1209 handed such a leaf's override
        # on as `isLeftOut ? nil : nil` inside a `SendableInstantiator` (LPB's F1, 2026-12-02), and no drawer drew it.
        module = sr.choice(["Lib", "App"])
        wrapper = sr.choice(("value",) + WRAP_PLAIN + WRAP_SENDABLE + WRAP_SENDABLE)
        handwritten = sr.random() < 0.5
        reads = sr.choice(["none", "none", "token"])
        params = "token: Token" if reads == "token" else ""
        lines = ["@Instantiable", "public final class Tag: Instantiable, Sendable {",
                 f"    public init({params}) {{ {'self.token = token; ' if reads == 'token' else ''}serial = 0 }}",
                 "    public init(serial: Int) { " + ("self.token = Token(); " if reads == "token" else "") + "self.serial = serial }" if handwritten else "",
                 "    public let serial: Int"]
        if reads == "token": lines.append("    @Received let token: Token")
        if handwritten: lines.append("    public static func mock(" + params + ") -> Tag { Tag(serial: -1) }")
        modules[module] += [line for line in lines if line] + ["}"]
        tag = ("@Instantiated", "tag", "Tag") if wrapper == "value" else ("@Instantiated", "tagBuilder" if "Instantiator" in wrapper else "tag", f"{wrapper}<Tag>")
        mocked = sr.random() < 0.3
        # A parameter with a default value marks the places a mock enters left out (the walk evaluates the default there),
        # which is where the override is handed on guarded by `isLeftOut`.
        defaults = sr.choice(["both", "both", "child", "none"])
        for name, deps, has_default in (("EnteredParent", [("@Instantiated", "childBuilder", "Instantiator<EnteredChild>")], defaults == "both"),
                                        ("EnteredChild", [("@Instantiated", "parentBuilder", "Instantiator<EnteredParent>"), tag], defaults != "none")):
            if reverse: deps = list(reversed(deps))
            params = ", ".join(f"{l}: {t}" for _, l, t in deps) + (", step: Int = 0" if has_default else "")
            body = " ".join(f"self.{l} = {l};" for _, l, t in deps) + (" self.step = step;" if has_default else "")
            modules[module] += ["@Instantiable" + ("(generateMock: true)" if mocked else ""), f"public final class {name}: Instantiable, @unchecked Sendable {{",
                                f"    public init({params}) {{ {body} }}"] + [f"    {m} let {l}: {t}" for m, l, t in deps] + (["    let step: Int"] if has_default else []) + ["}"]
        drawn.append("enteredDefaults:" + defaults)
        root = [("@Instantiated", "parentBuilder", "Instantiator<EnteredParent>"), ("@Instantiated", "childBuilder", "Instantiator<EnteredChild>")]
        if reads == "token": root.insert(0, ("@Instantiated", "token", "Token"))
        cls(module, "EnteredRoot", root, attrs="(generateMock: true)")
        drawn.extend([f"enteredIn:{module}", "enteredTag:" + wrapper, "enteredTagReads:" + reads] + (["enteredTagHandWritten"] if handwritten else []) + (["enteredMocked"] if mocked else []))
    if sendable: drawn.append("sendableWrappers")
    text = []
    for name in ("Lib", "App"):
        package = "other" if name == "App" and other_package else "shop"
        text += [f"// module: {name} package: {package}"] + modules[name]
    return "\n".join(text) + "\n", drawn


if __name__ == "__main__":
    flags = "".join(sys.argv[2:])
    text, drawn = gen(int(sys.argv[1]), "r" in flags, "m" in flags, "w" in flags, "e" in flags, "c" in flags, "h" in flags, "p" in flags, "l" in flags, "s" in flags)
    if "d" in flags: print(" ".join(drawn))
    else: print(text, end="")
