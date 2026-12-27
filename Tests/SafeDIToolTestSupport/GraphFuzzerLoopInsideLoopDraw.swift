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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of one loop inside another in the tree of a library type, `House`,
/// where a type of the loops holds a place, `window`, that only the app can fill.
///
/// `House` may hold a second type of the loops directly, and a builder of the type that closes a loop, so that a place is
/// reached both straight from `House` and round a loop through another library. SafeDI has lost an error, or left a place
/// empty, only where `House` holds such a builder beside a type of the loops, in one order of the two.
///
/// Each loop closes through a builder: of a library type of another module (`Door1`, `Door2`), whose place `hall` a type
/// of `House`’s module (`Passage1`, `Passage2`) fills, or straight of that type. `Pane` fills `window`, and it reads the
/// `Lamp` of the nearest type above it or reads nothing. Every type's name starts with `S<seed>_`, so that the comparator
/// compiles many seeds' graphs into one batch.
///
/// By the draw, no place is left `nil`: the app fills every one. SafeDI refuses some of the graphs whose loops make the
/// `Lamp` that a `Pane` reads, or whose doors forward a `User`, and the draw’s tests list them. A probe walks from `Root` into the loops, a round further
/// each time, and names the instance on its way that holds the `Lamp` the `Pane` at the walk's end reads.
/// `expectations_areWhatOneModuleReads_inTheFloorsSeeds` holds these expectations against the same types in one module.
///
/// The axes of the shape matrix the draw draws:
/// - The shape of the loops (`Shape`), and the type at which `House` enters them, or two such types, and whether it holds a
///   builder that enters a loop too, declared before or after them.
/// - Which types hold the place, one or two, and its form: required, only if available, lazy or an erased builder.
/// - Which way each loop closes, and through which builder.
/// - Who declares the `Lamp`, how `Pane` reads it, and whether `Root` or `House` declares an older one above a type of the loops.
/// - Whether each `Door` forwards a `User`, another one at every opening, whether `Root` declares an older one, how `Pane`
///   reads it, and whether a type of the loops receives it on the way.
/// - Which module fills the place: the app, or a library between.
/// - Declaration order: every type's properties as listed or reversed.
/// - The setting `generatePlainDependencyTreeInitializers` in every library: drawn, on in half the seeds.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - `House` outside a library: the tool generates such loops in one module's tree, which the graphs of one module cover.
/// - Spellings of the label's type: the tool finds the declaration by its label.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 80 seeds (`SafeDIToolGraphFuzzerLoopInsideLoopDrawTests`), each once more in one module,
/// with its other tests about 155 s of processor time in a debug build.
enum GraphFuzzerLoopInsideLoopDraw {
	/// "LoopLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F704C6F6F70

	/// What a type of the loops holds: another type of them, or the builder that closes loop 1 or 2.
	enum Step: Equatable {
		case type(LoopType)
		case wayBack(Int)
	}

	/// The types of `House`’s module that the loops go through.
	enum LoopType: String, CaseIterable {
		case passage1 = "Passage1"
		case passage2 = "Passage2"
		case attic = "Attic"
		case room = "Room"
		case shed = "Shed"
		case yard = "Yard"

		var label: String {
			rawValue.lowercased()
		}
	}

	/// How the two loops lie in one another.
	enum Shape: CaseIterable {
		/// The inner loop leaves the outer at `Attic`, and both meet again at `Yard`.
		case meetingAtYard
		/// The same with a type more on the way.
		case meetingBehindShed
		/// Both loops go through `Room` alone.
		case sharingRoom
		/// The inner loop never leaves `Shed`.
		case innerOfItsOwn
		/// The inner loop leads back to the outer.
		case innerLeadingOut
		/// One loop, for comparison.
		case single
		/// One loop, and beside it `Shed`, which leads no further.
		case shedBesideLoop
		/// The same with a type more on the way to `Shed`.
		case shedBehindRoomBesideLoop

