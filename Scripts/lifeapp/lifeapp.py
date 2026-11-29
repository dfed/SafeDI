#!/usr/bin/env python3
"""lifeapp.py OUT [--scale K] [--seed S] [--main-actor]

An app-shaped module tree for measuring SafeDI on the shapes adopters build. Every name is invented and nothing comes
from an adopter's code. THE SIZES ARE CHOSEN, NOT MEASURED: round numbers picked from the patterns adopters describe
(a few large feature modules, many small ones, about 550 types in ten modules). The lead measures the private app itself.

Modules, in build order (10):
  Core      Sendable services (Network, Database, ImageCache, Session, Clock); the actor `SyncEngine`; `Logger` and
            `Keychain`, the two types whose mocks are hand-written; `Formatter`; the protocols `AnalyticsClient` (only a
            `mockOnly` fake in Core, the live one in App), `Api` (only App fulfills it) and `ScreenProtocol`.
  Shared    Three cross-module public mocks every feature calls: `Avatar` (builds an `ImageLoader`), `ShareSheet` and
            `SettingsScreen`, a screen every feature opens; and the actor `DownloadQueue`.
  Large features F0, F1, F2 (44, 40 and 36 screens in 5 layers) and small features F3 to F6 (7 screens in 2 layers).
            Each has an entry, `Home<i>` beneath it, and screens in layers: every screen is `generateMock: true`, opens
            two or three screens of the next layer (fixed seed, so most screens are shared by several parents) and
            builds its view model, whose repository receives the services. Each large
            feature has an actor `Store<i>`, and one tail: a chain of 6 detail screens beneath one last-layer screen,
            the deepest of which receives the entry's session (a received chain with a long tail).
            F0 and F1's entries are seams (`generateDependencyTree: true`); F0's is also a public mock, which F1's
            seam calls. Each seam has two holes: the last layer's first repository builds `api: any Api`, which only
            App fills, and the second layer's first view model builds `promo: any Promo<i>`, which the next module
            fills (F1 fills F0's when its seam calls F0's; App fills F1's). The other entries are plain types App's
            root builds inline.
            F0's Home holds a tab bar of three tabs that open each other in a ring through `Instantiator` (the tab
            loop). In F0 and F1, two screens of the last layer link back to Home through the `homeBuilder` they receive
            (the back links).
            Mixed in by the seed, per screen:
              forwarded  the screen forwards `id: Int` and is opened through `Instantiator` with it       33%
              sendable   the view model holds `SendableInstantiator<Worker>`, a `Sendable` worker that
                         receives the feature's actor (a third of mocks hold a Sendable builder)            33%
              lazy       the view model holds `LazilyInstantiated<Formatter>`                              30%
              default    the view model's initializer takes `pageSize: Int = 20`                           30%
              optional   the view model receives `session: Session?` only if available                     15%
              erased     a child is opened through `ErasedInstantiator<(), any ScreenProtocol>`           10%
              logging    the repository receives `Logger` and `any AnalyticsClient`                        40%
              keychain   the repository receives `Keychain`                                                10%
              avatar     the screen builds Shared's `Avatar`                                               30%
              share      the view model builds Shared's `ShareSheet`                                       15%
              settings   the screen opens Shared's `SettingsScreen`                                        10%
              preview    the file ends in `#if DEBUG` preview code of its own (most files)                 75%
  App       `LiveApi`, `LiveAnalytics`, F1's promo, and `Root` (`isRoot`, `generateMock: true`), which opens every entry.

--main-actor (or LIFEAPP_MAIN_ACTOR=1) writes the variant whose mocks are of two isolations, both spelled or provable
from the declaration alone. Every screen, view model, tab, home and entry, and `Root`, is declared `@MainActor`, as an
app's views and view models are; services, repositories, workers, actors and Shared's three public mocks stay plain.
Each repository also becomes `generateMock: true`, so about half the module's mocks are of plain types (each
repository's) and half of main-actor types (each screen's). Nothing else changes: the graph, the seed's draws and every
name are the base fixture's, and without the option the output is byte-identical to before. It needs no Apple
framework, so it compiles on Linux.

--scale K multiplies every feature's screen count (default 1). Writes OUT/<Module>/Sources/<Type>.swift (a screen's file
holds its view model, repository and worker), OUT/<Module>/dependencies.txt and OUT/modules.txt (build order), the layout
the trade and growth harnesses read, and prints the module and type counts.
"""
import os
import random
import sys

