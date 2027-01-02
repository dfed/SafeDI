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

/// A draw of a library type that enters a dependency cycle at one or two of its types, where the cycle goes through what fills
/// another library’s place: the shape of a fault where the library’s code built a type of the cycle in one order and its
/// published values said another, so that SafeDI refused the app in one property order.
///
/// `Base` declares the library type `Frame`, whose place `contentBuilder` `Library` fills with `Page`. `Page` declares a place
/// of its own, `badge`, which only `App` can fill, beside a builder of `Frame`, which leads back to `Page`. The library type
/// `Shelf` enters the cycle in one to three ways (`Entry`). In some, `Frame` declares a second place, which `Sidebar` fills: it
/// builds `Frame` again, and receives `badge` in some. `App` fills `badge` with `LiveBadge`, which receives `Page`’s builder of
/// `Frame` in some. Every type’s name starts with `L<seed>_`, or with `R<seed>_` where the properties are in reverse, so that
/// the comparator compiles many seeds’ apps into one batch.
///
/// The probes read, for the first page beyond each entry and for the one a round further, that it holds a badge of its own,
/// that the badge holds the builder where it receives one, and that a sidebar beside the page a round further holds the badge
/// of the page it was opened from.
///
/// The axes of the shape matrix the draw draws:
/// - Where `Shelf` enters the cycle: drawn, at `Page`, at `Frame` and at both, in any order, `Frame` in three forms.
/// - What the place’s neighbor reads: drawn, `LiveBadge` receives the builder beside its place or nothing.
/// - Which type further around the cycle reads the place: drawn, none and `Sidebar`.
/// - Declaration order: every type’s properties as drawn and in reverse.
/// - Two parents: drawn, `Page` beneath `Shelf` and `Frame` (seeds 0, 1 and 2), `Frame` beneath `Page` and `Shelf` (seeds 1, 3
///   and 4) or `Sidebar` too (seeds 6, 8 and 19).
///
/// Cells not drawn, each with its reason:
/// - `LiveBadge` receives the builder and `Sidebar` the badge: each then waits on the other, and which one goes without
///   follows the property order, so no value is the right one.
/// - `LiveBadge` receives the builder and `Shelf` enters the cycle at `Page` alone: `Page` then keeps the two as declared, and
///   SafeDI refuses the app where the badge comes first.
/// - A `Sendable` way around the cycle: `GraphFuzzerLibraryCycleEntriesDraw` draws those.
/// - A cycle through no fill, which keeps its declared order: `GraphFuzzerLibraryCycleEntriesDraw` draws those.
/// - The SwiftPM plugin’s integration and a mock: other draws run them, and neither decides this order.
enum GraphFuzzerCycleThroughFillDraw {
	/// "WayBack!" in ASCII.
	static let randomSeedMask: UInt64 = 0x5761794261636B21

