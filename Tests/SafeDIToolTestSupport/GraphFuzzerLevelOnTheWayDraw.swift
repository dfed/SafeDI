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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s loop in which types on the way open the loop again by
/// ways of their own. Where a `@Sendable` function on the loop makes a level anew, it can be handed the plain level of a type
/// on the way, and whether a later `Room` gets its window depends on whether that level leads to one.
///
/// `Porches` declares the seams `Gate` and `Stair`, whose places `post` and `rail` stand open. `Houses` declares the loop:
/// the seam `House` opens `Room`, whose place `window` the app fills. `Room` opens `Stair`, which `Ladder` fills. `Ladder`
/// opens `Room`, and `Attic`, which opens `Gate`. `Pole` fills that one, and opens `Attic` and `Room` again, and drawn a
/// `Cellar`, which opens `Stair` again. Drawn beside the `Attic`, `Ladder` opens a `Hall`, a level of its own that leads to
/// `Gate` or nowhere. `App` declares `Pane`, which fills the window, and `Root`. Every type’s name starts with `L<seed>_`, so
/// that the comparator compiles many seeds’ graphs into one batch.
///
/// What the probe reads: whether each `Room` has its window, on every way of up to three rounds that starts at the house’s
/// first `Room` (`Way`), and whether that window holds the root’s `lamp`, where `Pane` receives it.
///
/// The axes of the shape matrix the draw draws:
/// - What `Hall` is: drawn (`Hall`), none, one that leads back into the loop or one that leads nowhere.
/// - Whether `Pole` opens a `Cellar`: drawn.
/// - The builder of each step (`Builder`): each drawn alone, and a `Sendable` one half as often, but for the step to `Attic`,
///   which is the `@Sendable` function that makes a level anew. The steps to `Stair` from
///   `Room` and to `Gate` are never lazy: SafeDI refuses a loop of lazy steps alone, and each loop has one of them.
/// - What `Pane` reads: drawn, nothing, or the root’s `lamp`, required or only if available.
/// - Declaration order and integration: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A place that isn’t optional: `GraphFuzzerLoopValueMadeLateDraw` draws required windows of a loop.
/// - A value made on the loop: `GraphFuzzerLaterRoundValueDraw` draws those.
/// - One module: it has no level that a library’s file has to describe.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLevelOnTheWayDraw {
	/// "LevelWay" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6576656C576179

	/// What `Ladder` opens beside the `Attic`.
	enum Hall: CaseIterable, Equatable {
		case none
		case leadsToGate
		case leadsNowhere
	}

	/// How a type holds the next one of the loop.
	enum Builder: CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator
		case lazy
	}

	/// What the app’s `Pane` reads.
	enum Read: CaseIterable, Equatable {
		case nothing
		case lamp
		case lampOnlyIfAvailable
	}

	/// A step of the loop, by the type that holds the builder and the type it builds.
	enum Step: CaseIterable, Hashable {
		case houseToRoom
		case roomToStair
		case ladderToRoom
		case ladderToAttic
		case ladderToHall
		case atticToGate
		case hallToGate
		case poleToAttic
		case poleToRoom
		case poleToCellar
		case cellarToStair
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let hall: Hall
		let hasCellar: Bool
		let builders: [Step: Builder]
		let read: Read
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		func builder(of step: Step) -> Builder {
			builders[step] ?? .instantiator
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		var builders = [Step: Builder]()
		for step in Step.allCases {
			builders[step] = switch step {
			case .roomToStair, .atticToGate, .hallToGate:
				random.element(of: [.instantiator, .instantiator, .sendableInstantiator])
			case .ladderToAttic:
				random.element(of: [.instantiator, .sendableInstantiator, .sendableInstantiator, .lazy])
			case .houseToRoom, .ladderToRoom, .ladderToHall, .poleToAttic, .poleToRoom, .poleToCellar, .cellarToStair:
				random.element(of: [.instantiator, .instantiator, .sendableInstantiator, .lazy, .lazy])
			}
		}
		return Draw(
			seed: seed,
			hall: random.element(of: Hall.allCases),
			hasCellar: random.percentChance(70),
			builders: builders,
			read: random.element(of: Read.allCases),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "level on the way seed \(draw.seed)",
			modules: modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = "L\(draw.seed)_"
		let library = "@Instantiable(generateDependencyTree: true)"
		func opened(_ step: Step, _ label: String, _ type: String) -> Member {
			let wrapper = switch draw.builder(of: step) {
			case .instantiator: "Instantiator"
			case .sendableInstantiator: "SendableInstantiator"
			case .lazy: "LazilyInstantiated"
			}
			return Member(attribute: "@Instantiated", label: label, type: "\(wrapper)<\(prefix)\(type)>")
		}
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func fulfilling(_ existential: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(existential)).self])"
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformance: String? = nil, _ members: [Member] = []) -> String {
			let ordered = draw.isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(conformance.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(ordered.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(ordered.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(ordered.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func existential(_ name: String) -> String {
			"public protocol \(prefix)\(name): AnyObject, Sendable {}\n"
		}
		let hall: [Member] = switch draw.hall {
		case .none: []
		case .leadsToGate, .leadsNowhere: [opened(.ladderToHall, "hall", "Hall")]
		}
		var houses = [
			existential("Window"),
			declaration(of: "Room", [Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?"), opened(.roomToStair, "stair", "Stair")]),
			declaration(of: "Attic", [opened(.atticToGate, "gate", "Gate")]),
			declaration(of: "Pole", macro: fulfilling("Post"), conformance: "Post", [opened(.poleToAttic, "attic", "Attic")] + (draw.hasCellar ? [opened(.poleToCellar, "cellar", "Cellar")] : []) + [opened(.poleToRoom, "room", "Room")]),
			declaration(of: "Ladder", macro: fulfilling("Rail"), conformance: "Rail", hall + [opened(.ladderToRoom, "room", "Room"), opened(.ladderToAttic, "attic", "Attic")]),
			declaration(of: "House", macro: library, [opened(.houseToRoom, "room", "Room")]),
		]
		if draw.hasCellar {
			houses.append(declaration(of: "Cellar", [opened(.cellarToStair, "stair", "Stair")]))
		}
		switch draw.hall {
		case .none: break
		case .leadsToGate: houses.append(declaration(of: "Hall", [opened(.hallToGate, "gate", "Gate")]))
		case .leadsNowhere: houses.append(declaration(of: "Hall"))
		}
		let pane: [Member] = switch draw.read {
		case .nothing: []
		case .lamp: [Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")]
		case .lampOnlyIfAvailable: [Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")]
		}
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return [
			module("Porches", [
				existential("Post"),
				existential("Rail"),
				declaration(of: "Gate", macro: library, [instantiated("post", "any \(prefix)Post")]),
				declaration(of: "Stair", macro: library, [instantiated("rail", "any \(prefix)Rail")]),
			], dependencies: []),
			module("Houses", houses, dependencies: ["Porches"]),
			module("App", [
				declaration(of: "Lamp"),
				declaration(of: "Pane", macro: fulfilling("Window"), conformance: "Window", pane),
				declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [instantiated("lamp", "\(prefix)Lamp"), instantiated("house", "\(prefix)House")]),
			], dependencies: ["Houses", "Porches"]),
		]
	}

	/// The probe of `draw`’s graph. It names the ways to each `Room` whose window is missing or holds another lamp.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = "L\(draw.seed)_"
		func open(_ step: Step, _ label: String) -> String {
			switch draw.builder(of: step) {
			case .instantiator, .sendableInstantiator: ".\(label).instantiate()"
			case .lazy: ".\(label).instance"
			}
		}
		let ladder = "(room\(open(.roomToStair, "stair")).rail as! \(prefix)Ladder)"
		let pole = "(\(ladder)\(open(.ladderToAttic, "attic"))\(open(.atticToGate, "gate")).post as! \(prefix)Pole)"
		var ways = [
			"(\"ladder\", { (room: \(prefix)Room) in \(ladder)\(open(.ladderToRoom, "room")) })",
			"(\"pole\", { (room: \(prefix)Room) in \(pole)\(open(.poleToRoom, "room")) })",
			"(\"second pole\", { (room: \(prefix)Room) in (\(pole)\(open(.poleToAttic, "attic"))\(open(.atticToGate, "gate")).post as! \(prefix)Pole)\(open(.poleToRoom, "room")) })",
		]
		if draw.hasCellar {
			ways.append("(\"cellar\", { (room: \(prefix)Room) in (\(pole)\(open(.poleToCellar, "cellar"))\(open(.cellarToStair, "stair")).rail as! \(prefix)Ladder)\(open(.ladderToRoom, "room")) })")
		}
		switch draw.hall {
		case .none, .leadsNowhere: break
		case .leadsToGate:
			ways.append("(\"hall\", { (room: \(prefix)Room) in (\(ladder)\(open(.ladderToHall, "hall"))\(open(.hallToGate, "gate")).post as! \(prefix)Pole)\(open(.poleToRoom, "room")) })")
		}
		let hasItsWindow = switch draw.read {
		case .nothing: "window != nil"
		case .lamp, .lampOnlyIfAvailable: "window != nil && window?.lamp === root.lamp"
		}
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "the windows of every room",
			expression: "{ (root: \(prefix)Root) -> String in "
				+ "let ways: [(String, (\(prefix)Room) -> \(prefix)Room)] = [\(ways.joined(separator: ", "))]; "
				+ "var rooms = [(\"house\", root.house\(open(.houseToRoom, "room")))]; var wrong = [String](); "
				+ "for round in 0...3 { "
				+ "for (name, room) in rooms { let window = room.window as? \(prefix)Pane; if !(\(hasItsWindow)) { wrong.append(name) } }; "
				+ "if round < 3 { rooms = rooms.flatMap { (name, room) in ways.map { (\"\\(name), \\($0.0)\", $0.1(room)) } } } }; "
				+ "return wrong.isEmpty ? \"every window\" : \"not after \\(wrong[0])\" }(\(prefix)Root())",
			expected: "every window",
		)]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
