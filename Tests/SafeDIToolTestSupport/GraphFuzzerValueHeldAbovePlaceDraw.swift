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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a house whose light fills a place of a library that holds the session for certain, while
/// the light's own type would only like it: SafeDI handed what the app fills beneath the light that optional session, which hid the one of the
/// library, and an app whose type requires the session was stopped.
///
/// `Kit`'s library type `House` holds a `Pantry`, which receives the `Session` and holds a place for a light. `Feature`'s `HallLight` fills it, opens a
/// `Stair`, and holds a place for a badge, by itself or through a `Shelf`. Its `Closet` and the `Stair` each open the `House`, which closes the loop,
/// and its library type `Shop` holds the `Closet`. `App`'s `ShopBadge` fills the badge's place and reads the `Session`. Every type's name starts
/// with `X<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// SafeDI may refuse a graph, but never build one in which a badge reads another `Session` than the nearest one or none. What the probe reads:
/// whether each `ShopBadge` holds the nearest `Session` through `stepsOfProbe` further stairs.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, of the `HallLight`'s properties, and of each maker's `Session` and its other property.
/// - Who makes a `Session`: the `Closet`, the `Stair`, the `Shop` and the `Root` are each drawn by themselves, the `Root` where the `Closet` and
///   the `Shop` make none, since the `Pantry` requires one.
/// - How the `HallLight`, the `Shelf` and the `ShopBadge` read the `Session`: each required or only if available, and the `HallLight` and the `Shelf` also not
///   at all.
/// - How the `Closet` and the `Stair` open the `House`, and the `HallLight` the `Stair`: plain builder or `Sendable` builder.
/// - Where the badge's place stands: on the `HallLight`, or on a `Shelf` that it holds or opens.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - The `Pantry` receives the `Session` only if available: then no library holds it for certain.
/// - The `HallLight` is built outside the `House` too: its level lists the optional session there, and the error that follows is meant.
/// - The `HallLight` holds the `Stair` as a value: the loop would never end.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValueHeldAbovePlaceDraw {
	/// "Pantry" in ASCII.
	static let randomSeedMask: UInt64 = 0x50616E747279

	/// How a type opens another.
	enum Opening: String, CaseIterable {
		case builder = "Instantiator"
		case sendableBuilder = "SendableInstantiator"
	}

	/// The types that may make a `Session`.
	enum Maker: CaseIterable {
		case closet
		case stair
		case shop
		case root
	}

	/// How a type receives the `Session`.
	enum Receive: CaseIterable {
		case notAtAll
		case onlyIfAvailable
		case required
	}

	/// Where the badge's place stands.
	enum BadgeHolder: CaseIterable {
		case light
		case shelfHeldByLight
		case shelfOpenedByLight
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let makers: Set<Maker>
		let closetOpensHouse: Opening
		let stairOpensHouse: Opening
		let lightOpensStair: Opening
		let badgeHolder: BadgeHolder
		let lightReceives: Receive
		let shelfReceives: Receive
		let badgeRequiresSession: Bool
		let makersDeclareSessionFirst: Bool
		let stairIsDeclaredFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"X\(seed)_"
		}
	}

	/// How many stairs a probe goes up: two whole rounds.
	static let stepsOfProbe = 2

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		var makers = Set<Maker>()
		for (maker, percent) in [(Maker.closet, 75), (.stair, 75), (.shop, 25)] where random.percentChance(percent) {
			makers.insert(maker)
		}
		if makers.isDisjoint(with: [.closet, .shop]) || random.percentChance(15) {
			makers.insert(.root)
		}
		return Draw(
			seed: seed,
			makers: makers,
			closetOpensHouse: random.element(of: Opening.allCases),
			stairOpensHouse: random.element(of: Opening.allCases + [.sendableBuilder]),
			lightOpensStair: random.element(of: Opening.allCases + [.builder]),
			badgeHolder: random.element(of: BadgeHolder.allCases),
			lightReceives: random.element(of: Receive.allCases + [.onlyIfAvailable, .onlyIfAvailable]),
			shelfReceives: random.element(of: Receive.allCases),
			badgeRequiresSession: random.percentChance(80),
			makersDeclareSessionFirst: random.percentChance(50),
			stairIsDeclaredFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "value held above place seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	/// The modules of `draw`: `Kit`, `Feature` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func filling(_ protocolName: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self])"
		}
		func value(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func opened(_ label: String, _ type: String, by opening: Opening) -> Member {
			value(label, "\(opening.rawValue)<\(prefix)\(type)>")
		}
		func session(_ receive: Receive) -> [Member] {
			switch receive {
			case .notAtAll: []
			case .onlyIfAvailable: [Member(attribute: "@Received(onlyIfAvailable: true)", label: "session", type: "\(prefix)Session?")]
			case .required: [Member(attribute: "@Received", label: "session", type: "\(prefix)Session")]
			}
		}
		/// `member` with a `Session` beside it, if `maker` makes one.
		func members(of maker: Maker, holding member: Member) -> [Member] {
			let session = value("session", "\(prefix)Session")
			return draw.makers.contains(maker) ? (draw.makersDeclareSessionFirst ? [session, member] : [member, session]) : [member]
		}
		let kit = [
			"import SafeDI\n",
			"public protocol \(prefix)Light: Sendable {}\n",
			declaration(of: "\(prefix)Session"),
			declaration(of: "\(prefix)Pantry", members: [value("light", "any \(prefix)Light")] + session(.required)),
			declaration(of: "\(prefix)House", macro: seam, members: [value("pantry", "\(prefix)Pantry")]),
		]
		let badge = value("badge", "any \(prefix)Badge")
		let stair = opened("stair", "Stair", by: draw.lightOpensStair)
		let holdsBadge = switch draw.badgeHolder {
		case .light: badge
		case .shelfHeldByLight: value("shelf", "\(prefix)Shelf")
		case .shelfOpenedByLight: opened("shelf", "Shelf", by: .builder)
		}
		let feature = [
			"import Kit\nimport SafeDI\n",
			"public protocol \(prefix)Badge: Sendable {}\n",
			declaration(of: "\(prefix)Closet", members: members(of: .closet, holding: opened("house", "House", by: draw.closetOpensHouse))),
			declaration(of: "\(prefix)Stair", members: members(of: .stair, holding: opened("house", "House", by: draw.stairOpensHouse))),
			declaration(of: "\(prefix)HallLight", macro: filling("Light"), conformances: ", \(prefix)Light", members: (draw.stairIsDeclaredFirst ? [stair, holdsBadge] : [holdsBadge, stair]) + session(draw.lightReceives)),
			declaration(of: "\(prefix)Shop", macro: seam, members: members(of: .shop, holding: value("closet", "\(prefix)Closet"))),
		] + (draw.badgeHolder == .light ? [] : [
			declaration(of: "\(prefix)Shelf", members: [badge] + session(draw.shelfReceives)),
		])
		let app = [
			"import Feature\nimport Kit\nimport SafeDI\n",
			declaration(of: "\(prefix)ShopBadge", macro: filling("Badge"), conformances: ", \(prefix)Badge", members: session(draw.badgeRequiresSession ? .required : .onlyIfAvailable)),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: members(of: .root, holding: value("shop", "\(prefix)Shop"))),
		]
		return [
			ModuleFixture(name: "Kit", packageName: "kitpackage", swiftFileContentByFilePath: ["Kit.swift": kit.joined(separator: "\n")]),
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Kit", "Feature"]),
		]
	}

	/// The probe of `draw`'s graph: the way to the first `ShopBadge` that holds another `Session` than the nearest one, if there is one.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		let badge = switch draw.badgeHolder {
		case .light: "light.badge"
		case .shelfHeldByLight: "light.shelf.badge"
		case .shelfOpenedByLight: "light.shelf.instantiate().badge"
		}
		/// The nearest `Session` in `maker`'s instance `name`, where `above` is the nearest one above it.
		func session(of maker: Maker, _ name: String, above: String) -> String {
			draw.makers.contains(maker) ? "\(name).session" : above
		}
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "sessions",
			expression: """
			{ (root: \(prefix)Root) -> String in \
			func house(_ home: \(prefix)House, _ nearest: \(prefix)Session?, _ way: String, _ steps: Int) -> String? { let light = home.pantry.light as! \(prefix)HallLight; let held: \(prefix)Session? = (\(badge) as! \(prefix)ShopBadge).session; guard held === nearest else { return way + (held == nil ? " holds none" : " holds another") }; guard steps > 0 else { return nil }; let stair = light.stair.instantiate(); let ofStair: \(prefix)Session? = \(session(of: .stair, "stair", above: "nearest")); return house(stair.house.instantiate(), ofStair, way + ".stair", steps - 1) }; \
			let ofRoot: \(prefix)Session? = \(session(of: .root, "root", above: "nil")); let ofShop: \(prefix)Session? = \(session(of: .shop, "root.shop", above: "ofRoot")); let closet = root.shop.closet; let ofCloset: \(prefix)Session? = \(session(of: .closet, "closet", above: "ofShop")); \
			return house(closet.house.instantiate(), ofCloset, "closet", \(stepsOfProbe)) ?? "the nearest everywhere" }(\(prefix)Root())
			""",
			expected: "the nearest everywhere",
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
