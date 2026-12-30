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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s loop that one of its types enters through a `Sendable`
/// builder, where the app’s way back through another library’s place ends at the type which that builder makes. The first type
/// of the loop has a place too, whose fill needs a lamp that the loop makes anew in each round. SafeDI once wrote `nil` for
/// that lamp in the `@Sendable` code of a later round, which doesn’t compile where the fill requires it.
///
/// `Kit`’s seam `Porch` has the place `post`. `Feature`’s `Room` receives a `lamp`, has the place `window` and opens `Attic`
/// through a `Sendable` builder; `Attic` opens `Hall`, which makes a `lamp`, holds the next `Room` and a `Porch`. `Pole` fills
/// `post` and leads back to `Attic` or to `Room`. The seam `House` makes the first `lamp` and builds the first `Room`. `App`’s
/// `Pane` fills `window` and reads the lamp. Every type’s name starts with `S<seed>_`, so that the comparator compiles many
/// seeds’ graphs into one batch.
///
/// What each probe reads: whether each of four rounds has a `Pane` of its own that holds the lamp made last on the way to its
/// `Room`. One probe goes round through `Hall`’s own `Room`, the other through the fill of `Porch`.
///
/// The axes of the shape matrix the draw draws:
/// - The type the fill leads back to: drawn, `Attic` in two draws of three and `Room`.
/// - Whether `Attic` opens `Hall` through a `Sendable` builder: drawn.
/// - How `Hall` holds `Porch`: drawn (`Hold`), by value, lazily and through an instantiator.
/// - How `Hall` holds the next `Room`, and `Pole` the type it leads back to: drawn, lazily and through an instantiator.
/// - Whether `Pane` requires the lamp or receives it only if available: drawn.
/// - Declaration order of every type’s properties: drawn.
/// - Integrations: both are drawn.
/// - Two parents: always. `House` and `Hall` build `Room`, and where the fill leads back to `Attic` that has two as well.
///
/// Cells not drawn, each with its reason:
/// - A plain builder from `Room` to `Attic`: no code of the loop is `@Sendable` then, and `GraphFuzzerLampMadeOnLoopDraw` draws
///   loops of plain builders whose types make a lamp anew.
/// - A `Pole` that fills the place in `App`, above the loop’s module: `GraphFuzzerFillInSendableLoopDraw` draws such fills.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLampBehindSendableDoorDraw {
	/// "LampDoor" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C616D70446F6F72

	/// How a type holds another that it builds.
	enum Hold: CaseIterable {
		case value
		case lazy
		case instantiator

		static let opened: [Hold] = [.lazy, .instantiator]
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether the fill of `Porch` leads back to `Attic`, which the `Sendable` builder makes, rather than to `Room`.
		let leadsBackToAttic: Bool
		let opensHallAsSendable: Bool
		let porch: Hold
		let nextRoom: Hold
		let wayBack: Hold
		let paneRequiresLamp: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
	}

	/// Which modules a graph of a draw has.
	enum Tree {
		/// Three modules declare the types.
		case production
		/// One module declares all of the types, none of them a library’s.
		case oneModule
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			leadsBackToAttic: random.percentChance(67),
			opensHallAsSendable: random.percentChance(50),
			porch: random.element(of: Hold.allCases),
			nextRoom: random.element(of: Hold.opened),
			wayBack: random.element(of: Hold.opened),
			paneRequiresLamp: random.percentChance(67),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, as tree: Tree = .production) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "lamp behind a Sendable door seed \(draw.seed)\(nameSuffix(of: tree))",
			modules: modules(of: draw, as: tree),
			integration: draw.integration,
			probePaths: probePaths(of: draw, as: tree),
		)
	}

	/// The modules of `draw`: `Kit`, `Feature` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw, as tree: Tree = .production) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, as: tree)
		let library = switch tree {
		case .production: "@Instantiable(generateDependencyTree: true)"
		case .oneModule: "@Instantiable"
		}
		func declaration(of type: String, macro: String = "@Instantiable", fulfilling place: String? = nil, _ members: [Member] = []) -> String {
			let members = draw.isReversed ? members.reversed() : members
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
		func held(_ label: String, _ type: String, _ hold: Hold) -> Member {
			switch hold {
			case .value: instantiated(label, "\(prefix)\(type)")
			case .lazy: instantiated(label, "LazilyInstantiated<\(prefix)\(type)>")
			case .instantiator: instantiated(label, "Instantiator<\(prefix)\(type)>")
			}
		}
		let lamp = instantiated("lamp", "\(prefix)Lamp")
		let receivedLamp = Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")
		let kit = [
			"public protocol \(prefix)Post: Sendable {}\n",
			declaration(of: "Porch", macro: library, [instantiated("post", "any \(prefix)Post")]),
		]
		let feature = [
			"public protocol \(prefix)Window: Sendable {}\n",
			declaration(of: "Lamp"),
			declaration(of: "Room", [
				instantiated("window", "any \(prefix)Window"),
				receivedLamp,
				instantiated("attic", "SendableInstantiator<\(prefix)Attic>"),
			]),
			declaration(of: "Attic", [
				receivedLamp,
				instantiated("hall", "\(draw.opensHallAsSendable ? "SendableInstantiator" : "Instantiator")<\(prefix)Hall>"),
			]),
			declaration(of: "Hall", [lamp, held("room", "Room", draw.nextRoom), held("porch", "Porch", draw.porch)]),
			declaration(of: "Pole", fulfilling: "Post", [
				receivedLamp,
				held("back", draw.leadsBackToAttic ? "Attic" : "Room", draw.wayBack),
			]),
			declaration(of: "House", macro: library, [instantiated("room", "\(prefix)Room"), lamp]),
		]
		let app = [
			declaration(of: "Pane", fulfilling: "Window", [
				draw.paneRequiresLamp
					? receivedLamp
					: Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?"),
			]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [instantiated("house", "\(prefix)House")]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return switch tree {
		case .production:
			[
				module("Kit", kit, dependencies: []),
				module("Feature", feature, dependencies: ["Kit"]),
				module("App", app, dependencies: ["Feature", "Kit"]),
			]
		case .oneModule:
			[module("App", kit + feature + app, dependencies: [])]
		}
	}

	/// The probes of `draw`'s graph: one whose rounds go on through `Hall`’s own `Room`, and one through the fill of `Porch`.
	static func probePaths(of draw: Draw, as tree: Tree = .production) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, as: tree)
		func read(_ member: String, _ hold: Hold) -> String {
			switch hold {
			case .value: member
			case .lazy: "\(member).instance"
			case .instantiator: "\(member).instantiate()"
			}
		}
		func nextRoom(of hall: String) -> String {
			"lamp = \(hall).lamp; room = \(read("\(hall).room", draw.nextRoom))"
		}
		let wayBack = read("(\(read("hall.porch", draw.porch)).post as! \(prefix)Pole).back", draw.wayBack)
		return [
			(name: "the loop’s own room", next: nextRoom(of: "hall")),
			(
				name: "the fill of the porch",
				next: draw.leadsBackToAttic
					? "let hallBeyond = \(wayBack).hall.instantiate(); \(nextRoom(of: "hallBeyond"))"
					: "lamp = hall.lamp; room = \(wayBack)",
			),
		].map { way in
			let statements = [
				"var panes = [\(prefix)Pane]()",
				"var room = root.house.room",
				"var lamp = root.house.lamp",
				"for _ in 0..<4 { if let pane = room.window as? \(prefix)Pane, pane.lamp === lamp, !panes.contains(where: { $0 === pane }) { panes.append(pane) }; let hall = room.attic.instantiate().hall.instantiate(); \(way.next) }",
				"return \"\\(panes.count) of 4\"",
			]
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "windows of four rounds through \(way.name)",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")) }(\(prefix)Root())",
				expected: "4 of 4",
			)
		}
	}

	/// What starts the name of each of the graph's types.
	private static func typePrefix(of draw: Draw, as tree: Tree) -> String {
		switch tree {
		case .production: "S\(draw.seed)_"
		case .oneModule: "M\(draw.seed)_"
		}
	}

	/// What a graph’s name says of its tree.
	private static func nameSuffix(of tree: Tree) -> String {
		switch tree {
		case .production: ""
		case .oneModule: " in one module"
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
