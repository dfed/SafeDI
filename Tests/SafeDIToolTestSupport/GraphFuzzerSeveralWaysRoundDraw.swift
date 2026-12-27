// Distributed under the MIT License
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

import Foundation

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type, `House`, whose tree reaches the same types by
/// several ways round, and where types of that tree hold a place, `window`, that only the app can fill.
///
/// Four families, each of which has shown SafeDI losing a value without a word (`Family`): a type that opens itself beside
/// a loop, a loop that runs both directly and through another library, one loop through two libraries’ types, `Porch` and
/// `Gate`, whose own places types of `House`’s module fill (`Pole`, `Bolt`), and a loop in which `Pole` makes the `Lamp`
/// that `Pane` reads. `House` enters the tree at one to three types. Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into
/// one batch.
///
/// By the draw no `window` is left `nil`: the app fills every one with a `Pane`, which reads nothing, or the `Lamp` of the
/// nearest type above it that makes one. A probe walks from `Root` into the tree, nearest places first, and names the
/// instance on its way that holds the `Lamp` the `Pane` at the walk's end reads.
/// `expectations_areWhatOneModuleReads_inTheFloorsSeeds` holds these expectations against the same types in one module.
///
/// The axes of the shape matrix the draw draws:
/// - The family, which types hold one another, and the form of each step: by value, lazy, a `Sendable` lazy value, a
///   builder or a `Sendable` one.
/// - Which types hold the place, and whether it is required or only if available.
/// - Which types make a `Lamp`, and how `Pane` reads it.
/// - Whether the two doors are in one library or in two that know nothing of one another.
/// - Declaration order: every type's properties are shuffled, and the draw's tests turn them round.
/// - The setting `generatePlainDependencyTreeInitializers` in every library: drawn, on in half the seeds.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A loop that no builder closes: SafeDI refuses it.
/// - A lazy or built `window`, a value forwarded round the loop, and a library between `House` and the app:
///   `GraphFuzzerLoopInsideLoopDraw` draws them.
/// - Spellings of the label's type: the tool finds the declaration by its label.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 80 seeds (`SafeDIToolGraphFuzzerSeveralWaysRoundDrawTests`), with its other tests in
/// about 500 s of processor time in a debug build.
enum GraphFuzzerSeveralWaysRoundDraw {
	/// "WaysRoun" in ASCII.
	static let randomSeedMask: UInt64 = 0x57617973526F756E

	/// The types of the drawn tree. `Porch` and `Gate` are library types of other modules.
	enum TreeType: String, CaseIterable {
		case house = "House"
		case passage = "Passage"
		case hall = "Hall"
		case room = "Room"
		case attic = "Attic"
		case porch = "Porch"
		case pole = "Pole"
		case gate = "Gate"
		case bolt = "Bolt"

		var label: String {
			rawValue.lowercased()
		}

		/// The place of a door, and the type that fills it.
		var doorPlace: (label: String, protocolName: String, filler: TreeType)? {
			switch self {
			case .porch: ("post", "Post", .pole)
			case .gate: ("latch", "Latch", .bolt)
			case .house, .passage, .hall, .room, .attic, .pole, .bolt: nil
			}
		}

		/// The place that the type fills.
		var fulfilledProtocolName: String? {
			switch self {
			case .pole: "Post"
			case .bolt: "Latch"
			case .house, .passage, .hall, .room, .attic, .porch, .gate: nil
			}
		}
	}

	/// How a type holds the next.
	enum Form: CaseIterable {
		case value
		case lazy
		case sendableLazy
		case builder
		case sendableBuilder

		var isBuilder: Bool {
			switch self {
			case .builder, .sendableBuilder: true
			case .value, .lazy, .sendableLazy: false
			}
		}

		static let builders = [Form.builder, .sendableBuilder]
	}

	/// The shapes that have shown an empty place or a lost `Lamp`.
	enum Family: CaseIterable {
		/// `Passage` opens itself, beside a loop of `Room` and `Hall` or without one.
		case openingItself
		/// `Room` and `Hall` open one another, directly and through `Porch`.
		case directlyAndThroughALibrary
		/// `Pole`, `Bolt`, `Room` and `Attic` lead to one another and to both doors.
		case twoDoors
		/// `Pole`, which fills the place of `Porch` between `Hall` and `Passage`, makes the `Lamp`.
		case lampMadeByTheFill
	}

