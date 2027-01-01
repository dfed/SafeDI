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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that a page opens again, where a second library type beside it
/// holds the same place: two errors about a value that a loop loses stopped such apps, though each round hands its own value on.
///
/// `Catalog`'s library type `ProductList` holds a place for a product's page, and so does `Tabs`'s library type `ShopTab`, which opens the
/// `ProductList` too. `Product`'s `ProductDetail` fills both places and opens the `ProductList` again as its similar products. It holds a
/// place of its own, `favorite`, which `App`'s `SaveButton` fills. `Shop`'s library type `ShopScreen` holds the `ShopTab` and passes
/// that place up. `SaveButton` receives the `Selection`, which the `ProductList`, the `ProductDetail`, the `ShopTab`, the `ShopScreen` and
/// the `Root` may make. The `Root` may also keep all that in a library type of its own module, `ShopFeature`. Every type's name starts with `X<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// SafeDI may refuse a graph in which some round loses the nearest `Selection`, but never build one that reads another `Selection` or
/// none. What the probe reads: whether each `SaveButton` holds the nearest `Selection` on every way through `stepsOfProbe` pages.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, of each maker's `Selection` and its other properties, and of the `ShopTab`'s and `ProductDetail`'s two.
/// - Who makes a `Selection`: each of the five makers is drawn by itself.
/// - How the `ShopTab` and the `ProductDetail` open the `ProductList`: plain builder or `Sendable` builder.
/// - How the `ProductDetail` holds its place, and the `ShopScreen` the `ShopTab`: by value or behind a builder.
/// - Whether the `Selection` is received only if available: drawn. A required one needs the `Root` to make one, or every way to.
/// - Who holds the `ShopScreen`: the `Root`, or the `ShopFeature` with the `Root`'s `Selection`, where the error is one of that library type.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - `ProductDetail` holds the `ProductList` only behind a builder: held as a value the loop would never end.
/// - A lazy value: the wrapper that isn't `Sendable` is refused inside a `@Sendable` function with an error of its own.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerListOpenedAgainDraw {
	/// "Similar" in ASCII.
	static let randomSeedMask: UInt64 = 0x53696D696C6172

	/// How a type opens the `ProductList`.
	enum Opening: String, CaseIterable {
		case builder = "Instantiator"
		case sendableBuilder = "SendableInstantiator"
	}

	/// The types that may make a `Selection`.
	enum Maker: CaseIterable {
		case productList
		case productDetail
		case shopTab
		case shopScreen
		case root
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let makers: Set<Maker>
		let shopTabOpensList: Opening
		let productDetailOpensList: Opening
		let holdsFavoriteInBuilder: Bool
		let holdsShopTabInBuilder: Bool
		let receivesOnlyIfAvailable: Bool
		let makersDeclareSelectionFirst: Bool
		let listIsDeclaredFirst: Bool
		/// Whether a library type of the app's module holds what the `Root` would hold.
		let keepsScreenInFeature: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"X\(seed)_"
		}
	}

	/// How many pages a probe opens one inside the other: two whole rounds and the start of a third.
	static let stepsOfProbe = 3

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let receivesOnlyIfAvailable = random.percentChance(50)
		// The errors need a `Selection` of the `ProductList` and one of the `ShopScreen`, with none between them, and a page that opens
		// the list again by a `Sendable` builder.
		var makers = Set<Maker>()
		for maker in Maker.allCases {
			let percent = switch maker {
			case .productList, .shopScreen: 85
			case .productDetail, .shopTab: 15
			case .root: 50
			}
			if random.percentChance(percent) {
				makers.insert(maker)
			}
		}
		if !receivesOnlyIfAvailable {
			makers.insert(.root)
		}
		return Draw(
			seed: seed,
			makers: makers,
			shopTabOpensList: random.element(of: Opening.allCases),
			productDetailOpensList: random.element(of: Opening.allCases + [.sendableBuilder]),
			holdsFavoriteInBuilder: random.percentChance(50),
			holdsShopTabInBuilder: random.percentChance(50),
			receivesOnlyIfAvailable: receivesOnlyIfAvailable,
			makersDeclareSelectionFirst: random.percentChance(50),
			listIsDeclaredFirst: random.percentChance(50),
			keepsScreenInFeature: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "list opened again seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	/// The modules of `draw`: `Catalog`, `Tabs` and `Product` above it, `Shop` above those and `App` above all, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func list(_ label: String, openedAs opening: Opening) -> Member {
			Member(attribute: "@Instantiated", label: label, type: "\(opening.rawValue)<\(prefix)ProductList>")
		}
		func filling(_ protocolName: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self])"
		}
		/// `members` with a `Selection` beside them, if `maker` makes one.
		func members(of maker: Maker, holding members: [Member]) -> [Member] {
			let selection = Member(attribute: "@Instantiated", label: "selection", type: "\(prefix)Selection")
			return draw.makers.contains(maker) ? (draw.makersDeclareSelectionFirst ? [selection] + members : members + [selection]) : members
		}
		func inDrawnOrder(_ list: Member, _ other: Member) -> [Member] {
			draw.listIsDeclaredFirst ? [list, other] : [other, list]
		}
		let page = Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)ProductDetail\")", label: "page", type: "ErasedInstantiator<(), any \(prefix)ProductPage>")
		let favorite = Member(
			attribute: draw.holdsFavoriteInBuilder ? "@Instantiated(fulfilledByType: \"\(prefix)SaveButton\")" : "@Instantiated",
			label: "favorite",
			type: draw.holdsFavoriteInBuilder ? "ErasedInstantiator<(), any \(prefix)FavoriteButton>" : "any \(prefix)FavoriteButton",
		)
		let catalog = [
			"import SafeDI\n",
			"public protocol \(prefix)ProductPage: Sendable {}\n",
			declaration(of: "\(prefix)Selection"),
			declaration(of: "\(prefix)ProductList", macro: seam, members: members(of: .productList, holding: [page])),
		]
		let tabs = [
			"import Catalog\nimport SafeDI\n",
			declaration(of: "\(prefix)ShopTab", macro: seam, members: members(of: .shopTab, holding: inDrawnOrder(list("list", openedAs: draw.shopTabOpensList), page))),
		]
		let product = [
			"import Catalog\nimport SafeDI\n",
			"public protocol \(prefix)FavoriteButton: Sendable {}\n",
			declaration(of: "\(prefix)ProductDetail", macro: filling("ProductPage"), conformances: ", \(prefix)ProductPage", members: members(of: .productDetail, holding: inDrawnOrder(list("similar", openedAs: draw.productDetailOpensList), favorite))),
		]
		let shop = [
			"import Catalog\nimport Product\nimport SafeDI\nimport Tabs\n",
			declaration(of: "\(prefix)ShopScreen", macro: seam, members: members(of: .shopScreen, holding: [
				Member(attribute: "@Instantiated", label: "shopTab", type: draw.holdsShopTabInBuilder ? "Instantiator<\(prefix)ShopTab>" : "\(prefix)ShopTab"),
			])),
		]
		let screen = members(of: .root, holding: [Member(attribute: "@Instantiated", label: "screen", type: "\(prefix)ShopScreen")])
		let app = [
			"import Catalog\nimport Product\nimport SafeDI\nimport Shop\nimport Tabs\n",
			declaration(of: "\(prefix)SaveButton", macro: filling("FavoriteButton"), conformances: ", \(prefix)FavoriteButton", members: [
				Member(attribute: draw.receivesOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received", label: "selection", type: "\(prefix)Selection\(draw.receivesOnlyIfAvailable ? "?" : "")"),
			]),
		] + (draw.keepsScreenInFeature ? [
			declaration(of: "\(prefix)ShopFeature", macro: seam, members: screen),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [Member(attribute: "@Instantiated", label: "feature", type: "\(prefix)ShopFeature")]),
		] : [
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: screen),
		])
		return [
			ModuleFixture(name: "Catalog", packageName: "catalogpackage", swiftFileContentByFilePath: ["Catalog.swift": catalog.joined(separator: "\n")]),
			ModuleFixture(name: "Tabs", packageName: "tabspackage", swiftFileContentByFilePath: ["Tabs.swift": tabs.joined(separator: "\n")], dependencies: ["Catalog"]),
			ModuleFixture(name: "Product", packageName: "productpackage", swiftFileContentByFilePath: ["Product.swift": product.joined(separator: "\n")], dependencies: ["Catalog"]),
			ModuleFixture(name: "Shop", packageName: "shoppackage", swiftFileContentByFilePath: ["Shop.swift": shop.joined(separator: "\n")], dependencies: ["Catalog", "Tabs", "Product"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Catalog", "Tabs", "Product", "Shop"]),
		]
	}

	/// The probe of `draw`'s graph: the way to the first `SaveButton` that holds another `Selection` than the nearest one, if there is one.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		let holder = draw.keepsScreenInFeature ? "root.feature" : "root"
		func selection(of maker: Maker, _ name: String) -> String {
			draw.makers.contains(maker) ? "\(name).selection" : "selection"
		}
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "selections",
			expression: """
			{ (root: \(prefix)Root) -> String in \
			func page(_ filled: any \(prefix)ProductPage, _ selection: \(prefix)Selection?, _ way: String, _ steps: Int) -> String? { let page = filled as! \(prefix)ProductDetail; let nearest: \(prefix)Selection? = \(selection(of: .productDetail, "page")); guard let button = page.favorite\(draw.holdsFavoriteInBuilder ? ".instantiate()" : "") as? \(prefix)SaveButton else { return way + " holds no button" }; let held: \(prefix)Selection? = button.selection; guard held === nearest else { return way + (held == nil ? " holds none" : " holds another") }; return steps > 0 ? list(page.similar.instantiate(), nearest, way + ".similar", steps - 1) : nil }; \
			func list(_ list: \(prefix)ProductList, _ selection: \(prefix)Selection?, _ way: String, _ steps: Int) -> String? { page(list.page.instantiate(), \(selection(of: .productList, "list")), way + ".page", steps) }; \
			let selection: \(prefix)Selection? = \(draw.makers.contains(.root) ? "\(holder).selection" : "nil"); let ofScreen: \(prefix)Selection? = \(selection(of: .shopScreen, "\(holder).screen")); let tab = \(holder).screen.shopTab\(draw.holdsShopTabInBuilder ? ".instantiate()" : ""); let ofTab: \(prefix)Selection? = \(draw.makers.contains(.shopTab) ? "tab.selection" : "ofScreen"); \
			return page(tab.page.instantiate(), ofTab, "page", \(stepsOfProbe)) ?? list(tab.list.instantiate(), ofTab, "list", \(stepsOfProbe)) ?? "the nearest everywhere" }(\(prefix)Root())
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
