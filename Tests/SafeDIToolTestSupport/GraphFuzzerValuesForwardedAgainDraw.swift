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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that forwards several values and opens other library
/// types that are each forwarded some of them again, the shape of a fault where two calls that hand on different values shared
/// one struct of a level's values, so that the library's code didn't compile in one property order.
///
/// `Feature`'s seam `Page` forwards two to ten values, below and above the eight that a level hands on one by one
/// (`SeamCarrierValues.maximumPositionalValues`). It opens two to four seams `Panel0`, `Panel1`, … of the same module. Each
/// is forwarded a set of the page's values again and has a place, which `App`'s `Reader0`, `Reader1`, … fills. A reader
/// receives every value. Every type's name starts with `F<seed>_`, so that the comparator compiles many seeds' graphs into one
/// batch.
///
/// What each probe reads: whether the reader of a panel holds the panel's own values where the panel is forwarded them again,
/// and else the values of the page that opens it, for two pages.
///
/// The axes of the shape matrix the draw draws:
/// - How many values `Page` forwards, and which of them each panel is forwarded again (one, some or all): drawn.
/// - Whether `Page` binds nine instances of its own before a place of its own, so that its level is cut into structs whatever it
///   forwards: drawn.
/// - Whether `Page` holds a panel in a plain or a `Sendable` builder: drawn, for each panel.
/// - Whether a panel builds the page again: drawn, for the first panel.
/// - Declaration order: drawn, the properties of `Page` and of the panels as listed or reversed.
/// - Integrations: both are drawn.
/// - Two parents: in part of the graphs. Where the first panel builds the page again, `Root` builds `Page` too.
///
/// Cells not drawn, each with its reason:
/// - A place held lazily or in a builder, or filled only if available: `GraphFuzzerLibraryActorDraw` and
///   `GraphFuzzerValueHandedOnDraw` draw them; which values a call hands on doesn't depend on it.
/// - A panel of another module, or a panel that fills a place: `GraphFuzzerValueHandedOnDraw` and
///   `GraphFuzzerFillFilledItselfDraw` draw them.
/// - A value that isn't `Sendable`: Swift refuses it beside a `Sendable` builder, whatever is handed on.
/// - A panel that is an actor: `GraphFuzzerLibraryActorDraw` draws one, and Swift refuses the library where the panel is
///   forwarded every value again, as it refuses SafeDI 2.4.6's.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValuesForwardedAgainDraw {
	/// "Fwag" in ASCII.
	static let randomSeedMask: UInt64 = 0x46776167

	/// A library type that `Page` opens.
	struct Panel: Equatable {
		/// Which of the page's values the panel is forwarded again, in the page's order.
		let forwarded: [Int]
		let isInSendableBuilder: Bool
		let isReversed: Bool
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let valueCount: Int
		let panels: [Panel]
		/// Whether `Page` binds nine instances before a place of its own.
		let bindsInstancesBeforePlace: Bool
		/// Whether the first panel builds the page again.
		let isPageBuiltAgain: Bool
		let isPageReversed: Bool
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"F\(seed)_"
		}

		/// Whether two panels are forwarded different values again, as many each: the shape of the fault.
		var haveCallsOfOneLength: Bool {
			panels.indices.contains { index in
				panels[..<index].contains { $0.forwarded.count == panels[index].forwarded.count && $0.forwarded != panels[index].forwarded }
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let valueCount = random.element(of: Array(2...10))
		// Half the graphs forward one value to each panel, so that two calls leave out as many.
		let forwardsOneEach = random.percentChance(50)
		let panels = (0..<random.element(of: Array(2...4))).map { _ in
			let count = forwardsOneEach ? 1 : random.element(of: Array(1...valueCount))
			var left = Array(0..<valueCount)
			let forwarded = (0..<count).map { _ in left.remove(at: random.element(of: Array(left.indices))) }.sorted()
			return Panel(forwarded: forwarded, isInSendableBuilder: random.percentChance(30), isReversed: random.percentChance(50))
		}
		return Draw(
			seed: seed,
			valueCount: valueCount,
			panels: panels,
			bindsInstancesBeforePlace: random.percentChance(50),
			isPageBuiltAgain: random.percentChance(30),
			isPageReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "values forwarded again seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		typealias Member = (macro: String, label: String, type: String)
		let prefix = draw.typePrefix
		func declaration(_ name: String, macro: String, conformance: String = "", isReversed: Bool = false, members: [Member]) -> String {
			let members = isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(name): Instantiable\(conformance) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(members.map { "    \($0.macro) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			"""
		}
		func value(_ macro: String) -> (_ index: Int) -> Member {
			{ (macro, "value\($0)", "\(prefix)Value\($0)") }
		}
		let library = "@Instantiable(generateDependencyTree: true)"
		let instances = draw.bindsInstancesBeforePlace ? (0..<9).map { "Tool\($0)" } : []
		var feature = ["import SafeDI"]
		for name in (0..<draw.valueCount).map({ "Value\($0)" }) + instances {
			feature.append("@Instantiable\npublic final class \(prefix)\(name): Instantiable, Sendable {\n    public init() {}\n}")
		}
		var pageMembers: [Member] = (0..<draw.valueCount).map(value("@Forwarded"))
		pageMembers += instances.map { ("@Instantiated", $0.lowercased(), "\(prefix)\($0)") }
		for (index, panel) in draw.panels.enumerated() {
			var members: [Member] = panel.forwarded.map(value("@Forwarded"))
			members.append(("@Instantiated", "place", "any \(prefix)Place\(index)"))
			if index == 0, draw.isPageBuiltAgain {
				members.append(("@Instantiated", "pageBuilder", "Instantiator<\(prefix)Page>"))
			}
			feature.append("public protocol \(prefix)Place\(index): Sendable {}")
			feature.append(declaration("Panel\(index)", macro: library, isReversed: panel.isReversed, members: members))
			pageMembers.append(("@Instantiated", "panel\(index)Builder", "\(panel.isInSendableBuilder ? "SendableInstantiator" : "Instantiator")<\(prefix)Panel\(index)>"))
		}
		if draw.bindsInstancesBeforePlace {
			pageMembers.append(("@Instantiated", "place", "any \(prefix)Place0"))
		}
		feature.append(declaration("Page", macro: library, isReversed: draw.isPageReversed, members: pageMembers))
		var app = ["import Feature\nimport SafeDI"]
		for index in draw.panels.indices {
			app.append(declaration(
				"Reader\(index)",
				macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Place\(index)).self])",
				conformance: ", \(prefix)Place\(index)",
				members: (0..<draw.valueCount).map(value("@Received")),
			))
		}
		app.append(declaration("Root", macro: "@Instantiable(isRoot: true)", members: [("@Instantiated", "pageBuilder", "Instantiator<\(prefix)Page>")]))
		return [
			ModuleFixture(name: "Feature", packageName: "shop", swiftFileContent: [feature.joined(separator: "\n\n")]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [app.joined(separator: "\n\n")], dependencies: ["Feature"]),
		]
	}

	/// A probe for each panel of `draw`'s graph.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		/// The argument of a builder that forwards the values `indices`, each read from the array `values`.
		func argument(_ indices: [Int], isReversed: Bool, from values: String) -> String {
			let indices = isReversed ? indices.reversed() : indices
			func read(_ index: Int) -> String {
				"\(values)[\(index)] as! \(prefix)Value\(index)"
			}
			return indices.count == 1 ? indices.map(read).joined() : "(\(indices.map { "value\($0): \(read($0))" }.joined(separator: ", ")))"
		}
		func values() -> String {
			"[\((0..<draw.valueCount).map { "\(prefix)Value\($0)()" }.joined(separator: ", "))] as [AnyObject]"
		}
		return draw.panels.enumerated().map { index, panel in
			GraphFuzzerTemplateDraw.ProbePath(
				name: "panel\(index).values",
				expression: """
				{ () -> String in
				    let root = \(prefix)Root()
				    var read = [Bool]()
				    for _ in 0..<2 {
				        let (ofPage, ofPanel) = (\(values()), \(values()))
				        let page = root.pageBuilder.instantiate(\(argument(Array(0..<draw.valueCount), isReversed: draw.isPageReversed, from: "ofPage")))
				        let reader = page.panel\(index)Builder.instantiate(\(argument(panel.forwarded, isReversed: panel.isReversed, from: "ofPanel"))).place as! \(prefix)Reader\(index)
				\((0..<draw.valueCount).map { "        read.append(reader.value\($0) === \(panel.forwarded.contains($0) ? "ofPanel" : "ofPage")[\($0)])" }.joined(separator: "\n"))
				    }
				    return read.description
				}()
				""",
				expected: Array(repeating: true, count: 2 * draw.valueCount).description,
			)
		}
	}
}
