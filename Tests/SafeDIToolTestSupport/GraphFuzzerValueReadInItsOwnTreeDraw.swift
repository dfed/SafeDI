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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a loop across libraries that leads through the own tree of a lazy value,
/// where the app fills a place with a type that receives that value only if it’s available. SafeDI once stopped such an app, because
/// each round’s value hides the one before, though the reader gets none of them.
///
/// `Pages`’s library type `Page` has the place `footer`. `Shops`’s library type `Shop` has the place `badge` and holds a lazy `Page`,
/// itself or in an `Inner`. `App` fills the `footer` with a type that opens the `Shop` again, and the `badge` with one that receives
/// the `Page`. `Root` opens the `Shop`, or `Tops`’s library type `Top` that does, and it may hold a `Page` of its own. Every type’s
/// name starts with `D<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// SafeDI may refuse a graph, but never build one whose badge reads another `Page` than in one module.
/// What the probe reads: which `Page` the badge of each of the first three shops holds. That’s the one of the same `Shop`, the root’s
/// for a shop that stands in no page’s tree, and none beneath a `Page` that isn’t made yet.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, for the properties of each type.
/// - Wrappers: drawn for the page, and for each way to the `Shop`.
/// - Who holds the page: `Shop` or `Inner`, and `Root` or `Top` as well.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A badge that requires the page: no page is there beneath its own tree, so such a graph is rightly refused.
/// - A page held through an instantiator: the builder is there in the tree it builds, so nothing is hidden.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValueReadInItsOwnTreeDraw {
	/// "OwnTree" in ASCII.
	static let randomSeedMask: UInt64 = 0x4F776E54726565

	/// How a type opens the `Shop`.
	enum Holding: String, CaseIterable {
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

	enum Property: Equatable {
		case page
		case receivedPage
		/// A child that is held as itself.
		case child(label: String, type: String)
		case shop(Holding)
		/// A place, and the type that fills it.
		case place(label: String, protocolName: String, type: String)
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// `LazilyInstantiated` or `SendableLazilyInstantiated`.
		let pageWrapper: String
		/// The properties of each type in its declaration order, by the type's name without its prefix.
		let propertiesByType: [String: [Property]]
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"D\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		var propertiesByType = [String: [Property]]()
		/// The type's properties in a drawn order.
		func declare(_ type: String, _ properties: [Property]) {
			var ordered = [Property]()
			for property in properties {
				ordered.insert(property, at: random.integer(in: 0...ordered.count))
			}
			propertiesByType[type] = ordered
		}
		let badge = Property.place(label: "badge", protocolName: "Badge", type: "AppBadge")
		declare("Page", [.place(label: "footer", protocolName: "Footer", type: "AppFooter")])
		if random.percentChance(75) {
			declare("Inner", [.page])
			declare("Shop", [badge, .child(label: "inner", type: "Inner")])
		} else {
			declare("Shop", [badge, .page])
		}
		declare("AppBadge", [.receivedPage])
		declare("AppFooter", [.shop(random.element(of: [.builder, .sendableBuilder]))])
		let openedShop = Property.shop(random.element(of: Holding.allCases))
		if random.percentChance(60) {
			declare("Top", [openedShop] + (random.percentChance(20) ? [.page] : []))
			declare("Root", [.child(label: "top", type: "Top")] + (random.percentChance(40) ? [.page] : []))
		} else {
			declare("Root", [openedShop] + (random.percentChance(40) ? [.page] : []))
		}
		return Draw(
			seed: seed,
			pageWrapper: random.percentChance(50) ? "LazilyInstantiated" : "SendableLazilyInstantiated",
			propertiesByType: propertiesByType,
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "value read in its own tree seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	/// The modules of `draw`, each above those before it and in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func type(_ name: String, macro: String = "@Instantiable") -> String {
			declaration(of: name, macro: macro, draw: draw)
		}
		func filling(_ protocolName: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self])"
		}
		let contents: [(name: String, declarations: [String])] = [
			("Pages", ["public protocol \(prefix)Badge: Sendable {}\n", "public protocol \(prefix)Footer: Sendable {}\n", type("Page", macro: seam)]),
			("Shops", (draw.propertiesByType["Inner"] == nil ? [] : [type("Inner")]) + [type("Shop", macro: seam)]),
		] + (draw.propertiesByType["Top"] == nil ? [] : [("Tops", [type("Top", macro: seam)])]) + [
			("App", [type("AppBadge", macro: filling("Badge")), type("AppFooter", macro: filling("Footer")), type("Root", macro: "@Instantiable(isRoot: true)")]),
		]
		return contents.enumerated().map { index, module in
			let dependencies = contents.prefix(index).map(\.name)
			return ModuleFixture(
				name: module.name,
				packageName: "\(module.name.lowercased())package",
				swiftFileContentByFilePath: ["\(module.name).swift": ((dependencies + ["SafeDI"]).map { "import \($0)\n" }.joined() + "\n") + module.declarations.joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}

	/// Which `Page` a type beneath reads.
	private enum NearestPage {
		case none
		/// The constant that holds the lazy page.
		case made(String)
		case beingMade
	}

	/// The probe of `draw`'s graph: whether the badge of each of the first three shops holds the page that it holds in one module.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		var answers = [String]()
		var expected = [String]()
		/// - Parameters:
		///   - steps: What the way opened so far, one constant for each object.
		///   - nearestPage: The nearest `Page` declared on the way.
		func walk(_ type: String, _ steps: [String], _ nearestPage: NearestPage, shopsLeft: Int) {
			let object = "o\(steps.count - 1)"
			let properties = draw.propertiesByType[type] ?? []
			let nearestPage = properties.contains(.page) ? NearestPage.made("\(object).page") : nearestPage
			for property in properties {
				switch property {
				case .receivedPage:
					let nearest: String? = switch nearestPage {
					case .none, .beingMade: nil
					case let .made(page): page
					}
					answers.append("{ \(steps.joined(separator: "; ")); return answer(\(object).page?.instance, \(nearest.map { "\($0).instance" } ?? "nil")) }()")
					expected.append(nearest == nil ? "none" : "nearest")
				case .page:
					walk("Page", steps + ["let o\(steps.count) = \(object).page.instance"], .beingMade, shopsLeft: shopsLeft)
				case let .child(label, child):
					walk(child, steps + ["let o\(steps.count) = \(object).\(label)"], nearestPage, shopsLeft: shopsLeft)
				case let .shop(holding):
					guard shopsLeft > 0 else { continue }
					walk("Shop", steps + ["let o\(steps.count) = \(object).shop\(holding.access)"], nearestPage, shopsLeft: shopsLeft - 1)
				case let .place(label, _, filling):
					walk(filling, steps + ["let o\(steps.count) = \(object).\(label) as! \(prefix)\(filling)"], nearestPage, shopsLeft: shopsLeft)
				}
			}
		}
		walk("Root", ["let o0 = root"], .none, shopsLeft: 3)
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "pages",
			expression: """
			{ (root: \(prefix)Root) -> String in func answer(_ page: \(prefix)Page?, _ nearest: \(prefix)Page?) -> String { guard let page else { return "none" }; return page === nearest ? "nearest" : "another" }; var answers = [String](); \(answers.map { "answers.append(\($0))" }.joined(separator: "; ")); return answers.joined(separator: ", ") }(\(prefix)Root())
			""",
			expected: expected.joined(separator: ", "),
		)
	}

	private static func declaration(of name: String, macro: String, draw: Draw) -> String {
		let prefix = draw.typePrefix
		let members = (draw.propertiesByType[name] ?? []).map { property -> (attribute: String, label: String, type: String) in
			switch property {
			case .page: ("@Instantiated", "page", "\(draw.pageWrapper)<\(prefix)Page>")
			case .receivedPage: ("@Received(onlyIfAvailable: true)", "page", "\(draw.pageWrapper)<\(prefix)Page>?")
			case let .child(label, type): ("@Instantiated", label, "\(prefix)\(type)")
			case let .shop(holding): ("@Instantiated", "shop", holding.type(of: "\(prefix)Shop"))
			case let .place(label, protocolName, _): ("@Instantiated", label, "any \(prefix)\(protocolName)")
			}
		}
		let conformance = ["AppBadge": ", \(prefix)Badge", "AppFooter": ", \(prefix)Footer"][name] ?? ""
		return """
		\(macro)
		public final class \(prefix)\(name): Instantiable, @unchecked Sendable\(conformance) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
