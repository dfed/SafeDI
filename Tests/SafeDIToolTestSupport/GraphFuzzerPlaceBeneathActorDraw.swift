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
/// surely gives away, and the place gets the app's `Pin` all the same.
///
/// Every type's name starts with `T<seed>_`, so that the comparator compiles many seeds' graphs into one batch, in Swift 6.
///
/// What each probe reads: whether the place holds the app's `Pin`, and whether the `Pin` reads the root's ledger, up to three
/// sheets deep, or whether the place stays empty where the app has no `Pin`.
///
/// The axes of the shape matrix the draw draws:
/// - What `Sheet` is (an actor, a class): drawn, a class once in four.
/// - Where `Sheet` stands: drawn, held by `Page`, in the place of another library's `Frame`, or held by a `Desk` that fills that
///   place or the place of a further library’s `Shelf` that fills it, as an instance, lazily or by a builder.
/// - Who leaves the place open: drawn, `Sheet` itself or the `Tab` that fills a place of `Sheet`.
/// - Whether such a `Tab` opens the next sheet, and by which builder: drawn, a plain one or a `Sendable` one.
/// - What the app's `Pin` reads: drawn, nothing or a ledger that the app's root keeps. A ledger that isn't `Sendable` is drawn
///   where `Sheet` is a class.
/// - Whether the app has a `Pin`: drawn, evenly.
/// - Libraries between `Page` and the app: drawn, none or two. Each of the two lists only the library it imports, so with
///   `.moduleInfo` the upper one doesn't know that `Sheet` is an actor, whose level it makes where a place stays empty.
/// - Declaration order: drawn, each type's properties as listed or reversed.
/// - Integrations: both are drawn.
/// - Two parents: in part of the graphs. Where the `Tab` opens the next sheet, `Page` or `Frame` builds `Sheet` too.
///
/// Cells not drawn, each with its reason:
/// - An actor that leaves its own place open and stands in `Page`: Swift refuses the library's code, as it refuses SafeDI
///   2.4.6's.
/// - A place that something has to fill: `GraphFuzzerLibraryActorDraw` draws the actor's own.
/// - An actor and its `Tab` that both leave a place of one type open: one level of the library's holds both places, so Swift
///   refuses an app that shares a value there.
/// - A ledger that isn't `Sendable` where `Tab` opens the next sheet by a `Sendable` builder: Swift refuses the app, whose
///   `@Sendable` function captures the ledger.
/// - A ledger that isn't `Sendable` beneath an actor: Swift refuses the app, which `GraphFuzzerLibraryActorDraw.sharingLedger(in:)`
///   draws.
/// - A mock: it hands the place's value on, and no level.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerPlaceBeneathActorDraw {
	/// "Bnth" in ASCII.
	static let randomSeedMask: UInt64 = 0x426E7468

	/// Where a `Sheet` stands.
	enum Standing: CaseIterable, Equatable {
		/// `Page` holds it.
		case page
		/// It fills the place of `Frame`.
		case place
		/// A class that fills the place of `Frame` holds it.
		case desk
		/// A class that fills the place of a further library’s type, which fills the place of `Frame`, holds it.
		case deskOnShelf
	}

	/// How `Page`, `Desk` or the place of `Frame` holds a `Sheet`.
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
		let standing: Standing
		let owner: Owner
		/// The ledger that `Pin` reads, or `nil` where it reads none.
		let ledger: Ledger?
		/// Whether the app has a `Pin` for the place, which stays empty otherwise.
		let hasPin: Bool
		/// Whether the app builds `Page` through `Street` and `City`, each in a library of its own.
		let isPageInFurtherLibraries: Bool
		/// Whether `Page`, `Tab` and the root, in this order, declare their properties in reverse.
		let isReversed: [Bool]
		let integration: MultiModuleIntegration
		/// Whether the `Tab` that opens the next sheet does so by a `Sendable` builder.
		let opensNextSheetInSendableFunction: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"T\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let isActor = random.percentChance(75)
		let drawnStanding = random.element(of: Standing.allCases)
		let owner = random.element(of: Owner.allCases)
		// The code of a library that holds an actor whose own place is open isn’t valid Swift, but in the place of another library.
		let leavesActorsOwnPlaceOpen = isActor && owner == .sheet
		let standing = leavesActorsOwnPlaceOpen && drawnStanding == .page ? .place : drawnStanding
		let holding = random.element(of: Holding.allCases)
		let ledger: Ledger? = random.percentChance(30) ? nil : isActor ? .sendable : random.element(of: Ledger.allCases)
		let isReversed = (0..<3).map { _ in random.percentChance(50) }
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		return Draw(
			seed: seed,
			isActor: isActor,
			holding: holding,
			standing: standing,
			owner: owner,
			ledger: ledger,
			hasPin: random.percentChance(50),
			isPageInFurtherLibraries: random.percentChance(50),
			isReversed: isReversed,
			integration: integration,
			opensNextSheetInSendableFunction: random.percentChance(50) && owner == .tabInLoop && ledger != .notSendable,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place beneath actor seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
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
		let libraryMacroOfContent = "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(prefix)Content).self])"
		let heldSheet = switch draw.holding {
		case .value:
			(attribute: "@Instantiated", label: "sheet", type: "\(prefix)Sheet")
		case .lazy:
			(attribute: "@Instantiated", label: "sheet", type: "LazilyInstantiated<\(prefix)Sheet>")
		case .builder:
			(attribute: "@Instantiated", label: "sheetBuilder", type: "Instantiator<\(prefix)Sheet>")
		}
		let isOnDesk = draw.standing == .desk || draw.standing == .deskOnShelf
		// `Desk` holds the `Sheet` as drawn, and `Frame` holds an instance.
		let placeOfFrame = switch isOnDesk ? .value : draw.holding {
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
		let shelves = """
		import Frames
		import SafeDI

		public protocol \(prefix)Load {}


		""" + declaration(
			"final class \(prefix)Shelf: Instantiable, \(prefix)Content",
			macro: libraryMacroOfContent,
			members: [(attribute: "@Instantiated", label: "load", type: "any \(prefix)Load")],
		)
		// The libraries' `Badge` promises nothing of a `Pin` that holds a ledger which isn't `Sendable`.
		let sheets = """
		import Frames
		import SafeDI

		public protocol \(prefix)Item: Sendable {}

		public protocol \(prefix)Badge\(draw.ledger == .notSendable ? "" : ": Sendable") {}


		""" + declaration(
			"\(draw.isActor ? "actor" : "final class") \(prefix)Sheet: Instantiable, \(prefix)Content",
			macro: isOnDesk ? libraryMacro : libraryMacroOfContent,
			members: [draw.owner == .sheet
				? (attribute: badge.attribute + " " + isolation, label: badge.label, type: badge.type)
				: (attribute: #"@Instantiated(fulfilledByType: "\#(prefix)Tab") "# + isolation, label: "item", type: "any \(prefix)Item")],
		)
		let tab = declaration(
			"final class \(prefix)Tab: Instantiable, \(prefix)Item, @unchecked Sendable",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Item).self])",
			isReversed: draw.isReversed[1],
			members: [badge] + (draw.owner == .tabInLoop ? [(attribute: "@Instantiated", label: "sheetBuilder", type: "\(draw.opensNextSheetInSendableFunction ? "SendableInstantiator" : "Instantiator")<\(prefix)Sheet>")] : []),
		)
		let filledByDesk = draw.standing == .deskOnShelf ? "\(prefix)Load" : "\(prefix)Content"
		let desk = declaration(
			"final class \(prefix)Desk: Instantiable, \(filledByDesk)",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(filledByDesk)).self])",
			members: [heldSheet],
		)
		let social = """
		import Frames
		import SafeDI
		import Sheets
		\(draw.standing == .deskOnShelf ? "import Shelves\n" : "")
		@Instantiable
		public final class \(prefix)Clock: Instantiable {
		    public init() {}
		}


		""" + (draw.owner == .sheet ? "" : tab + "\n") + (isOnDesk ? desk + "\n" : "") + declaration(
			"final class \(prefix)Page: Instantiable",
			macro: libraryMacro,
			isReversed: draw.isReversed[0],
			members: [
				(attribute: "@Instantiated", label: "clock", type: "\(prefix)Clock"),
				draw.standing == .page ? heldSheet : (attribute: "@Instantiated", label: "frame", type: "\(prefix)Frame"),
			],
		)
		let streets = "import SafeDI\nimport Social\n\n" + declaration(
			"final class \(prefix)Street: Instantiable",
			macro: libraryMacro,
			members: [(attribute: "@Instantiated", label: "page", type: "\(prefix)Page")],
		)
		let cities = "import SafeDI\nimport Streets\n\n" + declaration(
			"final class \(prefix)City: Instantiable",
			macro: libraryMacro,
			members: [(attribute: "@Instantiated", label: "street", type: "\(prefix)Street")],
		)
		let ledger = [(label: "ledger", type: "\(prefix)Ledger")]
		let pin = declaration(
			"final class \(prefix)Pin: Instantiable, \(prefix)Badge\(draw.ledger == .notSendable ? "" : ", @unchecked Sendable")",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badge).self])",
			members: draw.ledger == nil ? [] : ledger.map { (attribute: "@Received", label: $0.label, type: $0.type) },
		)
		let app = """
		\(draw.isPageInFurtherLibraries ? "import Cities\n" : "")import SafeDI
		import Sheets
		import Social

		@Instantiable
		public final class \(prefix)Ledger: Instantiable\(draw.ledger == .notSendable ? "" : ", Sendable") {
		    public init() {}
		\(draw.ledger == .notSendable ? "    public var entries = 0\n" : "")}


		""" + (draw.hasPin ? pin + "\n" : "") + declaration(
			"final class \(prefix)Root: Instantiable",
			macro: "@Instantiable(isRoot: true)",
			isReversed: draw.isReversed[2],
			members: ledger.map { (attribute: "@Instantiated", label: $0.label, type: $0.type) } + [draw.isPageInFurtherLibraries
				? (attribute: "@Instantiated", label: "city", type: "\(prefix)City")
				: (attribute: "@Instantiated", label: "page", type: "\(prefix)Page")],
		)
		let librariesBeneath = ["Frames", "Sheets"] + (draw.standing == .deskOnShelf ? ["Shelves"] : [])
		return [
			ModuleFixture(name: "Frames", packageName: "shop", swiftFileContent: [frames]),
			ModuleFixture(name: "Sheets", packageName: "shop", swiftFileContent: [sheets], dependencies: ["Frames"]),
		] + (draw.standing == .deskOnShelf ? [ModuleFixture(name: "Shelves", packageName: "shop", swiftFileContent: [shelves], dependencies: ["Frames"])] : []) + [
			ModuleFixture(name: "Social", packageName: "shop", swiftFileContent: [social], dependencies: librariesBeneath),
		] + (draw.isPageInFurtherLibraries
			? [
				ModuleFixture(name: "Streets", packageName: "shop", swiftFileContent: [streets], dependencies: librariesBeneath + ["Social"]),
				ModuleFixture(name: "Cities", packageName: "shop", swiftFileContent: [cities], dependencies: librariesBeneath + ["Social", "Streets"]),
			]
			: []) + [
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [app], dependencies: librariesBeneath + ["Social"] + (draw.isPageInFurtherLibraries ? ["Streets", "Cities"] : [])),
		]
	}

	/// The probe of `draw`'s graph.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let label = draw.standing == .place ? "content" : "sheet"
		let held = switch draw.holding {
		case .value:
			label
		case .lazy:
			label + ".instance"
		case .builder:
			label + "Builder.instantiate()"
		}
		let page = draw.isPageInFurtherLibraries ? "root.city.street.page" : "root.page"
		let sheet = switch draw.standing {
		case .page: "\(page).\(held)"
		case .place: "(\(page).frame.\(held) as! \(prefix)Sheet)"
		case .desk: "(\(page).frame.content as! \(prefix)Desk).\(held)"
		case .deskOnShelf: "((\(page).frame.content as! \(prefix)Shelf).load as! \(prefix)Desk).\(held)"
		}
		let owner = draw.owner == .sheet ? "" : ".item as! \(prefix)Tab"
		let isPinRight = draw.ledger == nil ? "true" : "pin.ledger === root.ledger"
		// Without a `Pin` the place is read as it is, so that one filled by mistake shows.
		let readsPlace = draw.hasPin ? #"(owner.badge as? \#(prefix)Pin).map { pin in "\(\#(isPinRight))" } ?? "none""# : #"owner.badge == nil ? "none" : "filled""#
		let rounds = draw.owner == .tabInLoop ? 3 : 1
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "badges",
			expression: """
			{ () -> String in
			    let root = \(prefix)Root()
			    \(draw.owner == .tabInLoop ? "var" : "let") owner = \(sheet)\(owner)
			    var read = [String]()
			    func readBadge() {
			        read.append(\(readsPlace))
			    }
			    readBadge()
			    \(draw.owner == .tabInLoop ? "for _ in 1..<\(rounds) {\n        owner = owner.sheetBuilder.instantiate()\(owner)\n        readBadge()\n    }" : "")
			    return read.joined(separator: " ")
			}()
			""",
			expected: Array(repeating: draw.hasPin ? "true" : "none", count: rounds).joined(separator: " "),
		)]
	}
}
