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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a house whose rooms receive a pen only if available, where a library type opens
/// another that receives the value: SafeDI took such a value for one that is always there, so an app in which nothing makes it was stopped.
///
/// `Rooms`' library type `Room` holds a `Study`, whose `Desk` receives the `pen`, and a `Nook` around its library type `Door`, which has a
/// place for a visitor. `Houses`' library type `House` opens the `Room`, itself or in its `Hall`, and a library type `Manor` may open the `House`.
/// `App`'s `Root` holds two streets, each with a house or a manor, and its `Visitor` fills the place and opens a `Study` of its own, whose `Desk`
/// receives the `pen` too. Every type's name starts with `X<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// SafeDI may refuse a graph in which something makes the `pen` and the `Visitor` opens its `Study` in a `@Sendable` function, but it never
/// refuses one in which nothing makes it, and never builds one in which a `Desk` holds no `pen` beneath a type that makes one. What the probe
/// reads: whether the two `Desk`s beneath each street hold a `pen` exactly where a type above them makes one.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, of every type's properties at once.
/// - Who makes a `pen`: each of the four makers is drawn by itself.
/// - The form of the `pen`: a builder or a lazy value, neither of them `Sendable`.
/// - How the `Visitor` opens its `Study`: a plain builder, a `Sendable` builder or a `Sendable` lazy value.
/// - What stands between the call and the `Room`: the `House`, its `Hall`, or a further library type.
/// - Whether the `House` receives the `pen` too, for a place of its own.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - The `Room` or the `Study` makes the `pen`: then the `Room` receives none.
/// - A required `pen`: an app that lacks it is refused, whatever the libraries do.
/// - A loop: `GraphFuzzerOffersLeadRoundDraw` and the draws beside it draw those.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLibraryBeneathLibraryDraw {
	/// "Houses" in ASCII.
	static let randomSeedMask: UInt64 = 0x486F75736573

	/// The types that may make the `pen`.
	enum Maker: CaseIterable {
		case hall
		case house
		case street
		case otherStreet
	}

	/// What stands between a street and the `Room`.
	enum Between: CaseIterable {
		case house
		case hallOfHouse
		case manorAndHouse
	}

	/// The wrapper of the `pen`.
	enum PenForm: String, CaseIterable {
		case builder = "Instantiator"
		case lazyValue = "LazilyInstantiated"
	}

	/// How the `Visitor` opens its `Study`.
	enum Opening: String, CaseIterable {
		case builder = "Instantiator"
		case sendableBuilder = "SendableInstantiator"
		case sendableLazyValue = "SendableLazilyInstantiated"
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let makers: Set<Maker>
		let between: Between
		let penForm: PenForm
		let visitorOpensStudy: Opening
		let houseReceivesPenToo: Bool
		let reversesDeclarations: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"X\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let between = random.element(of: Between.allCases)
		var makers = Set<Maker>()
		// In half of the graphs nothing makes a pen.
		let somethingMakesPen = random.percentChance(50)
		for maker in Maker.allCases where random.percentChance(35) && somethingMakesPen {
			if maker != .hall || between == .hallOfHouse {
				makers.insert(maker)
			}
		}
		return Draw(
			seed: seed,
			makers: makers,
			between: between,
			penForm: random.element(of: PenForm.allCases),
			visitorOpensStudy: random.element(of: Opening.allCases),
			houseReceivesPenToo: random.percentChance(30) && !makers.contains(.house),
			reversesDeclarations: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "library beneath library seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	/// The modules of `draw`: `Rooms`, `Houses` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func filling(_ protocolName: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self])"
		}
		func value(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
			Self.declaration(of: "\(prefix)\(type)", macro: macro, conformances: conformances, members: draw.reversesDeclarations ? members.reversed() : members)
		}
		let receivedPen = Member(attribute: "@Received(onlyIfAvailable: true)", label: "pen", type: "\(draw.penForm.rawValue)<\(prefix)Pen>?")
		/// `members` with a `pen` before them, if `maker` makes one.
		func members(of maker: Maker, holding members: [Member]) -> [Member] {
			draw.makers.contains(maker) ? [value("pen", "\(draw.penForm.rawValue)<\(prefix)Pen>")] + members : members
		}
		let rooms = [
			"import SafeDI\n",
			"public protocol \(prefix)Visiting: AnyObject, Sendable {}\n",
			declaration(of: "Pen"),
			declaration(of: "Desk", members: [receivedPen]),
			declaration(of: "Study", members: [value("desk", "\(prefix)Desk")]),
			declaration(of: "Room", macro: seam, members: [value("study", "\(prefix)Study"), value("nook", "\(prefix)Nook")]),
			declaration(of: "Nook", members: [value("door", "\(prefix)Door")]),
			declaration(of: "Door", macro: seam, members: [value("visitor", "any \(prefix)Visiting")]),
		]
		let room = value("room", "Instantiator<\(prefix)Room>")
		let houseHolds = (draw.houseReceivesPenToo ? [receivedPen, value("bell", "any \(prefix)Ringing")] : []) + [draw.between == .hallOfHouse ? value("hall", "\(prefix)Hall") : room]
		let houses = [
			"import Rooms\nimport SafeDI\n",
			"public protocol \(prefix)Ringing: AnyObject, Sendable {}\n",
			declaration(of: "House", macro: seam, members: members(of: .house, holding: houseHolds)),
		] + (draw.between == .hallOfHouse ? [
			declaration(of: "Hall", members: members(of: .hall, holding: [room])),
		] : []) + (draw.between == .manorAndHouse ? [
			declaration(of: "Manor", macro: seam, members: [value("house", "Instantiator<\(prefix)House>")]),
		] : [])
		let building = value("building", "\(prefix)\(draw.between == .manorAndHouse ? "Manor" : "House")")
		let app = [
			"import Houses\nimport Rooms\nimport SafeDI\n",
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", members: [value("street", "\(prefix)Street"), value("otherStreet", "\(prefix)OtherStreet")]),
			declaration(of: "Street", members: members(of: .street, holding: [building])),
			declaration(of: "OtherStreet", members: members(of: .otherStreet, holding: [building])),
			declaration(of: "Visitor", macro: filling("Visiting"), conformances: ", \(prefix)Visiting", members: [value("study", "\(draw.visitorOpensStudy.rawValue)<\(prefix)Study>")]),
		] + (draw.houseReceivesPenToo ? [
			declaration(of: "Bell", macro: filling("Ringing"), conformances: ", \(prefix)Ringing", members: [receivedPen]),
		] : [])
		return [
			ModuleFixture(name: "Rooms", packageName: "roomspackage", swiftFileContentByFilePath: ["Rooms.swift": rooms.joined(separator: "\n")]),
			ModuleFixture(name: "Houses", packageName: "housespackage", swiftFileContentByFilePath: ["Houses.swift": houses.joined(separator: "\n")], dependencies: ["Rooms"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Rooms", "Houses"]),
		]
	}

	/// The probe of `draw`'s graph: the first `Desk` that holds a `pen` where nothing above it makes one, or none where something does.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		let house = draw.between == .manorAndHouse ? "building.house.instantiate()" : "building"
		let roomIsOpenedBy = draw.between == .hallOfHouse ? "house.hall" : "house"
		let study = draw.visitorOpensStudy == .sendableLazyValue ? "instance" : "instantiate()"
		let isMadeInHouse = !draw.makers.isDisjoint(with: [.hall, .house])
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "pens",
			expression: """
			{ (root: \(prefix)Root) -> String in \
			func desks(beneath building: \(prefix)\(draw.between == .manorAndHouse ? "Manor" : "House"), _ isMade: Bool, _ way: String) -> String? { \
			let house = \(house); let room = \(roomIsOpenedBy).room.instantiate(); let visitor = room.nook.door.visitor as! \(prefix)Visitor; \
			guard (room.study.desk.pen != nil) == isMade else { return way + ".room" }; \
			return (visitor.study.\(study).desk.pen != nil) == isMade ? nil : way + ".visitor" }; \
			return desks(beneath: root.street.building, \(isMadeInHouse || draw.makers.contains(.street)), "street") ?? desks(beneath: root.otherStreet.building, \(isMadeInHouse || draw.makers.contains(.otherStreet)), "otherStreet") ?? "a pen where one is made" }(\(prefix)Root())
			""",
			expected: "a pen where one is made",
		)
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformances: String, members: [Member]) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable, @unchecked Sendable\(conformances) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
