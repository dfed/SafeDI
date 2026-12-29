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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library whose loop comes back through two places of another library’s,
/// both opened inside a `@Sendable` function. What the function builds reads plain levels of the loop’s types that nothing on the
/// way there binds. SafeDI once looked only whether some `Sendable` level of the loop leads to those types, and refused these apps.
///
/// `Kit`’s seams `Gate` and `Porch` have the places `rest` and `way`. `Feature`’s `Bolt` fills `rest` and opens a `Room`, which
/// opens an `Attic`. `Attic` opens `Porch` through a `Sendable` builder, whose place `Pole` fills. `Pole` opens `Gate`, a `Room`
/// and maybe an `Attic` of its own. The seam `House` builds the first `Bolt`. `Attic`, and maybe `Bolt`, has the place `window`,
/// which `App` fills with `Pane`, a reader of `Root`’s `Lamp`. Every type’s name starts with `S<seed>_`, so that the comparator
/// compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether each window of three rounds is filled and holds `Root`’s lamp, for a bolt, its attic, and the
/// attics that the pole behind it leads to.
///
/// The axes of the shape matrix the draw draws:
/// - The order in which `Bolt`, `Attic` and `Pole` declare their properties: drawn for each.
/// - Whether `Bolt` has a window too, and whether windows are built only if available: drawn.
/// - Whether `Pole` holds an `Attic` beside its `Room`: drawn.
/// - How `House` holds its `Bolt`, `Room` its `Attic`, and `Pole` its `Room`: drawn, by value and through an instantiator.
/// - Whether `Porch`’s place is lazy, and whether `Pole` opens `Gate` through a `Sendable` builder or lazily: drawn.
/// - Integrations: both are drawn.
/// - Trees: `Root()`.
///
/// Cells not drawn, each with its reason:
/// - A `Bolt` with a window, a `Room` that opens its `Attic` through an instantiator and a `Pole` that holds an `Attic`: where the
///   window is optional, SafeDI refuses these in either order of `Bolt`’s properties (`outcomes_areRejected…` tests both). Where
///   it’s required, SafeDI refuses most that declare the window before the room, and builds those that declare the room first,
///   which are drawn.
/// - A plain builder for `Porch`: the loop then has no `@Sendable` function on that way, and any level reaches it.
/// - A value that a round makes: `GraphFuzzerLoopValueMadeLateDraw` and `GraphFuzzerLampMadeOnLoopDraw` draw those.
/// - Mocks: `GraphFuzzerLoopOfTwoDoorsDraw` draws them for a loop with two ways back.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLoopThroughTwoPlacesDraw {
	/// "BoltPole" in ASCII.
	static let randomSeedMask: UInt64 = 0x426F6C74506F6C65

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let requiresWindow: Bool
		let boltHasWindow: Bool
		let declaresBoltsWindowFirst: Bool
		let declaresAtticsWindowFirst: Bool
		let declaresGateFirst: Bool
		let poleHoldsAttic: Bool
		let opensRoomWithBuilder: Bool
		let opensAtticWithBuilder: Bool
		let opensBoltWithBuilder: Bool
		let opensGateLazily: Bool
		let hasLazyPlace: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let boltHasWindow = random.percentChance(50)
		let declaresBoltsWindowFirst = random.percentChance(50)
		let opensAtticWithBuilder = random.percentChance(50)
		let requiresWindow = random.percentChance(50)
		return Draw(
			seed: seed,
			requiresWindow: requiresWindow,
			boltHasWindow: boltHasWindow,
			declaresBoltsWindowFirst: declaresBoltsWindowFirst,
			declaresAtticsWindowFirst: random.percentChance(50),
			declaresGateFirst: random.percentChance(50),
			poleHoldsAttic: !(boltHasWindow && (declaresBoltsWindowFirst || !requiresWindow) && opensAtticWithBuilder) && random.percentChance(50),
			opensRoomWithBuilder: random.percentChance(50),
			opensAtticWithBuilder: opensAtticWithBuilder,
			opensBoltWithBuilder: random.percentChance(50),
			opensGateLazily: random.percentChance(50),
			hasLazyPlace: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "loop through two places seed \(draw.seed)\(isOneModule ? " in one module" : "")",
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
		/// A property of the type itself, or the plain builder of it.
		func opened(_ label: String, _ type: String, withBuilder: Bool) -> Member {
			withBuilder ? instantiated("\(label)Builder", "Instantiator<\(prefix)\(type)>") : instantiated(label, "\(prefix)\(type)")
		}
		let window = draw.requiresWindow
			? instantiated("window", "any \(prefix)Windowing")
			: Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Windowing)?")
		let lamp = instantiated("lamp", "\(prefix)Lamp")
		let kit = [
			"public protocol \(prefix)Resting: AnyObject, Sendable {}\n",
			"public protocol \(prefix)Leading: AnyObject, Sendable {}\n",
			declaration(of: "Lamp"),
			declaration(of: "Gate", macro: library, [instantiated("rest", "any \(prefix)Resting")]),
			declaration(of: "Porch", macro: library, [instantiated("way", draw.hasLazyPlace ? "LazilyInstantiated<any \(prefix)Leading>" : "any \(prefix)Leading")]),
		]
		let feature = [
			"public protocol \(prefix)Windowing: AnyObject, Sendable {}\n",
			declaration(of: "Bolt", fulfilling: "Resting", ordered((draw.boltHasWindow ? [window] : []) + [instantiated("room", "\(prefix)Room")], asDeclared: draw.declaresBoltsWindowFirst)),
			declaration(of: "Pole", fulfilling: "Leading", ordered(
				[instantiated("gate", "\(draw.opensGateLazily ? "SendableLazilyInstantiated" : "SendableInstantiator")<\(prefix)Gate>"), opened("room", "Room", withBuilder: draw.opensRoomWithBuilder)]
					+ (draw.poleHoldsAttic ? [instantiated("attic", "\(prefix)Attic")] : []),
				asDeclared: draw.declaresGateFirst,
			)),
			declaration(of: "Room", [opened("attic", "Attic", withBuilder: draw.opensAtticWithBuilder)]),
			declaration(of: "Attic", ordered([window, instantiated("porch", "SendableInstantiator<\(prefix)Porch>")], asDeclared: draw.declaresAtticsWindowFirst)),
			declaration(of: "House", macro: library, [opened("bolt", "Bolt", withBuilder: draw.opensBoltWithBuilder)]),
		]
		let app = [
			declaration(of: "Pane", fulfilling: "Windowing", [Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [lamp, instantiated("house", "\(prefix)House")]),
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

	/// The probes of `draw`'s graph: one whose rounds go on through the attic of each bolt’s room, and one through the attic that
	/// the pole behind it leads to.
	static func probePaths(of draw: Draw, isOneModule: Bool = false) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let atticOfRoom = draw.opensAtticWithBuilder ? "atticBuilder.instantiate()" : "attic"
		let roomOfPole = draw.opensRoomWithBuilder ? "roomBuilder.instantiate()" : "room"
		func pole(behind attic: String) -> String {
			"\(attic).porch.instantiate().way\(draw.hasLazyPlace ? ".instance" : "") as! \(prefix)Pole"
		}
		let windows = (draw.boltHasWindow ? ["bolt.window"] : []) + ["attic.window", "atticOfPole.window"] + (draw.poleHoldsAttic ? ["pole.attic.window"] : [])
		return [
			(name: "the attic of each room", attic: "attic"),
			(name: "the attic of each pole", attic: "atticOfPole"),
		].map { way in
			let statements = [
				"var right = 0",
				"var bolt = root.house.\(draw.opensBoltWithBuilder ? "boltBuilder.instantiate()" : "bolt")",
				"for _ in 0..<3 { let attic = bolt.room.\(atticOfRoom)",
				"let pole = \(pole(behind: "attic"))",
				"let atticOfPole = pole.\(roomOfPole).\(atticOfRoom)",
				"let windows: [(any \(prefix)Windowing)?] = [\(windows.joined(separator: ", "))]",
				"right += windows.filter { ($0 as? \(prefix)Pane)?.lamp === root.lamp }.count",
				"let next = \(pole(behind: way.attic))",
				"bolt = next.gate\(draw.opensGateLazily ? ".instance" : ".instantiate()").rest as! \(prefix)Bolt }",
				"return \"\\(right) of \(3 * windows.count)\"",
			]
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "windows of three rounds through \(way.name)",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")) }(\(prefix)Root())",
				expected: "\(3 * windows.count) of \(3 * windows.count)",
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