args = sys.argv[1:]
out = args.pop(0)
scale, seed = 1.0, 11
MAIN_ACTOR = bool(os.environ.get("LIFEAPP_MAIN_ACTOR"))
while args:
    if args[0] == "--main-actor":
        args.pop(0)
        MAIN_ACTOR = True
        continue
    flag, value = args.pop(0), args.pop(0)
    if flag == "--scale": scale = float(value)
    elif flag == "--seed": seed = int(value)
    else: sys.exit(f"unknown option {flag}")
random_numbers = random.Random(seed)
MIX = dict(forwarded=33, sendable=33, lazy=30, default=30, optional=15, erased=10, logging=40, keychain=10, avatar=30, share=15, settings=10, preview=75)
# (screens, layers, is a seam) per feature.
FEATURES = [(44, 5, True), (40, 5, True), (36, 5, False)] + [(7, 2, False)] * 4
if os.environ.get("LIFEAPP_NO_SEAMS"):
    FEATURES = [(screens, layers, False) for screens, layers, _ in FEATURES]
TAIL = 6


def pick(kind):
    return random_numbers.randrange(100) < MIX[kind]


def declaration(attribute, name, properties, conformances="Instantiable", defaults=(), sendable=False, kind="final class", extra="", main_actor=False):
    """A public type. `properties` are (attribute, label, type); `defaults` are (label, type, expression), taken by the
    initializer only. `main_actor` marks a type the `--main-actor` variant declares `@MainActor`."""
    if main_actor and MAIN_ACTOR:
        attribute = "@MainActor\n" + attribute
    parameters = [f"{label}: {type_}" for _, label, type_ in properties] + [f"{label}: {type_} = {value}" for label, type_, value in defaults]
    body = "".join(f"        self.{label} = {label}\n" for _, label, _ in properties) + "".join(f"        _ = {label}\n" for label, _, _ in defaults)
    stored = "".join(f"    {attribute} public let {label}: {type_}\n" for attribute, label, type_ in properties)
    conformance = conformances + (", Sendable" if sendable else "")
    return f"{attribute}\npublic {kind} {name}: {conformance} {{\n    public init({', '.join(parameters)}) {{\n{body}    }}\n\n{stored}{extra}}}\n\n"


def preview(name):
    """Preview code a file keeps for its own type in debug builds, which SafeDI reads past."""
    return f"#if DEBUG\nextension {name} {{\n    static let previewTitle = \"{name}\"\n}}\n#endif\n"


files = {}
dependencies = {}
order = []
type_count = {}


def add(module, file_name, text, imports, first_type=None):
    if first_type and pick("preview"):
        text += preview(first_type)
    type_count[module] = type_count.get(module, 0) + sum(line.startswith(("public final class ", "public actor ")) for line in text.split("\n"))
    files.setdefault(module, {})[file_name] = "".join(f"import {name}\n" for name in ["SafeDI"] + imports) + "\n" + text


# MARK: Core
order.append("Core"); dependencies["Core"] = []
for service in ["Network", "Database", "ImageCache", "Session", "Clock"]:
    add("Core", f"{service}.swift", declaration("@Instantiable", service, [], sendable=True), [], service)
add("Core", "SyncEngine.swift", declaration("@Instantiable", "SyncEngine", [("@Received", "network", "Network"), ("@Received", "database", "Database")], kind="actor"), [], "SyncEngine")
add("Core", "Logger.swift", declaration("@Instantiable", "Logger", [("@Received", "clock", "Clock")], sendable=True,
    extra="\n    public static func mock(clock: Clock) -> Logger {\n        Logger(clock: clock)\n    }\n"), [], "Logger")
