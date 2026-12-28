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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type’s loop on which some types have to build the property
/// that leads on before what they declare above it (`PropertiesBuiltFirst`), the shape of a fault where SafeDI refused an app in
/// some orders of its library’s properties only.
///
/// `Feature`’s library types `Porch` and `Gate` have a place each, which `Middle`’s `Pole` and `Bolt` fill. A `Pole` and a `Bolt`
/// build a `Room`, a `Room` opens a `Gate` through a `Sendable` builder, and its `Attic` opens a `Porch` through another. `App`’s
/// `Pane` fills the place `window` of every `Attic`, and of every `Room` where it has one. A `Sendable` builder’s function takes
/// no level, so it makes the level that leads to the next window anew, which works only where no type on that way built
/// something before. Every type’s name starts with `S<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// In some graphs the app leaves every window empty and fills `shade` instead, a place of the first type between a `Pole` and
/// its `Room`, with a `Blind` that may read the flag of the `Pole` above. Such an app builds in every property order: SafeDI may
/// not build the way first there, since the `Blind` would lose the flag.
///
/// What each probe reads: how many windows are missing on all ways of so many rounds, or how many shades are missing or hold
/// another flag than their `Pole`’s, none in every graph.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, a permutation of each type’s properties.
/// - What a `Pole` and the types between it and its `Room` build besides: drawn (`makesFlags`), a value of their own.
/// - How many types stand between a `Pole` and its `Room`: drawn (`cellars`), up to two.
/// - What holds a window: every `Attic`, and a `Room` too (`roomHoldsWindow`).
/// - Whether the app fills `shade` instead of the windows, and how its `Blind` reads the flag (`shade`).
/// - A second type of a `Pole` that leads to a `Room`, a way as long as the other one or shorter: drawn (`poleHoldsCloset`).
/// - A plain way round beside the `Sendable` ones: drawn (`poleHoldsPorch`).
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A `Room` that receives what a `Pole` builds: `Pole` can’t build it first, and SafeDI refuses the app, which
///   `SafeDIToolLibraryPropertiesBuiltFirstTests` tests.
/// - A required window: SafeDI refuses it, which `SafeDIToolLibraryLoopBehindSendableBuilderTests` tests.
/// - A pane that reads a value of the loop: `GraphFuzzerLoopThroughAnotherLibraryDraw` draws it.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerPropertyBuiltFirstDraw {
	/// "BuiltFir" in ASCII.
	static let randomSeedMask: UInt64 = 0x4275696C74466972

	/// What fills `shade` where the app leaves the windows empty.
	enum Shade: CaseIterable {
		/// There is no such place, and the app fills the windows.
		case none
		case readsNothing
		case readsFlag
		case readsFlagOnlyIfAvailable
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How many types stand between a `Pole` and its `Room`.
		let cellars: Int
		/// Whether a `Pole` and each type between it and its `Room` make a value of their own.
		let makesFlags: Bool
		/// Whether a `Pole` opens a `Porch` through a plain builder too.
		let poleHoldsPorch: Bool
		/// Whether a `Room` holds a window beside the one in its `Attic`.
		let roomHoldsWindow: Bool
		let labelsOfPole: [String]
		let labelsOfCellar: [String]
		let labelsOfBolt: [String]
		let labelsOfRoom: [String]
		let labelsOfAttic: [String]
		let shade: Shade
		/// Whether a `Pole` builds a `Closet` too, which builds a `Room`.
		let poleHoldsCloset: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether a `Pole` declares something above the property that leads to its `Room`.
		var declaresTheWayLater: Bool {
			labelsOfPole.first != "way"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let cellars = random.element(of: [0, 1, 2])
		let makesFlags = random.percentChance(50)
		let poleHoldsPorch = random.percentChance(50)
		let roomHoldsWindow = random.percentChance(50)
		func inDrawnOrder(_ labels: [String]) -> [String] {
			var remaining = labels
			return labels.map { _ in remaining.remove(at: random.integer(in: 0...(remaining.count - 1))) }
		}
		let labelsOfPole = inDrawnOrder(["way", "attic"] + (poleHoldsPorch ? ["porch"] : []) + (makesFlags ? ["flag"] : []))
		let labelsOfCellar = inDrawnOrder(["way"] + (makesFlags ? ["flag"] : []))
		let labelsOfBolt = inDrawnOrder(["way", "attic"])
		let labelsOfRoom = inDrawnOrder(["gate", "attic"] + (roomHoldsWindow ? ["window"] : []))
		let labelsOfAttic = inDrawnOrder(["porch", "window"])
		let integration = random.percentChance(50) ? MultiModuleIntegration.moduleInfo : .swiftPackagePlugin
		let shade = makesFlags && cellars > 0 ? random.element(of: Shade.allCases) : .none
		let poleHoldsCloset = random.percentChance(40)
		let positionOfCloset = random.integer(in: 0...labelsOfPole.count)
		return Draw(
			seed: seed,
			cellars: cellars,
			makesFlags: makesFlags,
			poleHoldsPorch: poleHoldsPorch,
			roomHoldsWindow: roomHoldsWindow,
			labelsOfPole: Array(labelsOfPole.prefix(positionOfCloset)) + (poleHoldsCloset ? ["closet"] : []) + labelsOfPole.dropFirst(positionOfCloset),
			labelsOfCellar: labelsOfCellar,
			labelsOfBolt: labelsOfBolt,
			labelsOfRoom: labelsOfRoom,
			labelsOfAttic: labelsOfAttic,
			shade: shade,
			poleHoldsCloset: poleHoldsCloset,
			integration: integration,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "property built first seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, `Middle` and `App`, each above those before it and in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		let window = Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")
		let room = instantiated("room", "\(prefix)Room")
		func members(_ labels: [String], way: Member? = nil, porch: String = "SendableInstantiator") -> [Member] {
			labels.compactMap { label in
				[
					"way": way ?? room,
					"attic": instantiated("attic", "\(prefix)Attic"),
					"flag": instantiated("flag", "\(prefix)Flag"),
					"closet": instantiated("closet", "\(prefix)Closet"),
					"shade": Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "shade", type: "(any \(prefix)Shade)?"),
					"porch": instantiated("porch", "\(porch)<\(prefix)Porch>"),
					"gate": instantiated("gate", "SendableInstantiator<\(prefix)Gate>"),
					"window": window,
				][label]
			}
		}
		func way(after cellar: Int) -> Member {
			cellar == draw.cellars ? room : instantiated("cellar", "\(prefix)Cellar\(cellar)")
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
			Self.declaration(of: prefix + type, macro: macro, conformances: conformances, members: members)
		}
		let library = "@Instantiable(generateDependencyTree: true)"
		let feature = [
			"import SafeDI\n",
			"public protocol \(prefix)Post: Sendable {}\n",
			"public protocol \(prefix)Latch: Sendable {}\n",
			declaration(of: "Porch", macro: library, members: [instantiated("post", "any \(prefix)Post")]),
			declaration(of: "Gate", macro: library, members: [instantiated("latch", "any \(prefix)Latch")]),
		]
		let middle = [
			"import Feature\nimport SafeDI\n",
			"public protocol \(prefix)Window: Sendable {}\n",
			"public protocol \(prefix)Shade: Sendable {}\n",
			declaration(of: "Flag"),
			declaration(of: "Pole", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Post).self])", conformances: ", \(prefix)Post", members: members(draw.labelsOfPole, way: way(after: 0), porch: "Instantiator")),
			declaration(of: "Bolt", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Latch).self])", conformances: ", \(prefix)Latch", members: members(draw.labelsOfBolt)),
			declaration(of: "Room", members: members(draw.labelsOfRoom)),
			declaration(of: "Attic", members: members(draw.labelsOfAttic)),
			declaration(of: "House", macro: library, members: [instantiated("pole", "\(prefix)Pole")]),
		] + (0..<draw.cellars).map { index in
			// The first type makes no flag of its own where it holds the shade, which reads the `Pole`’s.
			declaration(of: "Cellar\(index)", members: members(index == 0 && draw.shade != .none ? ["shade", "way"] : draw.labelsOfCellar, way: way(after: index + 1)))
		} + (draw.poleHoldsCloset ? [declaration(of: "Closet", members: [room])] : [])
		let fill = switch draw.shade {
		case .none:
			declaration(of: "Pane", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Window).self])", conformances: ", \(prefix)Window")
		case .readsNothing, .readsFlag, .readsFlagOnlyIfAvailable:
			declaration(of: "Blind", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Shade).self])", conformances: ", \(prefix)Shade", members: draw.shade == .readsNothing ? [] : [
				draw.shade == .readsFlag ? Member(attribute: "@Received", label: "flag", type: "\(prefix)Flag") : Member(attribute: "@Received(onlyIfAvailable: true)", label: "flag", type: "\(prefix)Flag?"),
			])
		}
		let app = [
			"import Middle\nimport SafeDI\n",
			fill,
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", members: [instantiated("house", "\(prefix)House")]),
		]
		return [("Feature", feature), ("Middle", middle), ("App", app)].enumerated().map { index, module in
			ModuleFixture(
				name: module.0,
				packageName: "\(module.0.lowercased())package",
				swiftFileContentByFilePath: ["\(module.0).swift": module.1.joined(separator: "\n")],
				dependencies: Array(["Feature", "Middle"].prefix(index)),
			)
		}
	}

	/// The probes of `draw`’s graph: how many windows are missing on every way of up to three rounds, or how many shades are
	/// missing or hold another flag than their `Pole`’s.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let roomOfPole = "pole." + String(repeating: "cellar.", count: draw.cellars) + "room"
		let missingAtPole = switch draw.shade {
		case .none:
			"0"
		case .readsNothing:
			"(pole.cellar.shade is \(prefix)Blind ? 0 : 1)"
		case .readsFlag, .readsFlagOnlyIfAvailable:
			"((pole.cellar.shade as? \(prefix)Blind)?.flag === pole.flag ? 0 : 1)"
		}
		let missingInPole = "\(missingAtPole) + missing(attic: pole.attic, rounds) + missing(room: \(roomOfPole), rounds)" + (draw.poleHoldsCloset ? " + missing(room: pole.closet.room, rounds)" : "") + (draw.poleHoldsPorch ? " + (rounds == 0 ? 0 : missing(pole: pole.porch.instantiate().post as! \(prefix)Pole, rounds - 1))" : "")
		let fillsWindows = draw.shade == .none
		let functions = [
			"func missing(attic: \(prefix)Attic, _ rounds: Int) -> Int { \(fillsWindows ? "(attic.window == nil ? 1 : 0) + " : "")(rounds == 0 ? 0 : missing(pole: attic.porch.instantiate().post as! \(prefix)Pole, rounds - 1)) }",
			"func missing(room: \(prefix)Room, _ rounds: Int) -> Int { \(draw.roomHoldsWindow && fillsWindows ? "(room.window == nil ? 1 : 0) + " : "")missing(attic: room.attic, rounds) + (rounds == 0 ? 0 : missing(bolt: room.gate.instantiate().latch as! \(prefix)Bolt, rounds - 1)) }",
			"func missing(bolt: \(prefix)Bolt, _ rounds: Int) -> Int { missing(attic: bolt.attic, rounds) + missing(room: bolt.room, rounds) }",
			"func missing(pole: \(prefix)Pole, _ rounds: Int) -> Int { \(missingInPole) }",
		]
		return (0...3).map { rounds in
			GraphFuzzerTemplateDraw.ProbePath(
				name: "missing within \(rounds) rounds",
				expression: "{ (root: \(prefix)Root) -> String in \(functions.joined(separator: "; ")); return \"\\(missing(pole: root.house.pole, \(rounds)))\" }(\(prefix)Root())",
				expected: "0",
			)
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformances: String, members: [Member]) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