	/// A way `Shelf` enters the cycle.
	enum Entry: CaseIterable, Equatable {
		case pageBuilder
		case frameBuilder
		case lazyFrame
		case frame
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The entries in the order `Shelf` declares them.
		let entries: [Entry]
		let pageDeclaresBadgeFirst: Bool
		let badgeReceivesBuilder: Bool
		/// `nil` where there is no `Sidebar`; otherwise whether it receives the badge.
		let sidebarReceivesBadge: Bool?
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		var entries = [Entry]()
		if random.percentChance(80) {
			entries.append(.pageBuilder)
		}
		if entries.isEmpty || random.percentChance(75) {
			entries.append(random.element(of: [Entry.frameBuilder, .lazyFrame, .frame]))
		}
		// Where `Shelf` enters the cycle at `Page` alone, `Page` keeps the badge and the builder as declared.
		let badgeReceivesBuilder = random.percentChance(65) && entries != [.pageBuilder]
		return Draw(
			seed: seed,
			entries: random.percentChance(50) ? entries : entries.reversed(),
			pageDeclaresBadgeFirst: random.percentChance(50),
			badgeReceivesBuilder: badgeReceivesBuilder,
			sidebarReceivesBadge: random.percentChance(50) ? !badgeReceivesBuilder && random.percentChance(70) : nil,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "cycle through fill seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probes of `draw`’s app.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let content = ".contentBuilder.instantiate() as! \(prefix)Page"
		let badge = "badge as! \(prefix)LiveBadge"
		return draw.entries.flatMap { entry in
			let first = switch entry {
			case .pageBuilder:
				"shelf.pageBuilder.instantiate()"
			case .frameBuilder:
				"(shelf.frameBuilder.instantiate()\(content))"
			case .lazyFrame:
				"(shelf.lazyFrame.instance\(content))"
			case .frame:
				"(shelf.frame\(content))"
			}
			let checks = ["first.badge != nil && next.badge != nil && first.badge !== next.badge"]
				+ (draw.badgeReceivesBuilder ? ["(first.\(badge)).frameBuilder != nil && (next.\(badge)).frameBuilder != nil"] : [])
				+ (draw.sidebarReceivesBadge == true ? ["(frame.panelBuilder.instantiate() as! \(prefix)Sidebar).badge === first.badge"] : [])
			return checks.enumerated().map { index, check in
				GraphFuzzerTemplateDraw.ProbePath(
					name: "check \(index) beyond \(entry)",
					expression: "{ () -> String in let shelf = \(prefix)Root().shelf; let first = \(first); let frame = first.frameBuilder.instantiate(); let next = frame\(content); return withExtendedLifetime((first, next)) { \(check) } ? \"right\" : \"wrong\" }()",
					expected: "right",
				)
			}
		}
	}

	/// The modules of `draw`: `Base`, `Library` above it, and `App` above both, with every type’s properties in reverse where
	/// `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, conformances: String = "", _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: conformances)
		}
		let badge = "@Instantiated(onlyIfAvailable: true) public let badge: (any \(prefix)Badge)?"
		let frameBuilder = "@Instantiated public let frameBuilder: Instantiator<\(prefix)Frame>"
		let base = [
			"import SafeDI",
			"public protocol \(prefix)Badge: AnyObject {}",
			"public protocol \(prefix)Content: AnyObject {}",
			"public protocol \(prefix)Panel: AnyObject {}",
			type("Frame", isSeam: true, (draw.sidebarReceivesBadge == nil ? [] : [
				"@Instantiated(fulfilledByType: \"\(prefix)Sidebar\") public let panelBuilder: ErasedInstantiator<(), any \(prefix)Panel>",
			]) + ["@Instantiated(fulfilledByType: \"\(prefix)Page\") public let contentBuilder: ErasedInstantiator<(), any \(prefix)Content>"]),
		]
		let entries = draw.entries.map { entry in
			switch entry {
			case .pageBuilder:
				"@Instantiated public let pageBuilder: Instantiator<\(prefix)Page>"
			case .frameBuilder:
				frameBuilder
			case .lazyFrame:
				"@Instantiated public let lazyFrame: LazilyInstantiated<\(prefix)Frame>"
			case .frame:
				"@Instantiated public let frame: \(prefix)Frame"
			}
		}
		let library = [
			"import Base\nimport SafeDI",
			type("Shelf", isSeam: true, entries),
			type("Page", conformances: ", \(prefix)Content", draw.pageDeclaresBadgeFirst ? [badge, frameBuilder] : [frameBuilder, badge]),
		] + (draw.sidebarReceivesBadge.map { receivesBadge in
			[type("Sidebar", conformances: ", \(prefix)Panel", (receivesBadge ? ["@Received(onlyIfAvailable: true) public let badge: (any \(prefix)Badge)?"] : []) + [frameBuilder])]
		} ?? [])
		let app = [
			"import Base\nimport Library\nimport SafeDI",
			type("LiveBadge", conformances: ", \(prefix)Badge", draw.badgeReceivesBuilder ? ["@Received(onlyIfAvailable: true) public let frameBuilder: Instantiator<\(prefix)Frame>?"] : [])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badge).self])\n"),
			type("Root", isRoot: true, ["@Instantiated public let shelf: \(prefix)Shelf"]),
		]
		return [
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContentByFilePath: ["Base.swift": base.joined(separator: "\n\n")]),
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n\n")], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n\n")], dependencies: ["Base", "Library"]),
		]
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
