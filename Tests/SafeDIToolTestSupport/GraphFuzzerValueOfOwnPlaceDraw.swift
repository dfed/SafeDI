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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s loop in which one screen brings an `Item` that only its own place reads:
/// `Detail` is forwarded the item, or makes it, and the app’s `BadgeView` in its place takes it. SafeDI told each level of the loop that the item
/// is always there, so the code that enters the loop through another screen handed `nil` for it, which Swift refuses, and a public mock reported
/// a missing value of its own.
///
/// `Screens` declares `List`, which opens `Detail` and, as `any Profile`, `ProfileScreen`, a library type with a tree of its own that opens the
/// `List` again. `Detail` leads back to the `List` by itself or through `Cart`. `App`’s `Shell`, a library type too, holds the `List`. Every type’s
/// name starts with `P<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What the probe reads: whether the `BadgeView` of a `Detail` holds that `Detail`’s item where it is opened first, after a round of the loop, and after
/// one through `ProfileScreen`.
///
/// The axes of the shape matrix the draw draws:
/// - Whether `Detail` is forwarded the item or makes it.
/// - Whether the `BadgeView` takes it only if available.
/// - Whether `Detail` leads back through `Cart`, and whether `List` opens `Cart` too.
/// - Whether `Cart` and `ProfileScreen` receive an item only if available, each by itself.
/// - Whether `Root` makes an item that `Shell` receives, beside that of `Detail`.
/// - Whether `ProfileScreen` has an optional place of its own that nothing fills.
/// - Whether `Detail` is opened by a `Sendable` builder.
/// - Mocks: none, a public mock of `ProfileScreen`, or one of `Shell` too. With one, the probe starts from `Root.mock()`.
/// - Declaration order and integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - `BadgeView` takes an item that no `Detail` brings: the value would be the app’s, which `GraphFuzzerValueHeldAbovePlaceDraw` draws.
/// - `Root` holds the `List` itself: each tree it builds was right, and the draw keeps the library type between.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValueOfOwnPlaceDraw {
	/// "OwnPlace" in ASCII.
	static let randomSeedMask: UInt64 = 0x4F776E506C616365

	enum Mocks: CaseIterable, Equatable {
		case none
		case profile
		case profileAndShell
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let forwardsItem: Bool
		let badgeTakesOnlyIfAvailable: Bool
		let leadsBackThroughCart: Bool
		let listOpensCart: Bool
		let cartReceivesItem: Bool
		let profileReceivesItem: Bool
		let rootMakesItem: Bool
		let profileHasEmptyPlace: Bool
		let opensDetailBySendableBuilder: Bool
		let mocks: Mocks
		let reversesDeclarations: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"P\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			forwardsItem: random.percentChance(50),
			badgeTakesOnlyIfAvailable: random.percentChance(50),
			leadsBackThroughCart: random.percentChance(50),
			listOpensCart: random.percentChance(50),
			cartReceivesItem: random.percentChance(30),
			profileReceivesItem: random.percentChance(30),
			rootMakesItem: random.percentChance(30),
			profileHasEmptyPlace: random.percentChance(70),
			opensDetailBySendableBuilder: random.percentChance(30),
			mocks: random.element(of: Mocks.allCases),
			reversesDeclarations: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "value of own place seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let receivedOnlyIfAvailable = Member(attribute: "@Received(onlyIfAvailable: true)", label: "item", type: "\(prefix)Item?")
		let screenMock = draw.mocks == .none ? "" : ", generateMock: .public"
		let shellMock = draw.mocks == .profileAndShell ? ", generateMock: .public" : ""
		let detailBuilder = draw.opensDetailBySendableBuilder ? "SendableInstantiator" : "Instantiator"
		let list = Member(attribute: "@Instantiated", label: "listBuilder", type: "Instantiator<\(prefix)List>")
		let cart = Member(attribute: "@Instantiated", label: "cartBuilder", type: "Instantiator<\(prefix)Cart>")
		let hasCart = draw.leadsBackThroughCart || draw.listOpensCart
		let screens = [
			"public protocol \(prefix)Badge: AnyObject, Sendable {}\n",
			"public protocol \(prefix)Banner: AnyObject, Sendable {}\n",
			"public protocol \(prefix)Profile: AnyObject, Sendable {}\n",
			"public final class \(prefix)User: Sendable {\n    public init() {}\n}\n",
			declaration(of: "\(prefix)Item", macro: "@Instantiable", members: [], draw: draw),
			declaration(of: "\(prefix)List", macro: "@Instantiable", members: [
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)ProfileScreen\")", label: "profileBuilder", type: "ErasedInstantiator<\(prefix)User, any \(prefix)Profile>"),
				Member(attribute: "@Instantiated", label: "detailBuilder", type: "\(detailBuilder)<\(prefix)Detail>"),
			] + (draw.listOpensCart ? [cart] : []), draw: draw),
			declaration(of: "\(prefix)Detail", macro: "@Instantiable", members: [
				draw.leadsBackThroughCart ? cart : list,
				Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "badge", type: "(any \(prefix)Badge)?"),
				Member(attribute: draw.forwardsItem ? "@Forwarded" : "@Instantiated", label: "item", type: "\(prefix)Item"),
			], draw: draw),
			hasCart ? declaration(of: "\(prefix)Cart", macro: "@Instantiable", members: [list] + (draw.cartReceivesItem ? [receivedOnlyIfAvailable] : []), draw: draw) : "",
			declaration(of: "\(prefix)ProfileScreen", macro: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(prefix)Profile).self]\(screenMock))", conformances: ", \(prefix)Profile", members: [
				Member(attribute: "@Forwarded", label: "user", type: "\(prefix)User"),
				list,
			]
				+ (draw.profileHasEmptyPlace ? [Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "banner", type: "(any \(prefix)Banner)?")] : [])
				+ (draw.profileReceivesItem ? [receivedOnlyIfAvailable] : []), draw: draw),
		]
		let item = Member(attribute: "@Instantiated", label: "item", type: "\(prefix)Item")
		let app = [
			declaration(of: "\(prefix)BadgeView", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badge).self])", conformances: ", \(prefix)Badge", members: [
				draw.badgeTakesOnlyIfAvailable ? receivedOnlyIfAvailable : Member(attribute: "@Received", label: "item", type: "\(prefix)Item"),
			], draw: draw),
			declaration(of: "\(prefix)Shell", macro: "@Instantiable(generateDependencyTree: true\(shellMock))", members: [Member(attribute: "@Instantiated", label: "list", type: "\(prefix)List")] + (draw.rootMakesItem ? [Member(attribute: "@Received", label: "item", type: "\(prefix)Item")] : []), draw: draw),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true\(draw.mocks == .none ? "" : ", generateMock: true"))", members: [Member(attribute: "@Instantiated", label: "shell", type: "\(prefix)Shell")] + (draw.rootMakesItem ? [item] : []), draw: draw),
		]
		return [
			ModuleFixture(name: "Screens", packageName: "screenspackage", swiftFileContentByFilePath: ["Screens.swift": (["import SafeDI\n"] + screens.filter { !$0.isEmpty }).joined(separator: "\n")], dependencies: []),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": (["import SafeDI\nimport Screens\n"] + app).joined(separator: "\n")], dependencies: ["Screens"]),
		]
	}

	/// The probe of `draw`’s graph: the first `Detail` whose `BadgeView` isn’t there or holds another item than the `Detail`, if there is one.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let detail = draw.forwardsItem ? "detailBuilder.instantiate(\(prefix)Item())" : "detailBuilder.instantiate()"
		let list = draw.leadsBackThroughCart ? "cartBuilder.instantiate().listBuilder.instantiate()" : "listBuilder.instantiate()"
		let statements = [
			"let first = root.shell.list.\(detail)",
			"let second = first.\(list).\(detail)",
			"guard let profile = second.\(list).profileBuilder.instantiate(\(prefix)User()) as? \(prefix)ProfileScreen else { return \"another profile\" }",
			"let third = profile.listBuilder.instantiate().\(detail)",
			"for (round, detail) in [first, second, third].enumerated() { guard let badge = detail.badge as? \(prefix)BadgeView, badge.item === detail.item else { return \"round \\(round)\" } }",
			"return \"the item of each detail\"",
		]
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: draw.mocks == .none ? "app" : "mock",
			expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")) }(\(prefix)Root\(draw.mocks == .none ? "()" : ".mock()"))",
			expected: "the item of each detail",
		)]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformances: String = "", members: [Member], draw: Draw) -> String {
		let members = draw.reversesDeclarations ? members.reversed() : members
		return """
		\(macro)
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
