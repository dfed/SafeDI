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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of an app that lists its top library alone, whose other libraries lose a value
/// that only the app’s run can miss: a library doesn’t know its callers, and Bazel tells the app’s run of the modules beneath without
/// their being listed. SafeDI once judged such a run by its own list and left the value `nil` without a word.
///
/// `Halls`’ library type `Hall` holds the place `door` and the library type `Room`, whose place is `window`. `Doors` fills both:
/// `OakDoor` holds a `Room`, and `Bay` holds the place `lamp` and opens the `Room` again. `Lamps`’ `DeskLamp` fills that one and
/// receives the `Ticket`, which the `OakDoor`, the `Bay`, `Doors`’ library type `House` above the `Hall` and `Lamps`’ library type
/// `Street` above the `House` may make. `Root` opens the `Street` through `Wing`, a library type of `Wings`, where drawn. Every type’s name
/// starts with `T<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// SafeDI may refuse a graph in which some `DeskLamp` loses the nearest `Ticket`, but never build one that reads another or none.
/// What the probe reads: whether each `DeskLamp` holds the nearest `Ticket`, behind the `OakDoor` and beside it, over four rounds.
///
/// Until the check’s look-ups read `SeamResolution.ModulesNotListed`, SafeDI built the seeds of `reFindingSeeds` in the test, with a
/// `DeskLamp` that held no `Ticket`.
///
/// The axes of the shape matrix the draw draws:
/// - Who makes a `Ticket`: each of the four makers is drawn by itself.
/// - How the `OakDoor` holds the `Room`, and the `Bay` the `Room` again: by a plain and by a `Sendable` builder, the first by value too.
/// - Whether the `Ticket` is received only if available: drawn. A required one needs the `Street` to make one.
/// - Whether the app lists every module or its top library alone, and whether that is `Lamps` or a library above it: drawn.
/// - Declaration order of every type’s properties: drawn.
///
/// Cells not drawn, each with its reason:
/// - SwiftPM’s form: its runs read the sources of every module beneath, listed or not, which the other library draws draw.
/// - Two unlisted libraries with types of one name: `SafeDIToolLibraryWrongValuesTests` tests them.
/// - A lazy value: the wrapper that isn’t `Sendable` is refused inside a `@Sendable` function with an error of its own.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValueOfUnlistedLibraryDraw {
	/// "Unlisted" in ASCII.
	static let randomSeedMask: UInt64 = 0x556E6C6973746564

	/// How a type holds the `Room`.
	enum Holding: CaseIterable {
		case value
		case builder
		case sendableBuilder

		func type(of name: String) -> String {
			switch self {
			case .value: name
			case .builder: "Instantiator<\(name)>"
			case .sendableBuilder: "SendableInstantiator<\(name)>"
			}
		}

		/// What a probe writes after the property to reach the object.
		var access: String {
			switch self {
			case .value: ""
			case .builder, .sendableBuilder: ".instantiate()"
			}
		}
	}

	/// The types that may make a `Ticket`.
	enum Maker: CaseIterable {
		case oakDoor
		case bay
		case house
		case street
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let makers: Set<Maker>
		let roomOfOakDoor: Holding
		let roomOfBay: Holding
		let receivesOnlyIfAvailable: Bool
		let hasWing: Bool
		let appListsEveryModule: Bool
		let isReversed: Bool
	}

	/// Which modules a graph of a draw has.
	enum Tree {
		/// The modules that the draw’s description names.
		case production
		/// One module declares all of the types, none of them a library’s.
		case oneModule
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let receivesOnlyIfAvailable = random.percentChance(75)
		var makers = Set<Maker>()
		for maker in Maker.allCases where random.percentChance(maker == .oakDoor ? 75 : 35) {
			makers.insert(maker)
		}
		if !receivesOnlyIfAvailable {
			makers.insert(.street)
		}
		return Draw(
			seed: seed,
			makers: makers,
			roomOfOakDoor: random.element(of: Holding.allCases),
			roomOfBay: random.element(of: [.builder, .sendableBuilder]),
			receivesOnlyIfAvailable: receivesOnlyIfAvailable,
			hasWing: random.percentChance(50),
			appListsEveryModule: random.percentChance(25),
			isReversed: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, as tree: Tree = .production) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "value of unlisted library seed \(draw.seed)\(nameSuffix(of: tree))",
			modules: modules(of: draw, as: tree),
			integration: .moduleInfo,
			isToldOfModulesBeneath: true,
			probePaths: [probePath(of: draw, as: tree)],
		)
	}

	/// The modules of `draw`, each after those that it imports.
	static func modules(of draw: Draw, as tree: Tree = .production) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, as: tree)
		let library = switch tree {
		case .production: "@Instantiable(generateDependencyTree: true)"
		case .oneModule: "@Instantiable"
		}
		func declaration(of type: String, macro: String, fulfilling protocolName: String? = nil, _ members: [Member] = []) -> String {
			let members = draw.isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(protocolName.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func filling(_ type: String, _ protocolName: String, _ members: [Member]) -> String {
			declaration(of: type, macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self])", fulfilling: protocolName, members)
		}
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		/// The `Ticket` of `maker`, if it makes one.
		func ticket(of maker: Maker) -> [Member] {
			draw.makers.contains(maker) ? [instantiated("ticket", "\(prefix)Ticket")] : []
		}
		let halls = [
			"public protocol \(prefix)Door: Sendable {}\n",
			"public protocol \(prefix)Window: Sendable {}\n",
			declaration(of: "Ticket", macro: "@Instantiable"),
			declaration(of: "Room", macro: library, [instantiated("window", "any \(prefix)Window")]),
			declaration(of: "Hall", macro: library, [instantiated("door", "any \(prefix)Door"), instantiated("room", "\(prefix)Room")]),
		]
		let doors = [
			"public protocol \(prefix)Lamp: Sendable {}\n",
			filling("OakDoor", "Door", ticket(of: .oakDoor) + [instantiated("room", draw.roomOfOakDoor.type(of: "\(prefix)Room"))]),
			filling("Bay", "Window", ticket(of: .bay) + [instantiated("lamp", "any \(prefix)Lamp"), instantiated("room", draw.roomOfBay.type(of: "\(prefix)Room"))]),
			declaration(of: "House", macro: library, ticket(of: .house) + [instantiated("hall", "\(prefix)Hall")]),
		]
		let lamps = [
			filling("DeskLamp", "Lamp", [Member(
				attribute: draw.receivesOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received",
				label: "ticket",
				type: "\(prefix)Ticket\(draw.receivesOnlyIfAvailable ? "?" : "")",
			)]),
			declaration(of: "Street", macro: library, ticket(of: .street) + [instantiated("house", "\(prefix)House")]),
		]
		let wings = [declaration(of: "Wing", macro: library, [instantiated("street", "\(prefix)Street")])]
		let app = [declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [
			draw.hasWing ? instantiated("wing", "\(prefix)Wing") : instantiated("street", "\(prefix)Street"),
		])]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "town", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		switch tree {
		case .production:
			let libraries = [
				module("Halls", halls, dependencies: []),
				module("Doors", doors, dependencies: ["Halls"]),
				module("Lamps", lamps, dependencies: ["Doors", "Halls"]),
			] + (draw.hasWing ? [module("Wings", wings, dependencies: ["Lamps"])] : [])
			return libraries + [module("App", app, dependencies: draw.appListsEveryModule ? libraries.map(\.name) : libraries.suffix(1).map(\.name))]
		case .oneModule:
			return [module("App", halls + doors + lamps + (draw.hasWing ? wings : []) + app, dependencies: [])]
		}
	}

	/// The probe of `draw`'s graph: the way to the first `DeskLamp` that holds another `Ticket` than the nearest one, if there is one.
	static func probePath(of draw: Draw, as tree: Tree = .production) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = typePrefix(of: draw, as: tree)
		func ticket(of maker: Maker, _ name: String, otherwise nearest: String) -> String {
			draw.makers.contains(maker) ? "\(name).ticket" : nearest
		}
		let statements = [
			"func wrong(_ room: \(prefix)Room, _ above: \(prefix)Ticket?, _ way: String, _ rounds: Int) -> String? { guard let bay = room.window as? \(prefix)Bay, let lamp = bay.lamp as? \(prefix)DeskLamp else { return way + \" holds no lamp\" }; let nearest: \(prefix)Ticket? = \(ticket(of: .bay, "bay", otherwise: "above")); let held: \(prefix)Ticket? = lamp.ticket; if held !== nearest { return way + (held == nil ? \" holds none\" : \" holds another\") }; return rounds > 0 ? wrong(bay.room\(draw.roomOfBay.access), nearest, way + \".room\", rounds - 1) : nil }",
			"let street = root.\(draw.hasWing ? "wing." : "")street",
			"let house = street.house",
			"let ofStreet: \(prefix)Ticket? = \(ticket(of: .street, "street", otherwise: "nil"))",
			"let ofHouse: \(prefix)Ticket? = \(ticket(of: .house, "house", otherwise: "ofStreet"))",
			"guard let door = house.hall.door as? \(prefix)OakDoor else { return \"no door\" }",
			"let ofDoor: \(prefix)Ticket? = \(ticket(of: .oakDoor, "door", otherwise: "ofHouse"))",
			"return wrong(door.room\(draw.roomOfOakDoor.access), ofDoor, \"door\", 3) ?? wrong(house.hall.room, ofHouse, \"hall\", 3) ?? \"the nearest everywhere\"",
		]
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "tickets",
			expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")) }(\(prefix)Root())",
			expected: "the nearest everywhere",
		)
	}

	/// What starts the name of each of the graph's types.
	private static func typePrefix(of draw: Draw, as tree: Tree) -> String {
		switch tree {
		case .production: "T\(draw.seed)_"
		case .oneModule: "O\(draw.seed)_"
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