		/// What each type holds, in declared order.
		var steps: [(type: LoopType, steps: [Step])] {
			switch self {
			case .meetingAtYard:
				[(.passage1, [.type(.attic)]), (.attic, [.type(.yard), .wayBack(2)]), (.passage2, [.type(.attic)]), (.yard, [.wayBack(1)])]
			case .meetingBehindShed:
				[(.passage1, [.type(.attic)]), (.attic, [.type(.shed), .wayBack(2)]), (.passage2, [.type(.attic)]), (.shed, [.type(.yard)]), (.yard, [.wayBack(1)])]
			case .sharingRoom:
				[(.passage1, [.type(.room)]), (.passage2, [.type(.room)]), (.room, [.wayBack(1), .wayBack(2)])]
			case .innerOfItsOwn:
				[(.passage1, [.type(.yard)]), (.yard, [.type(.shed), .wayBack(1)]), (.shed, [.wayBack(2)]), (.passage2, [.type(.shed)])]
			case .innerLeadingOut:
				[(.passage1, [.type(.yard)]), (.yard, [.wayBack(2)]), (.passage2, [.type(.shed)]), (.shed, [.wayBack(2), .wayBack(1)])]
			case .single:
				[(.passage1, [.type(.yard)]), (.yard, [.type(.shed)]), (.shed, [.wayBack(1)])]
			case .shedBesideLoop:
				[(.passage1, [.type(.yard)]), (.yard, [.wayBack(1), .type(.shed)]), (.shed, [])]
			case .shedBehindRoomBesideLoop:
				[(.passage1, [.type(.yard)]), (.yard, [.wayBack(1), .type(.room)]), (.room, [.type(.shed)]), (.shed, [])]
			}
		}

		/// Whether `Shed` stands beside the loop, so that nothing beneath it leads back.
		var hasShedBesideLoop: Bool {
			switch self {
			case .meetingAtYard, .meetingBehindShed, .sharingRoom, .innerOfItsOwn, .innerLeadingOut, .single: false
			case .shedBesideLoop, .shedBehindRoomBesideLoop: true
			}
		}

		/// The loops that a builder closes.
		var loops: [Int] {
			[1, 2].filter { loop in steps.contains { $0.steps.contains(.wayBack(loop)) } }
		}
	}

	/// How a type holds the place.
	enum PlaceForm: CaseIterable {
		case required
		case onlyIfAvailable
		case lazy
		case erasedBuilder
	}

	/// The builder that closes a loop.
	enum WayBack: CaseIterable {
		/// Of a library type of another module, whose place the loop's `Passage` fills.
		case door
		/// Of the loop's `Passage`.
		case straight
	}

	/// A builder by which `House` enters a loop.
	struct BuilderEntry: Equatable {
		let loop: Int
		let isDeclaredFirst: Bool
	}

	/// Who declares the `Lamp`.
	enum LampOwner: Equatable {
		case nobody
		case root
		case house
		case door(Int)
		case type(LoopType)
	}

	/// Who declares an older `Lamp` above the loops.
	enum OlderLampOwner: CaseIterable {
		case root
		case house
	}

	/// How `Pane` reads the `Lamp`.
	enum LampRead: Equatable {
		case none
		case required
		case onlyIfAvailable
	}