add("Core", "Keychain.swift", declaration("@Instantiable", "Keychain", [("@Received", "database", "Database")], sendable=True,
    extra="\n    public static func mock(database: Database) -> Keychain {\n        Keychain(database: database)\n    }\n"), [], "Keychain")
add("Core", "Formatter.swift", declaration("@Instantiable", "Formatter", []), [], "Formatter")
add("Core", "Protocols.swift", "public protocol AnalyticsClient: AnyObject, Sendable {}\n\npublic protocol Api: AnyObject, Sendable {}\n\npublic protocol ScreenProtocol: AnyObject {}\n", [])
add("Core", "FakeAnalytics.swift", """@Instantiable(fulfillingAdditionalTypes: [(any AnalyticsClient).self], mockOnly: true)
public final class FakeAnalytics: AnalyticsClient, Instantiable {
    public init() {}

    public static func mock() -> FakeAnalytics {
        FakeAnalytics()
    }
}
""", [])

# MARK: Shared
order.append("Shared"); dependencies["Shared"] = ["Core"]
add("Shared", "ImageLoader.swift", declaration("@Instantiable", "ImageLoader", [("@Received", "network", "Network"), ("@Received", "imageCache", "ImageCache")]), ["Core"], "ImageLoader")
add("Shared", "DownloadQueue.swift", declaration("@Instantiable", "DownloadQueue", [("@Received", "network", "Network")], kind="actor"), ["Core"], "DownloadQueue")
add("Shared", "Avatar.swift", declaration("@Instantiable(generateMock: .public)", "Avatar", [("@Instantiated", "imageLoader", "ImageLoader")]), ["Core"], "Avatar")
add("Shared", "ShareSheet.swift", declaration("@Instantiable(generateMock: .public)", "ShareSheet", [("@Received", "logger", "Logger")]), ["Core"], "ShareSheet")
add("Shared", "SettingsScreen.swift", declaration("@Instantiable(generateMock: .public)", "SettingsScreen",
    [("@Received", "session", "Session"), ("@Instantiated", "avatar", "Avatar"), ("@Received", "logger", "Logger")], "Instantiable, ScreenProtocol"), ["Core"], "SettingsScreen")

