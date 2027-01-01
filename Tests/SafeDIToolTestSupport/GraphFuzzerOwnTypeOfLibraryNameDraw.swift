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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of an app whose own types share their names with others: its class `Den` is named like a
/// library’s protocol, which the library’s types receive it as, and its root may declare a nested type named like one that fills a place. SafeDI
/// refused apps whose type takes `Den` beneath such a library’s loop, or beneath a screen that the library opens in two ways, though only the app’s
/// own value is there. And it built the nested type in the place without a word.
///
/// `Plans` declares the protocol `Den` and the places, `Shops` fills some of them and opens the screens of `Plans`, and `App` makes the `Den` in
/// `Root` and fills the place `badge` with `Sticker`, which takes it. Every type’s name starts with `O<seed>_`, so that the comparator compiles many
/// seeds’ graphs into one batch.
///
/// What the probes read: whether each `Sticker` holds the `den` of `Root`, in two rounds of a loop or on both ways to a screen.
///
/// The axes of the shape matrix the draw draws:
/// - How the library reaches the `Sticker` (`Way`): through a screen that opens itself, through a screen opened in two ways, or through another
///   library’s loop, none of whose types receives the value.
/// - What the `Den` of the app is: a class or an actor.
/// - Whether the library’s type and the app’s receive the value only if available, each by itself.
/// - Whether the loop, or one of the two ways, opens by a `Sendable` builder.
/// - Which type declares a nested type of the name of one that its tree builds (`Nesting`): none, `Root`, or `Shop`, the library type with a tree.
/// - Declaration order and integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A library type on the loop that makes a `den` of its own: SafeDI refuses it, and `SafeDIToolLibraryTypeNamedLikeAppTypeTests` holds the message.
/// - An app’s `Den` that is a struct, a protocol or a typealias: it has no identity for the probes to read, and the same tests hold each.
/// - A public mock: it writes the library’s `Den` in the closures that override what it builds, which Swift refuses beside the app’s `Den`.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerOwnTypeOfLibraryNameDraw {
	/// "OwnName" in ASCII.
	static let randomSeedMask: UInt64 = 0x4F776E4E616D65

	/// How the library’s types lead to the place that the app’s `Sticker` fills.
	enum Way: CaseIterable, Equatable {
		/// `Plans`’s `Screen` opens itself again, and its `Door` receives the value.
		case screenOpensItself
		/// `Plans`’s `Home` receives the value and opens `House` itself and through `Shops`’s `Shelf` in its place.
		case homeOpensHouseInTwoWays
		/// `Shops`’s `Shop` receives the value and opens `Plans`’s `Screen`, which leads back to itself through `Shops`’s `Shelf`.
		case shopOpensLoopOfPlans
	}

	enum OwnType: CaseIterable, Equatable {
		case actor
		case `class`
	}

	enum Nesting: CaseIterable, Equatable {
		case none
		/// `Root` declares a nested `Sticker`.
		case root
		/// `Shop` declares a nested `Shelf`.
		case shop
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let way: Way
		let ownType: OwnType
		let libraryReceivesOnlyIfAvailable: Bool
		let stickerReceivesOnlyIfAvailable: Bool
		let opensBySendableBuilder: Bool
		let nesting: Nesting
		let reversesDeclarations: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// Whether the app’s `Sticker` requires the value that `Door`, which a screen builds beside the place, receives only if available. SafeDI refuses
		/// such a graph: the library then tells its caller of the value as one that may be missing.
		var requiresWhatDoorReceivesOnlyIfAvailable: Bool {
			way == .screenOpensItself && libraryReceivesOnlyIfAvailable && !stickerReceivesOnlyIfAvailable
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"O\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			way: random.element(of: Way.allCases),
			ownType: random.element(of: OwnType.allCases),
			libraryReceivesOnlyIfAvailable: random.percentChance(50),
			stickerReceivesOnlyIfAvailable: random.percentChance(50),
			opensBySendableBuilder: random.percentChance(50),
			nesting: random.element(of: Nesting.allCases),
			reversesDeclarations: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "own type of library name seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let receivedByLibrary = Member(
			attribute: draw.libraryReceivesOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received",
			label: "den",
			type: draw.libraryReceivesOnlyIfAvailable ? "(any \(prefix)Den)?" : "any \(prefix)Den",
		)
		let receivedBySticker = Member(
			attribute: draw.stickerReceivesOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received",
			label: "den",
			type: draw.stickerReceivesOnlyIfAvailable ? "\(prefix)Den?" : "\(prefix)Den",
		)
		let badge = Member(attribute: "@Instantiated", label: "badge", type: "any \(prefix)Badge")
		let builder = draw.opensBySendableBuilder ? "SendableInstantiator" : "Instantiator"
		func nested(_ type: String, conformingTo place: String, in nesting: Nesting) -> String {
			draw.nesting == nesting ? "    public final class \(prefix)\(type): \(prefix)\(place), Sendable {\n        public init() {}\n    }\n\n" : ""
		}
		func type(_ name: String, hasTree: Bool = false, fills place: String? = nil, nested: String = "", members: [Member]) -> String {
			declaration(
				of: prefix + name,
				macro: hasTree ? "@Instantiable(generateDependencyTree: true)" : place.map { "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\($0)).self])" } ?? "@Instantiable",
				conformances: place.map { ", \(prefix)\($0)" } ?? "",
				nested: nested,
				members: members,
				draw: draw,
			)
		}
		let plans: [String]
		let shops: [String]
		switch draw.way {
		case .screenOpensItself:
			plans = [
				type("Door", members: [receivedByLibrary]),
				type("Screen", hasTree: true, members: [
					Member(attribute: "@Instantiated", label: "door", type: "\(prefix)Door"),
					badge,
					Member(attribute: "@Instantiated", label: "screenBuilder", type: "\(builder)<\(prefix)Screen>"),
				]),
			]
			shops = [
				type("Shelf", fills: "Row", members: []),
				type("Shop", hasTree: true, nested: nested("Shelf", conformingTo: "Row", in: .shop), members: [
					Member(attribute: "@Instantiated", label: "shelf", type: "any \(prefix)Row"),
					Member(attribute: "@Instantiated", label: "screen", type: "\(prefix)Screen"),
				]),
			]
		case .homeOpensHouseInTwoWays:
			plans = [
				type("House", hasTree: true, members: [badge]),
				type("Home", hasTree: true, members: [
					receivedByLibrary,
					Member(attribute: "@Instantiated", label: "houseBuilder", type: "\(builder)<\(prefix)House>"),
					Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "row", type: "(any \(prefix)Row)?"),
				]),
			]
			shops = [
				type("Shelf", fills: "Row", members: [Member(attribute: "@Instantiated", label: "houseBuilder", type: "Instantiator<\(prefix)House>")]),
				type("Shop", hasTree: true, nested: nested("Shelf", conformingTo: "Row", in: .shop), members: [Member(attribute: "@Instantiated", label: "home", type: "\(prefix)Home")]),
			]
		case .shopOpensLoopOfPlans:
			plans = [
				type("List", hasTree: true, members: [badge]),
				type("Screen", hasTree: true, members: [
					Member(attribute: "@Instantiated", label: "list", type: "\(prefix)List"),
					Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "row", type: "(any \(prefix)Row)?"),
				]),
			]
			shops = [
				type("Shelf", fills: "Row", members: [Member(attribute: "@Instantiated", label: "screenBuilder", type: "\(builder)<\(prefix)Screen>")]),
				type("Shop", hasTree: true, nested: nested("Shelf", conformingTo: "Row", in: .shop), members: [
					receivedByLibrary,
					Member(attribute: "@Instantiated", label: "screen", type: "\(prefix)Screen"),
				]),
			]
		}
		let den = switch draw.ownType {
		case .actor: "@Instantiable\npublic actor \(prefix)Den: Instantiable, Plans.\(prefix)Den {\n    public init() {}\n}\n"
		case .class: "@Instantiable\npublic final class \(prefix)Den: Instantiable, Plans.\(prefix)Den, Sendable {\n    public init() {}\n}\n"
		}
		let app = [
			den,
			type("Sticker", fills: "Badge", members: [receivedBySticker]),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", nested: nested("Sticker", conformingTo: "Badge", in: .root), members: [
				Member(attribute: "@Instantiated", label: "den", type: "\(prefix)Den"),
				Member(attribute: "@Instantiated", label: "shop", type: "\(prefix)Shop"),
			], draw: draw),
		]
		let places = ["Den", "Badge", "Row"].map { "public protocol \(prefix)\($0): AnyObject, Sendable {}\n" }
		return [
			ModuleFixture(name: "Plans", packageName: "planspackage", swiftFileContentByFilePath: ["Plans.swift": (["import SafeDI\n"] + places + plans).joined(separator: "\n")], dependencies: []),
			ModuleFixture(name: "Shops", packageName: "shopspackage", swiftFileContentByFilePath: ["Shops.swift": (["import Plans\nimport SafeDI\n"] + shops).joined(separator: "\n")], dependencies: ["Plans"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": (["import Plans\nimport SafeDI\nimport Shops\n"] + app).joined(separator: "\n")], dependencies: ["Plans", "Shops"]),
		]
	}

	/// The probe of `draw`’s graph: the first `Sticker` that isn’t there or holds another value than `Root`’s, if there is one.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let badges = switch draw.way {
		case .screenOpensItself:
			["root.shop.screen.badge", "root.shop.screen.screenBuilder.instantiate().badge"]
		case .homeOpensHouseInTwoWays:
			["root.shop.home.houseBuilder.instantiate().badge", "(root.shop.home.row as? Shops.\(prefix)Shelf)?.houseBuilder.instantiate().badge"]
		case .shopOpensLoopOfPlans:
			["root.shop.screen.list.badge", "(root.shop.screen.row as? Shops.\(prefix)Shelf)?.screenBuilder.instantiate().list.badge"]
		}
		let statements = badges.enumerated().map { index, badge in
			"guard let sticker\(index) = (\(badge) as Any) as? App.\(prefix)Sticker, sticker\(index).den === root.den else { return \"sticker \(index)\" }"
		}
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "app",
			expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")); return \"the value of the root\" }(\(prefix)Root())",
			expected: "the value of the root",
		)]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformances: String = "", nested: String, members: [Member], draw: Draw) -> String {
		let members = draw.reversesDeclarations ? members.reversed() : members
		return """
		\(macro)
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		\(nested)    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