	/// The `User` that each `Door` forwards: every opening is handed one of its own, which every `Pane` beneath it reads.
	struct User: Equatable {
		/// Whether `Root` declares an older one, so that a `Pane` above every `Door` reads one too.
		let isDeclaredByRoot: Bool
		/// Whether `Pane` requires one, or reads it only if available.
		let isRequired: Bool
		/// A type of the loops that receives it only if available too.
		let receiver: LoopType?
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let shape: Shape
		var entry: LoopType
		/// Another type of the loops that `House` holds directly.
		var secondEntry: LoopType?
		/// The loop that `House` enters by the builder that closes it too, and whether it declares the builder first.
		var builderEntry: BuilderEntry?
		/// Whether each library asks for initializers with readable labels.
		var librariesHaveReadableInitializers = false
		let placeHolders: [LoopType]
		let placeForm: PlaceForm
		let wayBack1: WayBack
		let wayBack2: WayBack
		let lampOwner: LampOwner
		/// Who above the loops declares a `Lamp` too, where a type of the loops does: every `Pane` stands beneath one then,
		/// and from the second round on beneath a nearer one.
		var olderLampOwner: OlderLampOwner?
		var lampRead: LampRead
		/// The `User` that each `Door` forwards, or `nil` where a `Door` forwards none.
		var user: User?
		let hasLibraryBetween: Bool
		let libraryBetweenFillsPlace: Bool
		var propertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What `House` holds of the loops, in declared order.
		var entries: [Step] {
			let types = ([entry] + (secondEntry.map { [$0] } ?? [])).map(Step.type)
			guard let builderEntry else { return types }
			return builderEntry.isDeclaredFirst ? [.wayBack(builderEntry.loop)] + types : types + [.wayBack(builderEntry.loop)]
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether a type of the loops, or a library type they go through, makes a `Lamp`, so that each round has its own.
		var loopsMakeLamp: Bool {
			switch lampOwner {
			case .nobody, .root, .house: false
			case .door, .type: true
			}
		}

		/// Whether each round has a `Lamp` or a `User` of its own that a `Pane` reads.
		var panesReadValueOfTheirRound: Bool {
			lampRead != .none && loopsMakeLamp || user != nil
		}

		func wayBack(_ loop: Int) -> WayBack {
			loop == 1 ? wayBack1 : wayBack2
		}
	}

	/// A third of the seeds draw a `Shed` beside the loop, and most of those hold the place in it, reach it straight from
	/// `House` too and make the `Lamp` in the loop: SafeDI has handed such a `Shed` the round before's `Lamp` in one property
	/// order alone.
	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let isShedBesideLoop = random.percentChance(33)
		let shape = random.element(of: Shape.allCases.filter { $0.hasShedBesideLoop == isShedBesideLoop })
		let types = shape.steps.map(\.type)
		let firstHolder = isShedBesideLoop && random.percentChance(75) ? .shed : random.element(of: types)
		let secondHolder = random.element(of: types)
		let wayBack1 = isShedBesideLoop && random.percentChance(50) ? .door : random.element(of: WayBack.allCases)
		let wayBack2 = random.element(of: WayBack.allCases)
		let doors = shape.loops.filter { ($0 == 1 ? wayBack1 : wayBack2) == .door }.map(LampOwner.door)
		let lampOwner = random.percentChance(isShedBesideLoop ? 10 : 35) ? .nobody : random.element(of: [.root, .house, .type(random.element(of: types))] + doors)
		// Only a `Lamp` above the loops stands above every `Pane`.
		let isLampAboveEveryPane = lampOwner == .root || lampOwner == .house
		let lampRead: LampRead = if lampOwner == .nobody || random.percentChance(30) {
			.none
		} else {
			isLampAboveEveryPane && random.percentChance(50) ? .required : .onlyIfAvailable
		}
		let hasLibraryBetween = random.percentChance(33)
		var draw = Draw(
			seed: seed,
			shape: shape,
			entry: random.element(of: isShedBesideLoop ? types.filter { $0 != .shed } : types),
			placeHolders: random.percentChance(33) && firstHolder != secondHolder ? [firstHolder, secondHolder] : [firstHolder],
			placeForm: random.element(of: PlaceForm.allCases),
			wayBack1: wayBack1,
			wayBack2: wayBack2,
			lampOwner: lampOwner,
			lampRead: lampRead,
			hasLibraryBetween: hasLibraryBetween,
			libraryBetweenFillsPlace: hasLibraryBetween && random.percentChance(50),
			propertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
		if lampOwner != .nobody, !isLampAboveEveryPane, lampRead != .none, random.percentChance(50) {
			draw.olderLampOwner = random.element(of: OlderLampOwner.allCases)
			if random.percentChance(50) {
				draw.lampRead = .required
			}
		}
		if probePaths(of: draw).isEmpty {
			// `House` enters a loop that doesn’t lead to the place.
			draw.entry = firstHolder
		}
		let secondEntry = isShedBesideLoop && random.percentChance(75) ? .shed : random.element(of: types)
		if secondEntry != draw.entry, random.percentChance(isShedBesideLoop ? 80 : 33) {
			draw.secondEntry = secondEntry
		}
		if random.percentChance(40) {
			draw.builderEntry = BuilderEntry(loop: random.element(of: shape.loops), isDeclaredFirst: random.percentChance(50))
		}
		draw.librariesHaveReadableInitializers = random.percentChance(50)
		if !doors.isEmpty, random.percentChance(50) {
			let isDeclaredByRoot = random.percentChance(50)
			draw.user = User(
				isDeclaredByRoot: isDeclaredByRoot,
				isRequired: isDeclaredByRoot && random.percentChance(50),
				receiver: random.percentChance(50) ? random.element(of: types) : nil,
			)
		}
		return draw
	}