# MARK: Features
for feature, (feature_screens, layers, is_seam) in enumerate(FEATURES):
    screens = max(layers, round(feature_screens * scale))
    module = f"F{feature}"
    imports = ["Core", "Shared"] + (["F0"] if feature == 1 else [])
    order.append(module); dependencies[module] = ["Core", "Shared"] + (["F0"] if feature == 1 else [])
    if is_seam:
        add(module, "Configuration.swift", "#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)\n", [])
        add(module, f"Promo{feature}.swift", f"public protocol Promo{feature}: AnyObject {{}}\n", [])
    if feature == 1:
        add(module, "Promo0Banner.swift", declaration("@Instantiable(fulfillingAdditionalTypes: [(any Promo0).self])", "Promo0Banner",
            [("@Received", "session", "Session")], "Instantiable, Promo0"), imports, "Promo0Banner")
    is_large = feature < 3
    actor = f"Store{feature}" if is_large else "SyncEngine"
    if is_large:
        add(module, f"{actor}.swift", declaration("@Instantiable", actor, [("@Received", "database", "Database")], kind="actor"), imports, actor)
    per_layer = max(1, screens // layers)
    layer_of = {index: min(index // per_layer, layers - 1) for index in range(screens)}
    by_layer = {}
    for index, layer in layer_of.items():
        by_layer.setdefault(layer, []).append(index)
    last_layer = max(by_layer)
    forwards = {index: layer_of[index] > 0 and pick("forwarded") for index in range(screens)}
    back_links = set(by_layer[last_layer][-2:]) if feature < 2 and not os.environ.get("LIFEAPP_NO_BACKLINKS") else set()
    tail_parent = by_layer[last_layer][len(by_layer[last_layer]) // 2] if is_large else None

    def screen_file(name, index, layer, children, extra_screen=(), forwarded=False):
        text = ""
        view_model = [("@Received", "id", "Int")] if forwarded else []
        view_model += [("@Received", "network", "Network"), ("@Instantiated", "repository", f"Repository{name}")]
        if pick("sendable"):
            view_model.append(("@Instantiated", "workerBuilder", f"SendableInstantiator<Worker{name}>"))
            text += declaration("@Instantiable", f"Worker{name}", [("@Received", "store", actor) if is_large else ("@Received", "syncEngine", actor), ("@Received", "database", "Database")], sendable=True)
        if pick("lazy"): view_model.append(("@Instantiated", "formatter", "LazilyInstantiated<Formatter>"))
        if pick("optional"): view_model.append(("@Received(onlyIfAvailable: true)", "session", "Session?"))
        if pick("share"): view_model.append(("@Instantiated", "shareSheet", "ShareSheet"))
        if is_seam and layer == 1 and index == by_layer[1][0]: view_model.append(("@Instantiated", "promo", f"any Promo{feature}"))
        text += declaration("@Instantiable", f"ViewModel{name}", view_model, defaults=[("pageSize", "Int", "20")] if pick("default") else [], main_actor=True)
        repository = [("@Received", "database", "Database"), ("@Received", "imageCache", "ImageCache")]
        if pick("logging"): repository += [("@Received", "logger", "Logger"), ("@Received", "analytics", "any AnalyticsClient")]
        if pick("keychain"): repository.append(("@Received", "keychain", "Keychain"))
        if is_seam and layer == last_layer and index == by_layer[last_layer][0]: repository.append(("@Instantiated", "api", "any Api"))
        text += declaration("@Instantiable(generateMock: true)" if MAIN_ACTOR else "@Instantiable", f"Repository{name}", repository)
        screen = [("@Forwarded", "id", "Int")] if forwarded else []
        screen.append(("@Instantiated", "viewModel", f"ViewModel{name}"))
        if pick("avatar"): screen.append(("@Instantiated", "avatar", "Avatar"))
        if pick("settings"): screen.append(("@Instantiated", "settingsBuilder", "Instantiator<SettingsScreen>"))
        screen += list(children)
        screen += list(extra_screen)
        text += declaration("@Instantiable(generateMock: true)", f"Screen{name}", screen, "Instantiable, ScreenProtocol", main_actor=True)
        add(module, f"Screen{name}.swift", text, imports, f"Screen{name}")

    for index in range(screens):
        layer = layer_of[index]
        next_layer = by_layer.get(layer + 1, [])
        opened = sorted(random_numbers.sample(next_layer, min(len(next_layer), random_numbers.choice([2, 3])))) if next_layer else []
        children = []
        for child in opened:
            if not forwards[child] and pick("erased"):
                children.append((f'@Instantiated(fulfilledByType: "Screen{feature}_{child}")', f"screen{child}Builder", "ErasedInstantiator<(), any ScreenProtocol>"))
            else:
                children.append(("@Instantiated", f"screen{child}Builder", f"Instantiator<Screen{feature}_{child}>"))
        extra = []
        if index in back_links: extra.append(("@Received", "homeBuilder", f"Instantiator<Home{feature}>"))
        if index == tail_parent: extra.append(("@Instantiated", "detail0Builder", f"Instantiator<Screen{feature}_Detail0>"))
        screen_file(f"{feature}_{index}", index, layer, children, extra, forwards[index])
    if tail_parent is not None:
        for depth in range(TAIL):
            following = [("@Instantiated", f"detail{depth + 1}Builder", f"Instantiator<Screen{feature}_Detail{depth + 1}>")] if depth + 1 < TAIL else [("@Received", "session", "Session")]
            screen_file(f"{feature}_Detail{depth}", None, last_layer + 1 + depth, following)
    home = [("@Received", "session", "Session")]
    if feature == 0 and not os.environ.get("LIFEAPP_NO_TABS"):
        for tab in range(3):
            add(module, f"Tab0_{tab}.swift", declaration("@Instantiable(generateMock: true)", f"Tab0_{tab}",
                [("@Received", "session", "Session"), ("@Instantiated", "nextTabBuilder", f"Instantiator<Tab0_{(tab + 1) % 3}>")], main_actor=True), imports, f"Tab0_{tab}")
        home.append(("@Instantiated", "firstTab", "Tab0_0"))
    home += [("@Instantiated", f"screen{index}Builder", f"Instantiator<Screen{feature}_{index}>") for index in by_layer[0]]
    add(module, f"Home{feature}.swift", declaration("@Instantiable(generateMock: true)", f"Home{feature}", home, main_actor=True), imports, f"Home{feature}")
    entry = [("@Received", "network", "Network"), ("@Received", "database", "Database"), ("@Received", "logger", "Logger"),
             ("@Received", "analytics", "any AnalyticsClient"), ("@Received", "imageCache", "ImageCache"), ("@Received", "keychain", "Keychain"),
             ("@Instantiated", "session", "Session"), ("@Instantiated", "homeBuilder", f"Instantiator<Home{feature}>")]
    entry.append(("@Instantiated", "store", actor) if is_large else ("@Received", "syncEngine", "SyncEngine"))
    if feature == 1: entry.append(("@Instantiated", "entry0Builder", "Instantiator<Entry0>"))
    attribute = {0: "@Instantiable(generateDependencyTree: true, generateMock: .public)", 1: "@Instantiable(generateDependencyTree: true, generateMock: true)"}.get(feature, "@Instantiable(generateMock: true)")
    add(module, f"Entry{feature}.swift", declaration(attribute, f"Entry{feature}", entry, main_actor=True), imports, f"Entry{feature}")

# MARK: App
features = len(FEATURES)
order.append("App"); dependencies["App"] = ["Core", "Shared"] + [f"F{feature}" for feature in range(features)]
app_imports = ["Core", "Shared"] + [f"F{feature}" for feature in range(features)]
add("App", "LiveAnalytics.swift", declaration("@Instantiable(fulfillingAdditionalTypes: [(any AnalyticsClient).self])", "LiveAnalytics", [], "Instantiable, AnalyticsClient", sendable=True), app_imports, "LiveAnalytics")
add("App", "LiveApi.swift", declaration("@Instantiable(fulfillingAdditionalTypes: [(any Api).self])", "LiveApi", [("@Received", "network", "Network")], "Instantiable, Api", sendable=True), app_imports, "LiveApi")
add("App", "Promo1Banner.swift", declaration("@Instantiable(fulfillingAdditionalTypes: [(any Promo1).self])", "Promo1Banner", [("@Received", "clock", "Clock")], "Instantiable, Promo1"), app_imports, "Promo1Banner")
root = [("@Instantiated", service[0].lower() + service[1:], service) for service in ["Network", "Database", "ImageCache", "Clock", "Keychain", "SyncEngine"]]
root += [("@Instantiated", "logger", "Logger"), ("@Instantiated", "analytics", "any AnalyticsClient")]
root += [("@Instantiated", f"entry{feature}Builder", f"Instantiator<Entry{feature}>") for feature in range(features)]
add("App", "Root.swift", declaration("@Instantiable(isRoot: true, generateMock: true)", "Root", root, main_actor=True), app_imports, "Root")

for module in order:
    os.makedirs(f"{out}/{module}/Sources", exist_ok=True)
    for file_name, text in sorted(files[module].items()):
        with open(f"{out}/{module}/Sources/{file_name}", "w") as handle:
            handle.write(text)
    with open(f"{out}/{module}/dependencies.txt", "w") as handle:
        handle.write("\n".join(dependencies[module]) + "\n")
with open(f"{out}/modules.txt", "w") as handle:
    handle.write("\n".join(order) + "\n")
print(f"{out}: {len(order)} modules, {sum(type_count.values())} types ({', '.join(f'{m} {type_count[m]}' for m in order)}), {sum(len(files[m]) for m in order)} files", file=sys.stderr)
