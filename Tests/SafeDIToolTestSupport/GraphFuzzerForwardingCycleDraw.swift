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

/// A draw of a library type that enters a dependency cycle under a label of its own, where the type it enters at forwards a
/// value and two ways lead around: the shape of a fault where SafeDI refused an app because it took a function to be
/// `@Sendable` at a place where it said nothing of the parameters that function takes.
///
/// `Library` declares `Page`, which forwards a `Ticket` and holds `Panel` and `Sidebar`. Each of those builds `Page` again, and
/// `Panel`, which receives the ticket too, declares a place, `badge`, which only `App` can fill. The library type `Shelf` builds `Page` under the label the two
/// use, or under another, and in some through a type between them. `App` fills `badge` with `LiveBadge`, which receives the
/// ticket. Every type’s name starts with `L<seed>_`, or with `R<seed>_` where the properties are in reverse, so that the
/// comparator compiles many seeds’ apps into one batch.
///
/// The probes read, for the first page and for each page one and two rounds further, that its badge holds the ticket that page
/// was opened with.
///
/// The axes of the shape matrix the draw draws:
/// - The label `Shelf` enters the cycle under, and that of `Sidebar`’s builder: drawn, the cycle’s own and another.
/// - Which builders are `Sendable`: drawn, all, and `Shelf`’s alone.
/// - How `Page` holds `Panel` and `Sidebar`: drawn, each by value and in `LazilyInstantiated`.
/// - How `LiveBadge` receives the ticket: drawn, required and only if available.
/// - A second, plain way into the cycle beside the first: drawn.
/// - Declaration order: every type’s properties as drawn and in reverse.
/// - Two parents: always, `Page` beneath `Sidebar` and `Panel` (seeds 0 to 4), and beneath `Shelf` too in part of the graphs
///   (seeds 0, 1 and 3).
///
/// Cells not drawn, each with its reason:
/// - `Panel` in a `SendableLazilyInstantiated`: SafeDI refuses it, since that function binds no value declared outside it.
/// - `Panel` doesn’t receive the ticket: SafeDI refuses it, since the function that builds `Panel` then takes none.
/// - A ticket that is not `Sendable`: Swift reports what a `@Sendable` closure captures.
/// - The SwiftPM plugin’s integration and a mock: other draws run them, and neither decides what a place is handed.
enum GraphFuzzerForwardingCycleDraw {
	/// "PassItOn" in ASCII.
	static let randomSeedMask: UInt64 = 0x5061737349744F6E

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let isEnteredUnderAnotherLabel: Bool
		let sidebarHasAnotherLabel: Bool
		let isSendableAround: Bool
		let panelIsLazy: Bool
		let sidebarIsLazy: Bool
		let pageDeclaresPanelFirst: Bool
		let badgeReceivesOnlyIfAvailable: Bool
		let isEnteredPlainlyToo: Bool
		let hasTypeBetween: Bool
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			isEnteredUnderAnotherLabel: random.percentChance(75),
			sidebarHasAnotherLabel: random.percentChance(25),
			isSendableAround: random.percentChance(75),
			panelIsLazy: random.percentChance(30),
			sidebarIsLazy: random.percentChance(30),
			pageDeclaresPanelFirst: random.percentChance(50),
			badgeReceivesOnlyIfAvailable: random.percentChance(50),
			isEnteredPlainlyToo: random.percentChance(30),
			hasTypeBetween: random.percentChance(30),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "forwarding cycle seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probes of `draw`’s app.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let panel = ".panel\(draw.panelIsLazy ? ".instance" : "")"
		let rounds = ["\(panel).pageBuilder", ".sidebar\(draw.sidebarIsLazy ? ".instance" : "").\(sidebarLabel(of: draw))"]
		let ways = [[]] + rounds.map { [$0] } + rounds.flatMap { first in rounds.map { [first, $0] } }
		return ([entryLabel(of: draw)] + (draw.isEnteredPlainlyToo ? ["plainPageBuilder"] : [])).flatMap { entry in
			ways.map { way in
				let page = (["\(prefix)Root().shelf\(draw.hasTypeBetween ? ".drawer" : "").\(entry)"] + way).joined(separator: ".instantiate(\(prefix)Ticket())")
				return GraphFuzzerTemplateDraw.ProbePath(
					name: "\(entry)\(way.joined())",
					expression: "{ () -> String in let ticket = \(prefix)Ticket(); let page = \(page).instantiate(ticket); return withExtendedLifetime(page) { (page\(panel).badge as? \(prefix)LiveBadge)?.ticket === ticket } ? \"the page’s ticket\" : \"another ticket\" }()",
					expected: "the page’s ticket",
				)
			}
		}
	}

	/// The modules of `draw`: `Library`, and `App` above it, with every type’s properties in reverse where `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, conformances: String = "", _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: conformances + ", @unchecked Sendable")
		}
		func pageBuilder(_ label: String, isSendable: Bool) -> String {
			"@Instantiated public let \(label): \(isSendable ? "Sendable" : "")Instantiator<\(prefix)Page>"
		}
		func held(_ label: String, _ name: String, isLazy: Bool) -> String {
			"@Instantiated public let \(label): \(isLazy ? "LazilyInstantiated<\(prefix)\(name)>" : "\(prefix)\(name)")"
		}
		let entries = [pageBuilder(entryLabel(of: draw), isSendable: true)] + (draw.isEnteredPlainlyToo ? [pageBuilder("plainPageBuilder", isSendable: false)] : [])
		let children = [held("panel", "Panel", isLazy: draw.panelIsLazy), held("sidebar", "Sidebar", isLazy: draw.sidebarIsLazy)]
		let library = [
			"import SafeDI",
			"public final class \(prefix)Ticket: Sendable {\n    public init() {}\n}",
			"public protocol \(prefix)Badge: AnyObject, Sendable {}",
			type("Page", ["@Forwarded public let ticket: \(prefix)Ticket"] + (draw.pageDeclaresPanelFirst ? children : children.reversed())),
			type("Panel", ["@Received public let ticket: \(prefix)Ticket", pageBuilder("pageBuilder", isSendable: draw.isSendableAround), "@Instantiated public let badge: any \(prefix)Badge"]),
			type("Sidebar", [pageBuilder(sidebarLabel(of: draw), isSendable: draw.isSendableAround)]),
			type("Shelf", isSeam: true, draw.hasTypeBetween ? [held("drawer", "Drawer", isLazy: false)] : entries),
		] + (draw.hasTypeBetween ? [type("Drawer", entries)] : [])
		let app = [
			"import Library\nimport SafeDI",
			type("LiveBadge", conformances: ", \(prefix)Badge", [draw.badgeReceivesOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let ticket: \(prefix)Ticket?" : "@Received public let ticket: \(prefix)Ticket"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badge).self])\n"),
			type("Root", isRoot: true, [held("shelf", "Shelf", isLazy: false)]),
		]
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n\n")]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n\n")], dependencies: ["Library"]),
		]
	}

	private static func entryLabel(of draw: Draw) -> String {
		draw.isEnteredUnderAnotherLabel ? "firstPageBuilder" : "pageBuilder"
	}

	private static func sidebarLabel(of draw: Draw) -> String {
		draw.sidebarHasAnotherLabel ? "nextPageBuilder" : "pageBuilder"
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
