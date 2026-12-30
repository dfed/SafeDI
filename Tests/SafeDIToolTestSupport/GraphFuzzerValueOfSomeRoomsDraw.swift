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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type of which only some rooms make a value of their own, opened
/// once beneath a type that makes the value too and once beside it: the shape of a fault where the app's type in the other rooms
/// silently got no value.
///
/// `Kit`'s library type `House` opens the rooms `Attic`, `Cellar` and `Study`, which each hold a `Shelf` with the place `light`. At
/// least one room makes a `Lamp`, and at least one doesn't. `Feature`'s library type `Shop` opens the `House` itself and holds a
/// `Hall`, which opens it as well and mostly makes a `Lamp`. `Feature`'s `Bulb` fills `light` and leaves the place `shade` open,
/// which `App`'s `Shade` fills. `Shade` receives the `Lamp` only if it's available. Every type's name starts with `V<seed>_`, so
/// that the comparator compiles many seeds' graphs into one batch.
///
/// SafeDI may refuse a graph whose level can't hold the `Hall`'s `Lamp`, but never build one that reads another `Lamp` or none.
/// What the probe reads: which `Lamp` the `Shade` of each room of both `House`s holds: the room's own, else the `Hall`'s, else none.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, of the rooms' `Shelf` and `Lamp`, of `House`'s rooms, and of what `Hall` and `Shop` declare.
/// - Which rooms make a `Lamp`: each room alone, and two pairs of rooms.
/// - How `House` holds each room, and how `Hall` and `Shop` hold the `House` and `Shop` the `Hall`: drawn, by value, plain builder,
///   `Sendable` builder or lazy value. More than half of the draws hold the three rooms alike.
/// - Whether `Hall` makes a `Lamp`: drawn, mostly.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A required `Lamp`: the rooms without one have none in the `House` that `Shop` opens itself, so SafeDI rightly refuses each graph.
/// - A `Bulb` that opens the `House` again: `GraphFuzzerFillBuildsLibraryAgainDraw` draws a fill that builds the library again.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValueOfSomeRoomsDraw {
	/// "Lamps" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C616D7073

	/// How a type holds another one.
	enum Holding: CaseIterable {
		case value
		case builder
		case sendableBuilder
		case lazyValue

		func type(of name: String) -> String {
			switch self {
			case .value: name
			case .builder: "Instantiator<\(name)>"
			case .sendableBuilder: "SendableInstantiator<\(name)>"
			case .lazyValue: "LazilyInstantiated<\(name)>"
			}
		}

		/// What a probe writes after the property to reach the object.
		var access: String {
			switch self {
			case .value: ""
			case .builder, .sendableBuilder: ".instantiate()"
			case .lazyValue: ".instance"
			}
		}
	}

	enum Room: String, CaseIterable {
		case attic
		case cellar
		case study

		var typeName: String {
			rawValue.capitalized
		}
	}

	/// How `House` holds a room.
	struct HeldRoom: Equatable {
		let room: Room
		let holding: Holding
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// `House`'s rooms in its declaration order.
		let rooms: [HeldRoom]
		let roomsWithLamp: Set<Room>
		let roomsDeclareLampFirst: Bool
		let houseOfHall: Holding
		let hallMakesLamp: Bool
		let hallDeclaresLampFirst: Bool
		let houseOfShop: Holding
		let hallOfShop: Holding
		let shopDeclaresHallFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"V\(seed)_"
		}
	}

	/// The rooms that make a `Lamp`, of which each draw takes one set.
	static let setsOfRoomsWithLamp: [Set<Room>] = [[.attic], [.cellar], [.study], [.attic, .cellar], [.cellar, .study]]

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// The fault needs a `Sendable` builder on the way, so it is drawn most.
		let holdings = Holding.allCases + [.sendableBuilder]
		var rooms = [Room]()
		for room in Room.allCases {
			rooms.insert(room, at: random.integer(in: 0...rooms.count))
		}
		let holdingOfAllRooms = random.element(of: holdings)
		let holdsRoomsAlike = random.percentChance(60)
		return Draw(
			seed: seed,
			rooms: rooms.map { room in
				let holding = random.element(of: holdings)
				return HeldRoom(room: room, holding: holdsRoomsAlike ? holdingOfAllRooms : holding)
			},
			roomsWithLamp: random.element(of: setsOfRoomsWithLamp),
			roomsDeclareLampFirst: random.percentChance(50),
			houseOfHall: random.element(of: holdings),
			hallMakesLamp: random.percentChance(85),
			hallDeclaresLampFirst: random.percentChance(50),
			houseOfShop: random.element(of: holdings),
			hallOfShop: random.element(of: holdings),
			shopDeclaresHallFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "value of some rooms seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	/// The modules of `draw`: `Kit`, `Feature` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ holding: Holding, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: holding.type(of: "\(prefix)\(type)"))
		}
		func filling(_ protocolName: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self])"
		}
		let lamp = instantiated("lamp", .value, "Lamp")
		let shelf = instantiated("shelf", .value, "Shelf")
		let houseOfHall = instantiated("house", draw.houseOfHall, "House")
		let houseOfShop = instantiated("house", draw.houseOfShop, "House")
		let hall = instantiated("hall", draw.hallOfShop, "Hall")
		let kit = [
			"import SafeDI\n",
			"public protocol \(prefix)Light: Sendable {}\n",
			declaration(of: "\(prefix)Lamp"),
			declaration(of: "\(prefix)Shelf", members: [Member(attribute: "@Instantiated", label: "light", type: "any \(prefix)Light")]),
		] + Room.allCases.map { room in
			let members = draw.roomsWithLamp.contains(room) ? (draw.roomsDeclareLampFirst ? [lamp, shelf] : [shelf, lamp]) : [shelf]
			return declaration(of: "\(prefix)\(room.typeName)", members: members)
		} + [declaration(of: "\(prefix)House", macro: seam, members: draw.rooms.map { instantiated($0.room.rawValue, $0.holding, $0.room.typeName) })]
		let feature = [
			"import Kit\nimport SafeDI\n",
			"public protocol \(prefix)Shading: Sendable {}\n",
			declaration(of: "\(prefix)Bulb", macro: filling("Light"), conformances: ", \(prefix)Light", members: [Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "shade", type: "(any \(prefix)Shading)?")]),
			declaration(of: "\(prefix)Hall", members: draw.hallMakesLamp ? (draw.hallDeclaresLampFirst ? [lamp, houseOfHall] : [houseOfHall, lamp]) : [houseOfHall]),
			declaration(of: "\(prefix)Shop", macro: seam, members: draw.shopDeclaresHallFirst ? [hall, houseOfShop] : [houseOfShop, hall]),
		]
		let app = [
			"import Feature\nimport Kit\nimport SafeDI\n",
			declaration(of: "\(prefix)Shade", macro: filling("Shading"), conformances: ", \(prefix)Shading", members: [Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")]),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [instantiated("shop", .value, "Shop")]),
		]
		return [
			ModuleFixture(name: "Kit", packageName: "kitpackage", swiftFileContentByFilePath: ["Kit.swift": kit.joined(separator: "\n")]),
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Kit", "Feature"]),
		]
	}

	/// The probe of `draw`'s graph: which `Lamp` the `Shade` of each room holds, in the `House` that `Shop` opens and in the `Hall`'s.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		var answers = [String]()
		var expected = [String]()
		for (house, isBeneathHall) in [("houseOfShop", false), ("houseOfHall", true)] {
			for held in draw.rooms {
				let ownLamp = draw.roomsWithLamp.contains(held.room) ? "room.lamp" : "nil"
				let lampOfHall = isBeneathHall && draw.hallMakesLamp ? "hall.lamp" : "nil"
				answers.append("{ let room = \(house).\(held.room.rawValue)\(held.holding.access); return answer(room.shelf.light, \(ownLamp), \(lampOfHall)) }()")
				expected.append(ownLamp != "nil" ? "the room's" : lampOfHall != "nil" ? "the hall's" : "none")
			}
		}
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "lamps",
			expression: """
			{ (shop: \(prefix)Shop) -> String in func answer(_ light: any \(prefix)Light, _ ownLamp: \(prefix)Lamp?, _ lampOfHall: \(prefix)Lamp?) -> String { guard let shade = (light as? \(prefix)Bulb)?.shade as? \(prefix)Shade else { return "no shade" }; guard let lamp = shade.lamp else { return "none" }; return lamp === ownLamp ? "the room's" : lamp === lampOfHall ? "the hall's" : "another" }; let hall = shop.hall\(draw.hallOfShop.access); let houseOfShop = shop.house\(draw.houseOfShop.access); let houseOfHall = hall.house\(draw.houseOfHall.access); return [\(answers.joined(separator: ", "))].joined(separator: ", ") }(\(prefix)Root().shop)
			""",
			expected: expected.joined(separator: ", "),
		)
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable, @unchecked Sendable\(conformances) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
