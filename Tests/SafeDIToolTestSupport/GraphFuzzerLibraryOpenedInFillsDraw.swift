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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type opened again inside the fills of another library
/// type's places, with a label declared between the two calls that a fill of the first reads: the shape of a fault where
/// SafeDI built the app and the fill got the value from further out.
///
/// `Relay`, in `Library`, has a dependency tree of its own and holds `Stand`, which holds `Page`, and the place `c`. `Page`
/// has a tree of its own too, with the places `a` and `b`. In `App`, `FillA` and `FillB` open `Relay` again or don't,
/// `FillC` reads `token`, and `Root` declares `token` and holds `Page` and `Relay`. `Stand` declares `token` too or doesn't.
/// Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// Where `Stand` declares the label and a fill of `Page` opens `Relay` again, `Relay` passes the fills on as the app gave
/// them, so none can hand `FillC` the value of `Stand`: the tool refuses the graph and names the label. In every other graph
/// each probe reads `Root`'s value: `FillC` beneath `Root`'s `Relay`, and beneath the `Relay` that each fill opens.
///
/// The axes of the shape matrix the draw draws:
/// - Which of the two fills open `Relay` again, and through which builder: drawn, each apart.
/// - Declaration order: drawn, `Page`'s, `Stand`'s, `Relay`'s and `Root`'s properties as listed or reversed.
/// - Optional or only if available: the place `c`, drawn. A required and an only-if-available read of `token`, drawn.
/// - The type's own property versus the tree's: `Stand`'s `token` beside `Root`'s, drawn.
/// - Integrations: both are drawn.
/// - A type under two parents: `Page` in each graph, which `Root` and `Stand` hold.
///
/// Cells not drawn, each with its reason:
/// - `Relay` held lazily by a fill: the tool refuses a loop that no builder closes.
/// - The module boundary: the fault needs the calls in the library and the fills in the app.
/// - Spellings of the label's type: the tool finds the declaration by its label.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerLibraryOpenedInFillsDrawTests`), with its other
/// tests in less than 60 s of processor time in a debug build.
enum GraphFuzzerLibraryOpenedInFillsDraw {
	/// "OpnFills" in ASCII.
	static let randomSeedMask: UInt64 = 0x4F706E46696C6C73

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How each of `Page`'s fills opens `Relay` again, or `nil` where it doesn't.
		let openingInA: GraphFuzzerDrawnType.Opening?
		let openingInB: GraphFuzzerDrawnType.Opening?
		let standDeclaresToken: Bool
		let placeIsOnlyIfAvailable: Bool
		let readIsOnlyIfAvailable: Bool
		let pagesPropertiesAreReversed: Bool
		let standsPropertiesAreReversed: Bool
		let relaysPropertiesAreReversed: Bool
		let rootsPropertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// Whether the tool has to refuse the graph.
		var isRefused: Bool {
			standDeclaresToken && (openingInA != nil || openingInB != nil)
		}

		/// Whether the draw is of the fault's own shape, in which both fills open `Relay` again.
		var isTheFixShape: Bool {
			standDeclaresToken && openingInA != nil && openingInB != nil
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			openingInA: random.percentChance(75) ? random.element(of: GraphFuzzerDrawnType.Opening.endingALoop) : nil,
			openingInB: random.percentChance(75) ? random.element(of: GraphFuzzerDrawnType.Opening.endingALoop) : nil,
			standDeclaresToken: random.percentChance(50),
			placeIsOnlyIfAvailable: random.percentChance(30),
			readIsOnlyIfAvailable: random.percentChance(30),
			pagesPropertiesAreReversed: random.percentChance(50),
			standsPropertiesAreReversed: random.percentChance(50),
			relaysPropertiesAreReversed: random.percentChance(50),
			rootsPropertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "library opened in fills seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each after those it depends on, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, _ role: GraphFuzzerDrawnType.Role = .plain, fulfilling fulfilled: String? = nil, isReversed: Bool = false, _ properties: [GraphFuzzerDrawnType.Property?] = []) -> String {
			let properties = properties.compactMap(\.self)
			return GraphFuzzerDrawnType(name: "\(prefix)\(name)", role: role, fulfilled: fulfilled.map { "\(prefix)\($0)" }, properties: isReversed ? properties.reversed() : properties).source
		}
		let token = GraphFuzzerDrawnType.Property.instantiated("token", "\(prefix)Token")
		let page = GraphFuzzerDrawnType.Property.instantiated("page", "\(prefix)Page")
		return [
			GraphFuzzerDrawnType.module("Library", ["A", "B", "C"].map { "public protocol \(prefix)\($0): AnyObject, Sendable {}\n" } + [
				type("Token"),
				type("Page", .library, isReversed: draw.pagesPropertiesAreReversed, [.instantiated("a", "any \(prefix)A"), .instantiated("b", "any \(prefix)B")]),
				type("Stand", isReversed: draw.standsPropertiesAreReversed, [page, draw.standDeclaresToken ? token : nil]),
				type("Relay", .library, isReversed: draw.relaysPropertiesAreReversed, [
					.instantiated("stand", "\(prefix)Stand"),
					draw.placeIsOnlyIfAvailable ? .instantiatedOnlyIfAvailable("c", "(any \(prefix)C)?") : .instantiated("c", "any \(prefix)C"),
				]),
			]),
			GraphFuzzerDrawnType.module("App", [
				type("FillA", fulfilling: "A", [draw.openingInA?.property("relay", "\(prefix)Relay")]),
				type("FillB", fulfilling: "B", [draw.openingInB?.property("relay", "\(prefix)Relay")]),
				type("FillC", fulfilling: "C", [draw.readIsOnlyIfAvailable ? .receivedOnlyIfAvailable("token", "\(prefix)Token?") : .received("token", "\(prefix)Token")]),
				type("Root", .root, isReversed: draw.rootsPropertiesAreReversed, [token, page, .instantiated("relay", "\(prefix)Relay")]),
			], dependencies: ["Library"]),
		]
	}

	/// The probes of `draw`'s graph: whose `token` each `FillC` reads.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		var relays = [("Root’s relay", "root.relay")]
		for (label, opening) in [("a", draw.openingInA), ("b", draw.openingInB)] {
			guard let opening else { continue }
			let fill = "\(prefix)Fill\(label.uppercased())"
			relays.append(("relay in \(label) of Root’s page", "(root.page.\(label) as! \(fill))\(opening.step("relay"))"))
			relays.append(("relay in \(label) of Stand’s page", "(root.relay.stand.page.\(label) as! \(fill))\(opening.step("relay"))"))
		}
		return relays.map { name, relay in
			GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ () -> String in let root = \(prefix)Root(); let relay = \(relay); let read: \(prefix)Token? = (relay.c as! \(prefix)FillC).token; return withExtendedLifetime((root, relay)) { read.map { $0 === root.token ? \"Root\" : \"another\" } ?? \"nil\" } }()",
				expected: "Root",
			)
		}
	}
}