	/// What a type holds.
	enum Member: Equatable {
		case step(TreeType, Form)
		case window
		case lamp

		var isWayBackByBuilder: Bool {
			switch self {
			case let .step(_, form): form.isBuilder
			case .window, .lamp: false
			}
		}

		var target: TreeType? {
			switch self {
			case let .step(type, _): type
			case .window, .lamp: nil
			}
		}
	}

	/// How `Pane` reads the `Lamp`.
	enum LampRead: CaseIterable {
		case none
		case required
		case onlyIfAvailable
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let family: Family
		/// What each type that `House` reaches holds, in declared order.
		let members: [TreeType: [Member]]
		let windowIsRequired: Bool
		let lampRead: LampRead
		let doorsAreInTwoLibraries: Bool
		let librariesHaveReadableInitializers: Bool
		var propertiesAreReversed = false
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The types that `House` reaches, itself first.
		var types: [TreeType] {
			TreeType.allCases.filter { members[$0] != nil }
		}
	}

	/// Draws until the tree has a place, and a builder in every loop: SafeDI refuses a loop without one.
	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		while true {
			let family = random.element(of: Family.allCases)
			var members = switch family {
			case .openingItself: openingItself(&random)
			case .directlyAndThroughALibrary: directlyAndThroughALibrary(&random)
			case .twoDoors: twoDoors(&random)
			case .lampMadeByTheFill: lampMadeByTheFill(&random)
			}
			let reached = typesReached(in: members)
			members = members.filter { reached.contains($0.key) }
			guard members.values.contains(where: { $0.contains(.window) }),
			      members.values.contains(where: { $0.contains { $0.isWayBackByBuilder } }),
			      everyLoopHasABuilder(in: members)
			else { continue }
			let lampRead: LampRead = if !members.values.contains(where: { $0.contains(.lamp) }) {
				.none
			} else if members[.house, default: []].contains(.lamp), random.percentChance(50) {
				.required
			} else {
				.onlyIfAvailable
			}
			return Draw(
				seed: seed,
				family: family,
				members: Dictionary(uniqueKeysWithValues: TreeType.allCases.compactMap { type in members[type].map { (type, shuffled($0, &random)) } }),
				windowIsRequired: random.percentChance(30),
				lampRead: lampRead,
				doorsAreInTwoLibraries: random.percentChance(50),
				librariesHaveReadableInitializers: random.percentChance(50),
				integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			)
		}
	}

	/// The graph of `draw` for the template's oracle, or, for `inOneModule`, of the same types in one module without
	/// library types.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, inOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "several ways round seed \(draw.seed)\(inOneModule ? " in one module" : "")",
			modules: inOneModule ? [GraphFuzzerDrawnType.module("App", declarations(of: draw, inOneModule: true).flatMap(\.declarations))] : modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each after those it depends on, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		var earlier = [String]()
		return declarations(of: draw, inOneModule: false).map { name, declarations in
			defer { earlier.append(name) }
			let asksForReadableInitializers = draw.librariesHaveReadableInitializers && name != "App"
			// The doors’ two libraries know nothing of one another.
			let dependencies = name == "Low" ? [] : earlier
			return GraphFuzzerDrawnType.module(name, declarations + (asksForReadableInitializers ? [GraphFuzzerDrawnType.readableInitializersConfiguration] : []), dependencies: dependencies)
		}
	}

	/// The probes of `draw`'s graph: which `Lamp` each `Pane` reads that a walk from `Root` meets, the nearest first.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		var probes = [GraphFuzzerTemplateDraw.ProbePath]()
		var walks = [Walk(from: draw)]
		var next = 0
		while next < walks.count, probes.count < probeCount {
			let walk = walks[next]
			next += 1
			if draw.members[walk.type, default: []].contains(.window) {
				probes.append(walk.probe(of: draw))
			}
			guard walk.names.count < longestWalk else { continue }
			for member in draw.members[walk.type, default: []] {
				guard case let .step(type, form) = member else { continue }
				walks.append(walk.taking(type, form, draw: draw))
			}
		}
		return probes
	}

	// MARK: Private

	/// How many `Pane`s are read of each graph, and how many instances a walk goes through.
	private static let probeCount = 24
	private static let longestWalk = 9

	/// A walk from `Root` to an instance of the tree.
	private struct Walk {
		/// The type of the last instance.
		var type = TreeType.house
		/// The instances on the way: a variable's name and the expression it holds.
		var names = [(name: String, expression: String)]()
		/// The variables of the instances that make a `Lamp`, the nearest last.
		var lampHolders = [String]()

		init(from draw: Draw) {
			names = [("root", "\(draw.typePrefix)Root()"), ("house", "root.house")]
			if draw.members[.house, default: []].contains(.lamp) {
				lampHolders = ["house"]
			}
		}

		func taking(_ next: TreeType, _ form: Form, draw: Draw) -> Walk {
			var walk = self
			walk.append(next, "\(names[names.count - 1].name)\(form.step(to: next.label))", draw: draw)
			if let place = next.doorPlace {
				// The step from a door to what fills its place, which the draw holds by value or lazily.
				let isLazy = draw.members[next, default: []].contains(.step(place.filler, .lazy))
				walk.append(place.filler, "\(walk.names[walk.names.count - 1].name).\(place.label)\(isLazy ? ".instance" : "") as! \(draw.typePrefix)\(place.filler.rawValue)", draw: draw)
			}
			return walk
		}

		func probe(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
			let prefix = draw.typePrefix
			let last = names[names.count - 1].name
			let read: String
			let expected: String
			switch draw.lampRead {
			case .none:
				read = "\"a pane\""
				expected = "a pane"
			case .required, .onlyIfAvailable:
				read = "{ () -> String in let read: \(prefix)Lamp? = pane.lamp; guard let lamp = read else { return \"no lamp\" }; " + lampHolders.reversed().map { "if lamp === \($0).lamp { return \"lamp of \($0)\" }; " }.joined() + "return \"another lamp\" }()"
				expected = lampHolders.last.map { "lamp of \($0)" } ?? "no lamp"
			}
			let statements = names.map { "let \($0.name) = \($0.expression); " }.joined()
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "pane of " + names.dropFirst().map(\.name).joined(separator: " "),
				expression: "{ () -> String in \(statements)return withExtendedLifetime((\(names.map(\.name).joined(separator: ", ")))) { let place: (any \(prefix)Window)? = \(last).window; guard let pane = place as? \(prefix)Pane else { return \"nil\" }; return \(read) } }()",
				expected: expected,
			)
		}

		private mutating func append(_ next: TreeType, _ expression: String, draw: Draw) {
			type = next
			let name = "\(next.label)At\(names.count)"
			names.append((name, expression))
			if draw.members[next, default: []].contains(.lamp) {
				lampHolders.append(name)
			}
		}
	}

	private static func openingItself(_ random: inout GraphFuzzerRandomNumberGenerator) -> [TreeType: [Member]] {
		let runsDirectly = random.percentChance(65)
		let runsThroughPorch = random.percentChance(65)
		let hasLoop = runsDirectly || runsThroughPorch
		var members: [TreeType: [Member]] = [.passage: [.step(.passage, random.element(of: Form.builders)), .window]]
		if hasLoop {
			members[.hall] = random.percentChance(80) ? [.step(.passage, form(&random))] : []
			members[.room] = [.step(.hall, form(&random))]
		}
		if runsDirectly {
			members[.hall, default: []].append(.step(.room, form(&random)))
		}
		if runsThroughPorch {
			members[.room, default: []].append(.step(.porch, form(&random)))
			members[.porch] = [.step(.pole, random.percentChance(70) ? .value : .lazy)]
			members[.pole] = [.step(.room, form(&random))] + (random.percentChance(60) ? [.step(.porch, random.element(of: Form.builders))] : [])
		}
		var entries: [Member] = random.percentChance(80) ? [.step(.passage, form(&random))] : []
		if random.percentChance(60) {
			members[.attic] = [.step(.attic, .builder)] + (random.percentChance(50) ? [.lamp] : [])
			entries.append(.step(.attic, form(&random)))
		}
		if hasLoop, random.percentChance(80) || entries.isEmpty {
			entries.append(.step(.room, form(&random)))
		}
		members[.house] = entries
		if random.percentChance(70) {
			for type in [TreeType.passage, .hall, .house] where members[type] != nil && random.percentChance(60) {
				members[type, default: []].append(.lamp)
			}
		}
		return members
	}

	private static func directlyAndThroughALibrary(_ random: inout GraphFuzzerRandomNumberGenerator) -> [TreeType: [Member]] {
		var members: [TreeType: [Member]] = [
			.passage: [.window],
			.hall: [.step(.passage, form(&random)), .step(.room, random.element(of: Form.builders))],
			.room: [.step(.hall, random.element(of: Form.builders)), .step(.porch, random.element(of: Form.builders))],
			.porch: [.step(.pole, random.percentChance(70) ? .value : .lazy)],
			.pole: [.step(.room, form(&random))],
			.house: [.step(.room, form(&random))] + (random.percentChance(50) ? [.step(.passage, form(&random))] : []),
		]
		if random.percentChance(30) {
			members[random.element(of: [.passage, .hall, .room, .house]), default: []].append(.lamp)
		}
		return members
	}

	private static func twoDoors(_ random: inout GraphFuzzerRandomNumberGenerator) -> [TreeType: [Member]] {
		var members: [TreeType: [Member]] = [
			.porch: [.step(.pole, random.percentChance(70) ? .value : .lazy)],
			.gate: [.step(.bolt, random.percentChance(70) ? .value : .lazy)],
		]
		let targets: [TreeType] = [.room, .attic, .porch, .gate]
		for type in [TreeType.pole, .bolt, .room, .attic] {
			let count = random.element(of: [1, 1, 2, 2, 3])
			members[type] = shuffled(targets.filter { $0 != type }, &random).prefix(count).map { .step($0, random.element(of: [.value, .builder, .sendableBuilder, .sendableBuilder])) }
				+ (random.percentChance(45) ? [.window] : [])
		}
		let entryCount = random.element(of: [1, 1, 2, 2, 3])
		members[.house] = shuffled([.room, .attic, .pole, .bolt, .porch, .gate], &random).prefix(entryCount).map { .step($0, random.element(of: [.value, .value, .value, .lazy, .builder, .sendableBuilder])) }
			+ (random.percentChance(25) ? [.window] : [])
		if random.percentChance(30) {
			members[random.element(of: [.pole, .bolt, .room, .attic, .house]), default: []].append(.lamp)
		}
		return members
	}

	private static func lampMadeByTheFill(_ random: inout GraphFuzzerRandomNumberGenerator) -> [TreeType: [Member]] {
		var members: [TreeType: [Member]] = [
			.house: [.step(.hall, form(&random))],
			.hall: [.step(.porch, form(&random))],
			.porch: [.step(.pole, random.percentChance(70) ? .value : .lazy)],
			.pole: [.lamp, .step(.passage, form(&random))],
			.passage: [.step(.hall, form(&random))],
		]
		let holder = random.element(of: [TreeType.hall, .pole, .passage])
		for type in [TreeType.hall, .pole, .passage] where type == holder || random.percentChance(50) {
			members[type, default: []].append(.window)
		}
		for (type, chance) in [(TreeType.passage, 30), (.hall, 15), (.house, 25)] where random.percentChance(chance) {
			members[type, default: []].append(.lamp)
		}
		return members
	}

	private static func form(_ random: inout GraphFuzzerRandomNumberGenerator) -> Form {
		random.element(of: [.value, .builder, .builder, .sendableBuilder, .sendableBuilder, .lazy, .sendableLazy])
	}

	private static func shuffled<Element>(_ elements: [Element], _ random: inout GraphFuzzerRandomNumberGenerator) -> [Element] {
		var left = Array(elements.indices)
		var shuffled = [Element]()
		while !left.isEmpty {
			let index = random.element(of: left)
			left.removeAll { $0 == index }
			shuffled.append(elements[index])
		}
		return shuffled
	}

	private static func typesReached(in members: [TreeType: [Member]]) -> Set<TreeType> {
		var reached: Set<TreeType> = [.house]
		var waiting = [TreeType.house]
		while let type = waiting.popLast() {
			for target in members[type, default: []].compactMap(\.target) where reached.insert(target).inserted {
				waiting.append(target)
			}
		}
		return reached
	}

	/// Whether no way round goes through values and lazy values alone.
	private static func everyLoopHasABuilder(in members: [TreeType: [Member]]) -> Bool {
		var left = members.mapValues { $0.filter { !$0.isWayBackByBuilder }.compactMap(\.target) }
		while !left.isEmpty {
			let ends = left.filter { $0.value.allSatisfy { left[$0] == nil } }.keys
			guard !ends.isEmpty else { return false }
			for end in ends {
				left[end] = nil
			}
		}
		return true
	}

	/// The modules of `draw` with their declarations, or, for `inOneModule`, the same without library types.
	private static func declarations(of draw: Draw, inOneModule: Bool) -> [(name: String, declarations: [String])] {
		let prefix = draw.typePrefix
		let library = inOneModule ? GraphFuzzerDrawnType.Role.plain : .library
		func type(_ name: String, _ role: GraphFuzzerDrawnType.Role = .plain, fulfilling fulfilled: String? = nil, _ properties: [GraphFuzzerDrawnType.Property] = []) -> String {
			GraphFuzzerDrawnType(name: "\(prefix)\(name)", role: role, fulfilled: fulfilled.map { "\(prefix)\($0)" }, properties: draw.propertiesAreReversed ? properties.reversed() : properties).source
		}
		func declaration(of treeType: TreeType) -> String {
			let isLibraryType = treeType == .house || treeType.doorPlace != nil
			let properties = draw.members[treeType, default: []].map { member -> GraphFuzzerDrawnType.Property in
				switch member {
				case .lamp:
					return .instantiated("lamp", "\(prefix)Lamp")
				case .window:
					return draw.windowIsRequired ? .instantiated("window", "any \(prefix)Window") : .instantiatedOnlyIfAvailable("window", "(any \(prefix)Window)?")
				case let .step(next, form):
					guard let place = treeType.doorPlace else {
						return form.property(next.label, "\(prefix)\(next.rawValue)")
					}
					return form == .lazy
						? GraphFuzzerDrawnType.Property(attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(next.rawValue)\")", label: place.label, type: "LazilyInstantiated<any \(prefix)\(place.protocolName)>")
						: .instantiated(place.label, "any \(prefix)\(place.protocolName)")
				}
			}
			return type(treeType.rawValue, isLibraryType ? library : .plain, fulfilling: treeType.fulfilledProtocolName, properties)
		}
		func door(_ treeType: TreeType) -> [String] {
			// The type that fills a door's place names its protocol where nothing reaches the door too.
			guard let place = treeType.doorPlace, draw.members[treeType] != nil || draw.members[place.filler] != nil else { return [] }
			return ["public protocol \(prefix)\(place.protocolName): AnyObject, Sendable {}\n"] + (draw.members[treeType] == nil ? [] : [declaration(of: treeType)])
		}
		let hasLamp = draw.lampRead != .none
		let core = door(.porch) + (draw.doorsAreInTwoLibraries ? [] : door(.gate))
		let low = draw.doorsAreInTwoLibraries ? door(.gate) : []
		let home = ["public protocol \(prefix)Window: AnyObject, Sendable {}\n"] + (hasLamp ? [type("Lamp")] : [])
			+ draw.types.filter { $0.doorPlace == nil }.map(declaration(of:))
		let paneReads: [GraphFuzzerDrawnType.Property] = switch draw.lampRead {
		case .none: []
		case .required: [.received("lamp", "\(prefix)Lamp")]
		case .onlyIfAvailable: [.receivedOnlyIfAvailable("lamp", "\(prefix)Lamp?")]
		}
		let app = [type("Pane", fulfilling: "Window", paneReads), type("Root", .root, [.instantiated("house", "\(prefix)House")])]
		return [("Core", core), ("Low", low), ("Home", home), ("App", app)].filter { !$0.1.isEmpty }
	}
}

extension GraphFuzzerSeveralWaysRoundDraw.Form {
	/// The property that holds `type`, labelled `label` and what the form adds to it.
	fileprivate func property(_ label: String, _ type: String) -> GraphFuzzerDrawnType.Property {
		switch self {
		case .value: .instantiated(label, type)
		case .lazy: .instantiated(label, "LazilyInstantiated<\(type)>")
		case .sendableLazy: .instantiated(label, "SendableLazilyInstantiated<\(type)>")
		case .builder: .instantiated("\(label)Builder", "Instantiator<\(type)>")
		case .sendableBuilder: .instantiated("\(label)Builder", "SendableInstantiator<\(type)>")
		}
	}

	/// What follows a holder's expression to reach `label`.
	fileprivate func step(to label: String) -> String {
		switch self {
		case .value: ".\(label)"
		case .lazy, .sendableLazy: ".\(label).instance"
		case .builder, .sendableBuilder: ".\(label)Builder.instantiate()"
		}
	}
}
