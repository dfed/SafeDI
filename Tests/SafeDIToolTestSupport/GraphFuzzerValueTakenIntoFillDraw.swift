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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a value that one library type’s call of another takes along into a
/// `@Sendable` function of the called type. SafeDI once refused these apps, since the value is declared outside that function.
///
/// `Kit`’s seam `House` opens an `Attic` and a `Cellar` through a builder each, and each has the place `light`, itself or
/// in a `Shelf` it holds. `Feature`’s `Lamp` fills that place, has the place `shade`, and opens a `Hall` that holds a `House`
/// again. The seam `Shop` builds the first `House`, itself or in a `Hall` of its own. `App` fills `shade` with `Shade`, a
/// reader of the nearest `Lock`: the attic makes one, and the hall may. A cellar’s shade reads the lock that stands at its
/// house’s call. Every type’s name starts with `S<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether each shade of three rounds holds the lock that a walk from the root last met, the rounds
/// going on through the attic, through the cellar or through each in turn.
///
/// The axes of the shape matrix the draw draws:
/// - Whether `House` opens its attic and its cellar with a plain or a `Sendable` builder each: drawn, all four. One function fills
///   the places of both, so where the kinds differ it is `@Sendable` for one of them alone. Where that is the cellar and a `Shelf` holds the
///   place, it can hand the shade no lock that the attic made, and SafeDI refuses the app in both orders (`Draw.isRefused`).
///   SafeDI once refused the same with a plain cellar too, and before that built those and left out the lock.
/// - Which builder `House` declares first, and whether `Attic` and `Hall` declare their lock and `Lamp` its place first: drawn.
/// - Whether a `Shelf` holds the place: drawn.
/// - Whether `Hall` makes a lock, and how the lamp opens the hall: drawn. A hall without a lock is opened by a plain builder, since
///   a `Sendable` one takes no lock along.
/// - Whether `Hall` holds its house or a builder of it: drawn.
/// - What `Shop` opens the loop with: drawn, the house, or a hall that it holds or opens through a `Sendable` builder. Such a hall
///   makes no lock, and a `Shelf` holds the place.
/// - Whether `Shade` requires its lock, which `Root` then makes too: drawn.
/// - Integrations: both are drawn.
/// - Trees: `Root()`.
///
/// Cells not drawn, each with its reason:
/// - A hall that a `Sendable` builder opens without a lock: SafeDI refuses it, as `SafeDIToolLibraryValueTakenIntoFillTests` reads.
/// - A hall that makes a lock after its builder of a house: SafeDI refuses it, since the builder can’t take the lock along. After a
///   house that it holds, the lock is drawn.
/// - A hall of the shop’s own that makes a lock, or without a shelf, or opened by a plain builder: SafeDI refuses it, since the
///   function that builds the shop’s hall is handed no level that holds the lock.
/// - A lock behind a wrapper: a probe compares locks, and a builder makes a new one at each call. The tests named above read which
///   wrappers are taken along.
/// - A lock that isn’t `Sendable`: the compiler refuses to capture it, also where one module declares every type.
/// - A public mock: the value is one that production code hands on.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValueTakenIntoFillDraw {
	/// "TakenIn!" in ASCII.
	static let randomSeedMask: UInt64 = 0x54616B656E496E21

	/// What `Shop` declares, which the first round of the loop starts at.
	enum Start: CaseIterable {
		case house
		case hall
		case sendableHallBuilder
	}

	/// A kind of builder.
	enum Builder: String, CaseIterable {
		case plain = "Instantiator"
		case sendable = "SendableInstantiator"
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let opensCellarFirst: Bool
		let declaresAtticsLockFirst: Bool
		let declaresPlaceFirst: Bool
		/// Whether a `Shelf` that the attic and the cellar hold has the place, rather than each of them.
		let hasShelf: Bool
		let hallMakesLock: Bool
		/// Whether `Hall` declares its lock, where it makes one, before the house whose call takes it along.
		let declaresHallsLockFirst: Bool
		let opensHallWithSendableBuilder: Bool
		let requiresLock: Bool
		/// Whether `Hall` opens its house through a builder, rather than holding it.
		let hallOpensHouseWithBuilder: Bool
		let start: Start
		/// The kind of the builder that `House` opens its attic with, and of the one for its cellar.
		let atticBuilder: Builder
		let cellarBuilder: Builder
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// Whether SafeDI refuses the graph. A plain attic beside a `Sendable` cellar is served where each of them has a place of its
		/// own. Plain ones alone hand the lock on through a plain builder of the hall, which has to come after it. Where one shelf holds
		/// the place behind a plain cellar, and the hall makes a lock and opens its house with a builder, what the libraries’ code hands on
		/// may depend on the order of their properties, so the check for wrong values doesn’t take the error back.
		var isRefused: Bool {
			switch (atticBuilder, cellarBuilder) {
			case (.sendable, .plain):
				hasShelf && hallMakesLock && hallOpensHouseWithBuilder
			case (.sendable, .sendable):
				false
			case (.plain, .sendable):
				hasShelf
			case (.plain, .plain):
				hallMakesLock && !declaresHallsLockFirst && !opensHallWithSendableBuilder
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let opensCellarFirst = random.percentChance(50)
		let hallMakesLock = random.percentChance(50)
		let declaresAtticsLockFirst = random.percentChance(50)
		let declaresPlaceFirst = random.percentChance(50)
		let hasShelf = random.percentChance(50)
		let declaresHallsLockFirst = random.percentChance(50)
		let opensHallWithSendableBuilder = hallMakesLock && random.percentChance(50)
		let requiresLock = random.percentChance(50)
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		return Draw(
			seed: seed,
			opensCellarFirst: opensCellarFirst,
			declaresAtticsLockFirst: declaresAtticsLockFirst,
			declaresPlaceFirst: declaresPlaceFirst,
			hasShelf: hasShelf,
			hallMakesLock: hallMakesLock,
			declaresHallsLockFirst: declaresHallsLockFirst,
			opensHallWithSendableBuilder: opensHallWithSendableBuilder,
			requiresLock: requiresLock,
			hallOpensHouseWithBuilder: (!hallMakesLock || declaresHallsLockFirst) && random.percentChance(50),
			start: hasShelf && !hallMakesLock ? random.element(of: Start.allCases) : .house,
			atticBuilder: random.element(of: Builder.allCases),
			cellarBuilder: random.element(of: Builder.allCases),
			integration: integration,
		)
	}

	/// The graph of `draw` for the template's oracle, all in one module, none of its types a library’s, where `isOneModule`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "value taken into a fill seed \(draw.seed)\(isOneModule ? " in one module" : "")",
			modules: modules(of: draw, isOneModule: isOneModule),
			integration: draw.integration,
			probePaths: probePaths(of: draw, isOneModule: isOneModule),
		)
	}

	/// The modules of `draw`: `Kit`, `Feature` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw, isOneModule: Bool = false) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let library = isOneModule ? "@Instantiable" : "@Instantiable(generateDependencyTree: true)"
		func declaration(of type: String, macro: String = "@Instantiable", fulfilling place: String? = nil, _ members: [Member] = []) -> String {
			let macro = place.map { "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\($0)).self])" } ?? macro
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(place.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func ordered(_ members: [Member], asDeclared: Bool) -> [Member] {
			asDeclared ? members : members.reversed()
		}
		let lock = instantiated("lock", "\(prefix)Lock")
		let light = instantiated("light", "any \(prefix)Light")
		let place = draw.hasShelf ? instantiated("shelf", "\(prefix)Shelf") : light
		let house = instantiated("house", "\(prefix)House")
		let houseOfHall = draw.hallOpensHouseWithBuilder ? instantiated("houseBuilder", "Instantiator<\(prefix)House>") : house
		let start = switch draw.start {
		case .house: house
		case .hall: instantiated("hall", "\(prefix)Hall")
		case .sendableHallBuilder: instantiated("hallBuilder", "SendableInstantiator<\(prefix)Hall>")
		}
		let kit = [
			"public protocol \(prefix)Light: Sendable {}\n",
			declaration(of: "Lock"),
			declaration(of: "Attic", ordered([lock, place], asDeclared: draw.declaresAtticsLockFirst)),
			declaration(of: "Cellar", [place]),
			declaration(of: "House", macro: library, ordered([
				instantiated("atticBuilder", "\(draw.atticBuilder.rawValue)<\(prefix)Attic>"),
				instantiated("cellarBuilder", "\(draw.cellarBuilder.rawValue)<\(prefix)Cellar>"),
			], asDeclared: !draw.opensCellarFirst)),
		] + (draw.hasShelf ? [declaration(of: "Shelf", [light])] : [])
		let feature = [
			"public protocol \(prefix)Shading: Sendable {}\n",
			declaration(of: "Lamp", fulfilling: "Light", ordered([
				instantiated("shade", "any \(prefix)Shading"),
				instantiated("hallBuilder", "\(draw.opensHallWithSendableBuilder ? "SendableInstantiator" : "Instantiator")<\(prefix)Hall>"),
			], asDeclared: draw.declaresPlaceFirst)),
			declaration(of: "Hall", draw.hallMakesLock ? ordered([lock, houseOfHall], asDeclared: draw.declaresHallsLockFirst) : [houseOfHall]),
			declaration(of: "Shop", macro: library, [start]),
		]
		let app = [
			declaration(of: "Shade", fulfilling: "Shading", [
				draw.requiresLock
					? Member(attribute: "@Received", label: "lock", type: "\(prefix)Lock")
					: Member(attribute: "@Received(onlyIfAvailable: true)", label: "lock", type: "\(prefix)Lock?"),
			]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", (draw.requiresLock ? [lock] : []) + [instantiated("shop", "\(prefix)Shop")]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return isOneModule
			? [module("App", kit + feature + app, dependencies: [])]
			: [
				module("Kit", kit, dependencies: []),
				module("Feature", feature, dependencies: ["Kit"]),
				module("App", app, dependencies: ["Feature", "Kit"]),
			]
	}

	/// The probes of `draw`'s graph: one whose rounds go on through each of the house’s types, and one through both in turn.
	static func probePaths(of draw: Draw, isOneModule: Bool = false) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let light = "\(draw.hasShelf ? "shelf." : "")light as! \(prefix)Lamp"
		let houseOfHall = draw.hallOpensHouseWithBuilder ? "houseBuilder.instantiate()" : "house"
		let firstHouse = switch draw.start {
		case .house: "house"
		case .hall: "hall.\(houseOfHall)"
		case .sendableHallBuilder: "hallBuilder.instantiate().\(houseOfHall)"
		}
		return [
			(name: "the attic", entersAttic: "true"),
			(name: "the cellar", entersAttic: "false"),
			(name: "each in turn", entersAttic: "round != 1"),
		].map { way in
			let statements = [
				"var right = 0",
				"var house = root.shop.\(firstHouse)",
				"var nearest: \(prefix)Lock? = \(draw.requiresLock ? "root.lock" : "nil")",
				"for round in 0..<3 { let attic = house.atticBuilder.instantiate(); let upper = attic.\(light); let lower = house.cellarBuilder.instantiate().\(light)",
				"if (upper.shade as! \(prefix)Shade).lock === attic.lock { right += 1 }",
				"if (lower.shade as! \(prefix)Shade).lock === nearest { right += 1 }",
				"let hall = (\(way.entersAttic) ? upper : lower).hallBuilder.instantiate()",
				draw.hallMakesLock ? "nearest = hall.lock" : "if \(way.entersAttic) { nearest = attic.lock }",
				"house = hall.\(houseOfHall) }",
				"return \"\\(right) of 6\"",
			]
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "locks of three rounds through \(way.name)",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")) }(\(prefix)Root())",
				expected: "6 of 6",
			)
		}
	}

	/// What starts the name of each of the graph's types.
	private static func typePrefix(of draw: Draw, isOneModule: Bool) -> String {
		"\(isOneModule ? "M" : "S")\(draw.seed)_"
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