	/// The graph of `draw` for the template's oracle, or, for `inOneModule`, of the same types in one module without
	/// library types.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, inOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "loop inside loop seed \(draw.seed)\(inOneModule ? " in one module" : "")",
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
			return GraphFuzzerDrawnType.module(name, declarations + (asksForReadableInitializers ? [GraphFuzzerDrawnType.readableInitializersConfiguration] : []), dependencies: earlier)
		}
	}

	/// The probes of `draw`'s graph: which `Lamp` each `Pane` reads that a walk from `Root` meets, a round further each
	/// time.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let steps = Dictionary(uniqueKeysWithValues: draw.shape.steps.map { ($0.type, $0.steps) })
		var probes = [GraphFuzzerTemplateDraw.ProbePath]()
		// Nearest walks first, so that each round's walks come before the next round's.
		var walks = draw.entries.map { Walk(from: draw).taking($0, draw: draw) }
		while !walks.isEmpty, probes.count < probeCount {
			let walk = walks.removeFirst()
			if draw.placeHolders.contains(walk.type) {
				probes.append(walk.probe(typePrefix: prefix, draw: draw))
			}
			guard walk.names.count < longestWalk else { continue }
			walks += steps[walk.type, default: []].map { walk.taking($0, draw: draw) }
		}
		return probes
	}

	// MARK: Private

	/// How many `Pane`s are read of each graph, and how many instances a walk goes through.
	private static let probeCount = 18
	private static let longestWalk = 16

	/// A walk from `Root` to an instance of a type of the loops.
	private struct Walk {
		/// The type of the last instance.
		var type: LoopType
		/// The instances on the way: a variable's name and the expression it holds.
		var names: [(name: String, expression: String)]
		/// The variable of the last instance that declares a `Lamp`.
		var lampHolder: String?

		/// The walk to `House`, which has met no type of the loops yet.
		init(from draw: Draw) {
			type = draw.entry
			names = [("root", "\(draw.typePrefix)Root()"), ("house", draw.hasLibraryBetween ? "root.town.house" : "root.house")]
			lampHolder = switch draw.lampOwner {
			case .root: "root"
			case .house: "house"
			case .nobody, .door, .type: draw.olderLampOwner.map { $0 == .root ? "root" : "house" }
			}
		}

		func taking(_ step: Step, draw: Draw) -> Walk {
			var walk = self
			let last = names[names.count - 1].name
			switch step {
			case let .type(type):
				walk.type = type
				walk.append(type.rawValue, "\(last).\(type.label)", isLampHolder: draw.lampOwner == .type(type))
			case let .wayBack(loop):
				let passage = loop == 1 ? LoopType.passage1 : .passage2
				walk.type = passage
				switch draw.wayBack(loop) {
				case .door:
					walk.append("Door\(loop)", "\(last).door\(loop)Builder.instantiate(\(draw.user == nil ? "" : "\(draw.typePrefix)User()"))", isLampHolder: draw.lampOwner == .door(loop))
					walk.append(passage.rawValue, "\(walk.names[walk.names.count - 1].name).hall as! \(draw.typePrefix)\(passage.rawValue)", isLampHolder: draw.lampOwner == .type(passage))
				case .straight:
					walk.append(passage.rawValue, "\(last).\(passage.label)Builder.instantiate()", isLampHolder: draw.lampOwner == .type(passage))
				}
			}
			return walk
		}

		func probe(typePrefix prefix: String, draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
			let last = names[names.count - 1].name
			let place = switch draw.placeForm {
			case .required, .onlyIfAvailable: "window"
			case .lazy: "window.instance"
			case .erasedBuilder: "windowBuilder.instantiate()"
			}
			let read: String
			let expected: String
			switch draw.lampRead {
			case .none:
				read = "\"a pane\""
				expected = "a pane"
			case .required, .onlyIfAvailable:
				// The holders on the way, the nearest first, that declare a `Lamp`.
				let holders = names.map(\.name).filter { name in
					let declaresLamp = switch draw.lampOwner {
					case .nobody: false
					case .root: name == "root"
					case .house: name == "house"
					case let .door(loop): name.hasPrefix("door\(loop)")
					case let .type(type): name.hasPrefix(type.label)
					}
					let declaresOlderLamp = switch draw.olderLampOwner {
					case nil: false
					case .root: name == "root"
					case .house: name == "house"
					}
					return declaresLamp || declaresOlderLamp
				}
				read = "{ () -> String in let read: \(prefix)Lamp? = pane.lamp; guard let lamp = read else { return \"no lamp\" }; " + holders.reversed().map { "if lamp === \($0).lamp { return \"lamp of \($0)\" }; " }.joined() + "return \"another lamp\" }()"
				expected = lampHolder.map { "lamp of \($0)" } ?? "no lamp"
			}
			let user = draw.user.map { user in
				// Every way into a `Door` hands it a `User`, so the nearest one is the last `Door`'s.
				let holders = names.map(\.name).filter { $0.hasPrefix("door") || user.isDeclaredByRoot && $0 == "root" }
				return (
					read: " + \" and \" + { () -> String in let read: \(prefix)User? = pane.user; guard let user = read else { return \"no user\" }; " + holders.reversed().map { "if user === \($0).user { return \"user of \($0)\" }; " }.joined() + "return \"another user\" }()",
					expected: " and " + (holders.last.map { "user of \($0)" } ?? "no user"),
				)
			}
			let statements = names.map { "let \($0.name) = \($0.expression); " }.joined()
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "pane of \(last)",
				expression: "{ () -> String in \(statements)return withExtendedLifetime((\(names.map(\.name).joined(separator: ", ")))) { let place: (any \(prefix)Window)? = \(last).\(place); guard let pane = place as? \(prefix)Pane else { return \"nil\" }; return \(read)\(user?.read ?? "") } }()",
				expected: expected + (user?.expected ?? ""),
			)
		}

		private mutating func append(_ type: String, _ expression: String, isLampHolder: Bool) {
			let name = "\(type.lowercased())At\(names.count)"
			names.append((name, expression))
			if isLampHolder {
				lampHolder = name
			}
		}
	}

	/// The modules of `draw` with their declarations, or, for `inOneModule`, the same without library types.
	private static func declarations(of draw: Draw, inOneModule: Bool) -> [(name: String, declarations: [String])] {
		let prefix = draw.typePrefix
		let library = inOneModule ? GraphFuzzerDrawnType.Role.plain : .library
		func type(_ name: String, _ role: GraphFuzzerDrawnType.Role = .plain, fulfilling fulfilled: String? = nil, declaresLamp: Bool = false, _ properties: [GraphFuzzerDrawnType.Property] = []) -> String {
			let properties = (declaresLamp ? [.instantiated("lamp", "\(prefix)Lamp")] : []) + properties
			return GraphFuzzerDrawnType(name: "\(prefix)\(name)", role: role, fulfilled: fulfilled.map { "\(prefix)\($0)" }, properties: draw.propertiesAreReversed ? properties.reversed() : properties).source
		}
		let doors = draw.shape.loops.filter { draw.wayBack($0) == .door }
		let place = switch draw.placeForm {
		case .required:
			GraphFuzzerDrawnType.Property.instantiated("window", "any \(prefix)Window")
		case .onlyIfAvailable:
			GraphFuzzerDrawnType.Property.instantiatedOnlyIfAvailable("window", "(any \(prefix)Window)?")
		case .lazy:
			GraphFuzzerDrawnType.Property(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Pane\")", label: "window", type: "LazilyInstantiated<any \(prefix)Window>")
		case .erasedBuilder:
			GraphFuzzerDrawnType.Property(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Pane\")", label: "windowBuilder", type: "ErasedInstantiator<(), any \(prefix)Window>")
		}
		let core = doors.map { "public protocol \(prefix)Hall\($0): AnyObject, Sendable {}\n" }
			+ [type("Lamp")]
			+ (draw.user == nil ? [] : [type("User")])
			+ doors.map { type("Door\($0)", library, declaresLamp: draw.lampOwner == .door($0), (draw.user == nil ? [] : [.forwarded("user", "\(prefix)User")]) + [.instantiated("hall", "any \(prefix)Hall\($0)")]) }
		func property(of step: Step) -> GraphFuzzerDrawnType.Property {
			switch step {
			case let .type(next):
				.instantiated(next.label, "\(prefix)\(next.rawValue)")
			case let .wayBack(loop):
				switch draw.wayBack(loop) {
				case .door: .instantiated("door\(loop)Builder", "Instantiator<\(prefix)Door\(loop)>")
				case .straight: .instantiated("passage\(loop)Builder", "Instantiator<\(prefix)Passage\(loop)>")
				}
			}
		}
		let loopTypes = draw.shape.steps.map { loopType, steps in
			let loop = switch loopType {
			case .passage1: 1
			case .passage2: 2
			case .attic, .room, .shed, .yard: 0
			}
			let properties = steps.map(property(of:))
			return type(loopType.rawValue, fulfilling: doors.contains(loop) ? "Hall\(loop)" : nil, declaresLamp: draw.lampOwner == .type(loopType), properties + (draw.placeHolders.contains(loopType) ? [place] : []) + (draw.user?.receiver == loopType ? [.receivedOnlyIfAvailable("user", "\(prefix)User?")] : []))
		}
		let home = ["public protocol \(prefix)Window: AnyObject, Sendable {}\n"] + loopTypes
			+ [type("House", library, declaresLamp: draw.lampOwner == .house || draw.olderLampOwner == .house, draw.entries.map(property(of:)))]
		let paneReadsLamp: [GraphFuzzerDrawnType.Property] = switch draw.lampRead {
		case .none: []
		case .required: [.received("lamp", "\(prefix)Lamp")]
		case .onlyIfAvailable: [.receivedOnlyIfAvailable("lamp", "\(prefix)Lamp?")]
		}
		let paneReadsUser = draw.user.map { [$0.isRequired ? GraphFuzzerDrawnType.Property.received("user", "\(prefix)User") : .receivedOnlyIfAvailable("user", "\(prefix)User?")] } ?? []
		let pane = type("Pane", fulfilling: "Window", paneReadsLamp + paneReadsUser)
		let town = draw.hasLibraryBetween ? [type("TownHall", library, [.instantiated("house", "\(prefix)House")])] + (draw.libraryBetweenFillsPlace ? [pane] : []) : []
		let app = (draw.libraryBetweenFillsPlace ? [] : [pane]) + [
			type("Root", .root, declaresLamp: draw.lampOwner == .root || draw.olderLampOwner == .root, (draw.user?.isDeclaredByRoot == true ? [.instantiated("user", "\(prefix)User")] : []) + [draw.hasLibraryBetween ? .instantiated("town", "\(prefix)TownHall") : .instantiated("house", "\(prefix)House")]),
		]
		return [("Core", core), ("Home", home), ("Town", town), ("App", app)].filter { !$0.1.isEmpty }
	}
}
