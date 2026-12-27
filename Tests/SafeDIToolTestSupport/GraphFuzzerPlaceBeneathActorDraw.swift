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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a place, filled only if available, that a type in a library's `Sheet`
/// leaves open for the app, where `Sheet` is an actor: Swift 6 lets the generated code hand the actor's initializer only what it
/// surely gives away, so the place gets the app's `Pin` only where that is so.
///
/// Every type's name starts with `T<seed>_`, so that the comparator compiles many seeds' graphs into one batch, in Swift 6.
///
/// What each probe reads: whether the place holds the app's `Pin`, and whether the `Pin` reads the root's ledger, up to three
/// sheets deep.
///
/// The axes of the shape matrix the draw draws:
/// - What `Sheet` is (an actor, a class): drawn, a class once in four.
/// - Where `Sheet` stands: drawn, held by `Page` or in the place of another library's `Frame`, as an instance, lazily or by a
///   builder.
/// - Who leaves the place open: drawn, `Sheet` itself or the `Tab` that fills a place of `Sheet`.
/// - Whether such a `Tab` opens the next sheet: drawn.
/// - What the app's `Pin` reads: drawn, nothing or a ledger that the app's root keeps. A ledger that isn't `Sendable` is drawn
///   where the place stays empty, so that nothing is shared.
/// - Declaration order: drawn, each type's properties as listed or reversed.
/// - Integrations: both are drawn.
/// - Two parents: in part of the graphs. Where the `Tab` opens the next sheet, `Page` or `Frame` builds `Sheet` too.
///
/// Cells not drawn, each with its reason:
/// - An actor that leaves its own place open and stands in `Page`, or in a place of `Frame` that holds an instance or a lazy
///   value: Swift refuses the library's code, as it refuses SafeDI 2.4.6's.
/// - A place that something has to fill: beneath an actor in the place of `Frame`, Swift refuses the library's code, and SafeDI
///   2.4.6 wrote code that no Swift compiles. `GraphFuzzerLibraryActorDraw` draws the actor's own.
/// - An actor and its `Tab` that both leave a place of one type open: one level of the library's holds both places, so Swift
///   refuses an app that shares a value there.
/// - A ledger that isn't `Sendable` where the place gets the `Pin`: `GraphFuzzerLibraryActorDraw.sharingLedger(in:)` draws it.
/// - A mock: it hands the place's value on, and no level.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerPlaceBeneathActorDraw {
	/// "Bnth" in ASCII.
	static let randomSeedMask: UInt64 = 0x426E7468

	/// How `Page`, or the place of `Frame`, holds a `Sheet`.
	enum Holding: CaseIterable, Equatable {
		case value
		case lazy
		case builder
	}

	/// Who leaves the place open that the app's `Pin` fills.
	enum Owner: CaseIterable, Equatable {
		case sheet
		case tab
		/// A `Tab` that opens the next sheet.
		case tabInLoop
	}

	/// The ledger of the app's root that `Pin` reads.
	enum Ledger: CaseIterable, Equatable {
		case sendable
		case notSendable
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let isActor: Bool
		let holding: Holding
		/// Whether `Sheet` stands in the place of `Frame`, and not in `Page` itself.
		let isInPlace: Bool
		let owner: Owner
		/// The ledger that `Pin` reads, or `nil` where it reads none.
		let ledger: Ledger?
		/// Whether `Page`, `Tab` and the root, in this order, declare their properties in reverse.
		let isReversed: [Bool]
		let integration: MultiModuleIntegration

		/// Whether the place stays empty: the actor fills a place of another library, whose carrier can't say that it gives the
		/// actor's level away, and the `Tab` leaves the place open.
		var isPlaceEmpty: Bool {
			isActor && isInPlace && owner != .sheet
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"T\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let isActor = random.percentChance(75)
		let isDrawnInPlace = random.percentChance(60)
		let owner = random.element(of: Owner.allCases)
		// The code of a library that holds an actor whose own place is open isn’t valid Swift, but in the place of another library’s
		// builder.
		let leavesActorsOwnPlaceOpen = isActor && owner == .sheet
		let isInPlace = isDrawnInPlace || leavesActorsOwnPlaceOpen
		let holding = random.element(of: Holding.allCases)
		let isPlaceEmpty = isActor && isInPlace && owner != .sheet
		return Draw(
			seed: seed,
			isActor: isActor,
			holding: leavesActorsOwnPlaceOpen ? .builder : holding,
			isInPlace: isInPlace,
			owner: owner,
			ledger: random.percentChance(30) ? nil : isPlaceEmpty ? random.element(of: Ledger.allCases) : .sendable,
			isReversed: (0..<3).map { _ in random.percentChance(50) },
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place beneath actor seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw), keepsRootIsolation: true)
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(_ declared: String, macro: String = "@Instantiable", isReversed: Bool = false, members: [(attribute: String, label: String, type: String)]) -> String {
			let members = isReversed ? members.reversed() : members
			return """
			\(macro)
			public \(declared) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let libraryMacro = "@Instantiable(generateDependencyTree: true)"
		let sheetInPage = switch draw.holding {
		case .value:
			(attribute: "@Instantiated", label: "sheet", type: "\(prefix)Sheet")
		case .lazy:
			(attribute: "@Instantiated", label: "sheet", type: "LazilyInstantiated<\(prefix)Sheet>")
		case .builder:
			(attribute: "@Instantiated", label: "sheetBuilder", type: "Instantiator<\(prefix)Sheet>")
		}
		let placeOfFrame = switch draw.holding {
		case .value:
			(attribute: "@Instantiated", label: "content", type: "any \(prefix)Content")
		case .lazy:
			(attribute: "@Instantiated", label: "content", type: "LazilyInstantiated<any \(prefix)Content>")
		case .builder:
			(attribute: #"@Instantiated(fulfilledByType: "\#(prefix)Sheet")"#, label: "contentBuilder", type: "ErasedInstantiator<(), any \(prefix)Content>")
		}
		// The probes read the instances of an actor without waiting for it.
		let isolation = draw.isActor ? "nonisolated " : ""
		let badge = (attribute: "@Instantiated(onlyIfAvailable: true)", label: "badge", type: "(any \(prefix)Badge)?")
		let frames = """
		import SafeDI

		public protocol \(prefix)Content {}


		""" + declaration("final class \(prefix)Frame: Instantiable", macro: libraryMacro, members: [placeOfFrame])
		// The libraries' `Badge` promises nothing of a `Pin` that holds a ledger which isn't `Sendable`.
		let sheets = """
		import Frames
		import SafeDI

		public protocol \(prefix)Item: Sendable {}

		public protocol \(prefix)Badge\(draw.ledger == .notSendable ? "" : ": Sendable") {}


		""" + declaration(
			"\(draw.isActor ? "actor" : "final class") \(prefix)Sheet: Instantiable, \(prefix)Content",
			macro: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(prefix)Content).self])",
			members: [draw.owner == .sheet
				? (attribute: badge.attribute + " " + isolation, label: badge.label, type: badge.type)
				: (attribute: #"@Instantiated(fulfilledByType: "\#(prefix)Tab") "# + isolation, label: "item", type: "any \(prefix)Item")],
		)
		let tab = declaration(
			"final class \(prefix)Tab: Instantiable, \(prefix)Item, @unchecked Sendable",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Item).self])",
			isReversed: draw.isReversed[1],
			members: [badge] + (draw.owner == .tabInLoop ? [(attribute: "@Instantiated", label: "sheetBuilder", type: "Instantiator<\(prefix)Sheet>")] : []),
		)
		let social = """
		import Frames
		import SafeDI
		import Sheets

		@Instantiable
		public final class \(prefix)Clock: Instantiable {
		    public init() {}
		}


		""" + (draw.owner == .sheet ? "" : tab + "\n") + declaration(
			"final class \(prefix)Page: Instantiable",
			macro: libraryMacro,
			isReversed: draw.isReversed[0],
			members: [
				(attribute: "@Instantiated", label: "clock", type: "\(prefix)Clock"),
				draw.isInPlace ? (attribute: "@Instantiated", label: "frame", type: "\(prefix)Frame") : sheetInPage,
			],
		)
		let ledger = [(label: "ledger", type: "\(prefix)Ledger")]
		let app = """
		import SafeDI
		import Sheets
		import Social

		@Instantiable
		public final class \(prefix)Ledger: Instantiable\(draw.ledger == .notSendable ? "" : ", Sendable") {
		    public init() {}
		\(draw.ledger == .notSendable ? "    public var entries = 0\n" : "")}


		""" + declaration(
			"final class \(prefix)Pin: Instantiable, \(prefix)Badge\(draw.ledger == .notSendable ? "" : ", @unchecked Sendable")",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badge).self])",
			members: draw.ledger == nil ? [] : ledger.map { (attribute: "@Received", label: $0.label, type: $0.type) },
		) + "\n" + declaration(
			"final class \(prefix)Root: Instantiable",
			macro: "@Instantiable(isRoot: true)",
			isReversed: draw.isReversed[2],
			members: ledger.map { (attribute: "@Instantiated", label: $0.label, type: $0.type) } + [(attribute: "@Instantiated", label: "page", type: "\(prefix)Page")],
		)
		return [
			ModuleFixture(name: "Frames", packageName: "shop", swiftFileContent: [frames]),
			ModuleFixture(name: "Sheets", packageName: "shop", swiftFileContent: [sheets], dependencies: ["Frames"]),
			ModuleFixture(name: "Social", packageName: "shop", swiftFileContent: [social], dependencies: ["Frames", "Sheets"]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [app], dependencies: ["Frames", "Sheets", "Social"]),
		]
	}

	/// The probe of `draw`'s graph.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let label = draw.isInPlace ? "frame.content" : "sheet"
		let held = switch draw.holding {
		case .value:
			label
		case .lazy:
			label + ".instance"
		case .builder:
			label + "Builder.instantiate()"
		}
		let sheet = draw.isInPlace ? "(root.page.\(held) as! \(prefix)Sheet)" : "root.page.\(held)"
		let owner = draw.owner == .sheet ? "" : ".item as! \(prefix)Tab"
		let isPinRight = draw.ledger == nil ? "true" : "pin.ledger === root.ledger"
		let rounds = draw.owner == .tabInLoop ? 3 : 1
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "badges",
			expression: """
			{ () -> String in
			    let root = \(prefix)Root()
			    \(draw.owner == .tabInLoop ? "var" : "let") owner = \(sheet)\(owner)
			    var read = [String]()
			    func readBadge() {
			        read.append((owner.badge as? \(prefix)Pin).map { pin in "\\(\(isPinRight))" } ?? "none")
			    }
			    readBadge()
			    \(draw.owner == .tabInLoop ? "for _ in 1..<\(rounds) {\n        owner = owner.sheetBuilder.instantiate()\(owner)\n        readBadge()\n    }" : "")
			    return read.joined(separator: " ")
			}()
			""",
			expected: Array(repeating: draw.isPlaceEmpty ? "none" : "true", count: rounds).joined(separator: " "),
		)]
	}
}
