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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a shop whose offers lead round it, where a library type on the way makes a value that
/// its `@Sendable` function doesn't hand on: SafeDI took that for a value that the callers must hand, so a library type of the app's own module
/// asked its callers for a value that nothing in it reads, and such apps were stopped.
///
/// `Catalog`'s library type `ProductScreens` holds a `ProductPage` and opens a `ProductSearch`; both hold a place for a product's tile. Its library
/// type `OfferScreens` holds an `OfferList` with a place for an offer's tile. `Shop`'s `ShopTile` fills the first place and opens the `Offers`, which hold the
/// `OfferScreens`; its `OfferPreview` fills the second and holds the `ProductScreens` again. Its library type `ShopScreens` holds the `Offers` and
/// passes up the `ShopTile`'s own place, which `App`'s `CartPriceTag` fills. That reads the `Cart`, which each type on the way may make. The
/// `Root` may keep all that in a library type of its own module, `ShopFeature`. Every type's name starts with `X<seed>_`, so that the comparator
/// compiles many seeds' graphs into one batch.
///
/// SafeDI may refuse a graph in which some round loses the nearest `Cart`, but never build one that reads another `Cart` or none. What the
/// probe reads: whether each `CartPriceTag` holds the nearest `Cart` on every way through `stepsOfProbe` further tiles.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, of each maker's `Cart` and its other properties, and of the `ProductScreens`' and the `ShopTile`'s two.
/// - Who makes a `Cart`: each of the seven makers is drawn by itself.
/// - How the `ProductScreens` open the `ProductSearch`, and the `ShopTile` the `Offers`: plain builder or `Sendable` builder.
/// - Whether the `Cart` is received only if available: drawn. A required one needs the `Root` to make one, or every way to.
/// - Who holds the `ShopScreens`: the `Root`, or the `ShopFeature`.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - `ShopTile` makes a `Cart`: it would be the nearest on every way, whatever the others hand.
/// - `ShopTile` holds the `Offers` as a value: the loop would never end.
/// - A lazy value: the wrapper that isn't `Sendable` is refused inside a `@Sendable` function with an error of its own.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerOffersLeadRoundDraw {
	/// "Offers" in ASCII.
	static let randomSeedMask: UInt64 = 0x4F6666657273

	/// How a type opens another.
	enum Opening: String, CaseIterable {
		case builder = "Instantiator"
		case sendableBuilder = "SendableInstantiator"
	}

	/// The types that may make a `Cart`.
	enum Maker: CaseIterable {
		case productPage
		case productSearch
		case offerList
		case offerPreview
		case offers
		case shopScreens
		case root
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let makers: Set<Maker>
		let screensOpenSearch: Opening
		let tileOpensOffers: Opening
		let receivesOnlyIfAvailable: Bool
		let makersDeclareCartFirst: Bool
		let pageIsDeclaredFirst: Bool
		let offersAreDeclaredFirst: Bool
		/// Whether a library type of the app's module holds what the `Root` would hold.
		let keepsScreensInFeature: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"X\(seed)_"
		}
	}

	/// How many more tiles a probe opens one inside the other: two whole rounds.
	static let stepsOfProbe = 2

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let receivesOnlyIfAvailable = random.percentChance(25)
		// The error needs a `Cart` of the `ProductSearch` and one of the `OfferList`, and a `ProductPage` that makes none.
		var makers = Set<Maker>()
		for maker in Maker.allCases {
			let percent = switch maker {
			case .productSearch, .offerList: 85
			case .productPage, .offerPreview, .offers, .shopScreens: 15
			case .root: 30
			}
			if random.percentChance(percent) {
				makers.insert(maker)
			}
		}
		// Without one of these, the price tags of the first round would have no `Cart`.
		if !receivesOnlyIfAvailable, makers.isDisjoint(with: [.offerList, .offerPreview, .offers, .shopScreens, .root]) {
			makers.insert(.root)
		}
		return Draw(
			seed: seed,
			makers: makers,
			screensOpenSearch: random.element(of: Opening.allCases + [.sendableBuilder]),
			tileOpensOffers: random.element(of: Opening.allCases),
			receivesOnlyIfAvailable: receivesOnlyIfAvailable,
			makersDeclareCartFirst: random.percentChance(50),
			pageIsDeclaredFirst: random.percentChance(50),
			offersAreDeclaredFirst: random.percentChance(50),
			keepsScreensInFeature: random.percentChance(70),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "offers lead round seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	/// The modules of `draw`: `Catalog`, `Shop` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func filling(_ protocolName: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self])"
		}
		func value(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		/// `members` with a `Cart` beside them, if `maker` makes one.
		func members(of maker: Maker, holding members: [Member]) -> [Member] {
			let cart = value("cart", "\(prefix)Cart")
			return draw.makers.contains(maker) ? (draw.makersDeclareCartFirst ? [cart] + members : members + [cart]) : members
		}
		let tile = value("tile", "any \(prefix)ProductTile")
		let page = value("page", "\(prefix)ProductPage")
		let search = value("search", "\(draw.screensOpenSearch.rawValue)<\(prefix)ProductSearch>")
		let catalog = [
			"import SafeDI\n",
			"public protocol \(prefix)ProductTile: Sendable {}\n",
			"public protocol \(prefix)OfferTile: Sendable {}\n",
			declaration(of: "\(prefix)Cart"),
			declaration(of: "\(prefix)ProductPage", members: members(of: .productPage, holding: [tile])),
			declaration(of: "\(prefix)ProductSearch", members: members(of: .productSearch, holding: [tile])),
			declaration(of: "\(prefix)ProductScreens", macro: seam, members: draw.pageIsDeclaredFirst ? [page, search] : [search, page]),
			declaration(of: "\(prefix)OfferList", members: members(of: .offerList, holding: [value("offer", "any \(prefix)OfferTile")])),
			declaration(of: "\(prefix)OfferScreens", macro: seam, members: [value("list", "\(prefix)OfferList")]),
		]
		let offers = value("offers", "\(draw.tileOpensOffers.rawValue)<\(prefix)Offers>")
		let priceTag = value("priceTag", "any \(prefix)PriceTag")
		let shop = [
			"import Catalog\nimport SafeDI\n",
			"public protocol \(prefix)PriceTag: Sendable {}\n",
			declaration(of: "\(prefix)ShopTile", macro: filling("ProductTile"), conformances: ", \(prefix)ProductTile", members: draw.offersAreDeclaredFirst ? [offers, priceTag] : [priceTag, offers]),
			declaration(of: "\(prefix)Offers", members: members(of: .offers, holding: [value("screens", "\(prefix)OfferScreens")])),
			declaration(of: "\(prefix)OfferPreview", macro: filling("OfferTile"), conformances: ", \(prefix)OfferTile", members: members(of: .offerPreview, holding: [value("products", "\(prefix)ProductScreens")])),
			declaration(of: "\(prefix)ShopScreens", macro: seam, members: members(of: .shopScreens, holding: [value("offers", "\(prefix)Offers")])),
		]
		let screens = members(of: .root, holding: [value("screens", "\(prefix)ShopScreens")])
		let app = [
			"import Catalog\nimport SafeDI\nimport Shop\n",
			declaration(of: "\(prefix)CartPriceTag", macro: filling("PriceTag"), conformances: ", \(prefix)PriceTag", members: [
				Member(attribute: draw.receivesOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received", label: "cart", type: "\(prefix)Cart\(draw.receivesOnlyIfAvailable ? "?" : "")"),
			]),
		] + (draw.keepsScreensInFeature ? [
			declaration(of: "\(prefix)ShopFeature", macro: seam, members: screens),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [value("feature", "\(prefix)ShopFeature")]),
		] : [
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: screens),
		])
		return [
			ModuleFixture(name: "Catalog", packageName: "catalogpackage", swiftFileContentByFilePath: ["Catalog.swift": catalog.joined(separator: "\n")]),
			ModuleFixture(name: "Shop", packageName: "shoppackage", swiftFileContentByFilePath: ["Shop.swift": shop.joined(separator: "\n")], dependencies: ["Catalog"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Catalog", "Shop"]),
		]
	}

	/// The probe of `draw`'s graph: the way to the first `CartPriceTag` that holds another `Cart` than the nearest one, if there is one.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		let holder = draw.keepsScreensInFeature ? "root.feature" : "root"
		/// The nearest `Cart` in `maker`'s instance `name`, where `above` is the nearest one above it.
		func cart(of maker: Maker, _ name: String, above: String) -> String {
			draw.makers.contains(maker) ? "\(name).cart" : above
		}
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "carts",
			expression: """
			{ (root: \(prefix)Root) -> String in \
			func tile(_ filled: any \(prefix)ProductTile, _ nearest: \(prefix)Cart?, _ way: String, _ steps: Int) -> String? { let tile = filled as! \(prefix)ShopTile; let held: \(prefix)Cart? = (tile.priceTag as! \(prefix)CartPriceTag).cart; guard held === nearest else { return way + (held == nil ? " holds none" : " holds another") }; return steps > 0 ? offers(tile.offers.instantiate(), nearest, way + ".offers", steps - 1) : nil }; \
			func offers(_ offers: \(prefix)Offers, _ above: \(prefix)Cart?, _ way: String, _ steps: Int) -> String? { let ofOffers: \(prefix)Cart? = \(cart(of: .offers, "offers", above: "above")); let list = offers.screens.list; let ofList: \(prefix)Cart? = \(cart(of: .offerList, "list", above: "ofOffers")); let preview = list.offer as! \(prefix)OfferPreview; let ofPreview: \(prefix)Cart? = \(cart(of: .offerPreview, "preview", above: "ofList")); let page = preview.products.page; let search = preview.products.search.instantiate(); return tile(page.tile, \(cart(of: .productPage, "page", above: "ofPreview")), way + ".page", steps) ?? tile(search.tile, \(cart(of: .productSearch, "search", above: "ofPreview")), way + ".search", steps) }; \
			let ofRoot: \(prefix)Cart? = \(cart(of: .root, holder, above: "nil")); let screens = \(holder).screens; \
			return offers(screens.offers, \(cart(of: .shopScreens, "screens", above: "ofRoot")), "offers", \(stepsOfProbe)) ?? "the nearest everywhere" }(\(prefix)Root())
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
