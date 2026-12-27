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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type `Sheet` that is an actor, has an open place that the
/// app fills, and is built where Swift 6 lets the generated code hand the actor's initializer only what it surely gives away:
/// by a library type `Page` that forwards a user, in a place of another library's `Frame`, or by the sheet before it.
///
/// Every type's name starts with `A<seed>_`, so that the comparator compiles many seeds' graphs into one batch, in Swift 6.
///
/// What each probe reads: the user and the note that the app's `Pin`, which fills the place of `Sheet`, holds, for two pages
/// with a user each, by each way to a `Sheet` and up to three sheets deep. Where a sheet builds the next one, a probe keeps
/// the first sheet's builder alone and reads that its note is gone.
///
/// The axes of the shape matrix the draw draws:
/// - What `Sheet` is (an actor, a class): drawn, a class once in four.
/// - Where `Sheet` stands: drawn, held by `Page`, by a builder or itself, in the place of `Frame`, or both. The place holds an instance, a lazy
///   value, or a builder, plain or `Sendable`, which forwards a note or nothing.
/// - Whether a sheet builds the next one, by a plain or a `Sendable` builder: drawn.
/// - Whether the app's `Pin` reads a ledger that the app's root keeps, which the libraries never see: drawn, a `Sendable` one.
///   Each seed has a neighbor whose ledger isn't `Sendable` (`sharingLedger(in:)`): there an actor and the root would share it, so
///   Swift must refuse the app.
/// - Whether a sheet builds the page again, and the app's `Pin` too, which receives the builder: drawn.
/// - Whether `Sheet` holds a `Tray`, a class with a place in a `LazilyInstantiated`, which the app’s `Quill` fills: drawn, with or
///   without a value that `Sheet` builds before it and `Quill` reads.
/// - Whether `Page` holds a `Booth`, an actor that isn’t a library type and holds a `Tray` as `Sheet` does: drawn where `Sheet`
///   holds one. Beside a `Sheet` that stands in the place of `Frame` alone, `Quill` is then filled on two ways, one of them
///   without a level of the actor.
/// - Whether the app's root holds a `Kiosk`, a library type whose `Clerk`, an actor that isn’t one, leads back to the kiosk through a
///   class `Lobby` and holds a `Drawer`, another library type, whose place the app’s `Seal` fills: drawn, the drawer held itself, by
///   a builder or lazily. Such a seed has a second neighbor, whose `Seal` reads a ledger that isn’t `Sendable`
///   (`sharingLedgerWithClerks(in:)`): the clerks of two kiosks would share it, so Swift must refuse the app.
/// - Whether `Sheet` builds a `Diary`, which isn't `Sendable`, beside a `Folder`, a class whose place the app's `Card` fills, and
///   `Card` reads the diary: drawn. Nobody but the sheet has it, also where the sheet builds the next one or the page again.
/// - Whether the app's root is on the main actor: drawn.
/// - Whether the app's root builds a `Shelf` itself, an actor where `Sheet` is one, which builds the next shelf by a `Sendable`
///   builder: drawn, held or built by a builder, and with or without a `Rack` of the other library, whose place the module of
///   `Shelf` fills with a `Sticker`. The app fills the place of the `Sticker`, and the shelf’s own.
/// - Whether the module of `Page` and `Sheet` asks for initializers that take a function for each place
///   (`generatePlainDependencyTreeInitializers`): drawn.
/// - Declaration order: drawn, each type's properties as listed or reversed.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A value that the library forwards and that isn't `Sendable`: a probe can't read it from outside the actor, so
///   `SafeDIToolSeamLevelSentToActorTests` holds it, in a loop from the actor back through another library type too.
/// - A `Sheet` that `Page` holds lazily: its closure is the one of a builder that forwards nothing, and
///   `SafeDIToolSeamLevelSentToActorTests` holds it.
/// - A place filled only if available, and one that a type in the sheet's own place leaves open: `GraphFuzzerPlaceBeneathActorDraw`
///   draws both.
/// - A `Sheet` in a loop of several types: `GraphFuzzerBuilderForActorDraw` draws the builders, and
///   `SafeDIToolSeamLevelSentToActorTests` holds the levels.
/// - An actor that stands only in a place of `Frame` that holds an instance or a lazy value: `Frame`'s carrier can't say that it
///   gives the actor's level away, so Swift refuses the library's code, as it refuses SafeDI 2.4.6's
///   (`SafeDIToolSeamLevelSentToActorTests`). Beneath a `Sendable` builder it builds where every value handed on is
///   `Sendable`: `SafeDIToolLibraryNestedFillValueTests` holds that.
/// - A mock: it hands the place's value on, and no level.
/// - A sheet that builds the page again beside a place of `Frame` that holds an instance or a lazy value: Swift refuses the
///   library's code, as it refuses SafeDI 2.4.6's.
/// - A sheet that builds the page again and a ledger that isn't `Sendable`: Swift takes some of these apps, as with SafeDI 2.4.6
///   (item 141 of the list for 2.4.8), so `sharingLedger(in:)` draws no such loop.
/// - A `Kiosk` in an app whose root is on the main actor: Swift refuses the app, safe or not, as it refuses SafeDI 2.4.6’s code
///   (`SafeDIToolSeamLevelSentToActorTests`).
/// - A `Kiosk` that forwards a value: Swift refuses the library’s code, as it refuses SafeDI 2.4.6’s.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLibraryActorDraw {
	/// "Actr" in ASCII.
	static let randomSeedMask: UInt64 = 0x41637472

	/// How the place of `Frame` holds a `Sheet`.
	enum Place: CaseIterable, Equatable {
		case value
		case lazy
		case builder
		case sendableBuilder

		var isBuilder: Bool {
			self == .builder || self == .sendableBuilder
		}
	}

	/// How a sheet builds the next one.
	enum Again: CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator

		func spelling(of type: String) -> String {
			switch self {
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			}
		}
	}

	/// The ledger of the app's root that `Pin` reads.
	enum Ledger: CaseIterable, Equatable {
		case sendable
		case notSendable
	}

	/// The class `Tray` that `Sheet` holds.
	enum Tray: CaseIterable, Equatable {
		case alone
		/// Beside a `Mat` that `Sheet` builds too.
		case besideMat
	}

	/// How the app's root holds a `Shelf`.
	enum Shelf: CaseIterable, Equatable {
		case held
		case byBuilder
	}

	/// How the `Clerk` of a `Kiosk` holds a `Drawer`.
	enum Drawer: CaseIterable, Equatable {
		case held
		case byBuilder
		case lazily

		func spelling(of type: String) -> String {
			switch self {
			case .held:
				type
			case .byBuilder:
				"Instantiator<\(type)>"
			case .lazily:
				"LazilyInstantiated<\(type)>"
			}
		}
	}

	/// Where the app's root is, whose page a sheet builds again.
	enum LoopThroughPage: CaseIterable, Equatable {
		case fromAnyActor
		case fromMainActor
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let isActor: Bool
		/// The place of `Frame` that `Sheet` fills, or `nil` where `Page` holds no `Frame`.
		let place: Place?
		/// Whether `Page` holds a `Sheet`, or a builder of it.
		let isBuiltByPage: Bool
		/// Whether `Sheet` is forwarded a note.
		let forwardsNote: Bool
		let again: Again?
		/// Whether `Frame`, `Page`, `Sheet` and `Pin`, in this order, declare their properties in reverse.
		let isReversed: [Bool]
		let integration: MultiModuleIntegration
		/// Whether `Page` holds the `Sheet` itself, and no builder of it.
		let isHeldByPage: Bool
		/// The ledger that `Pin` reads, or `nil` where it reads none.
		var ledger: Ledger?
		/// Where the root is, or `nil` where no sheet builds the page again.
		var loopThroughPage: LoopThroughPage?
		/// Whether the module of `Page` and `Sheet` sets `generatePlainDependencyTreeInitializers`.
		let declaresPlainInitializers: Bool
		/// The `Tray` that `Sheet` holds, if any.
		let tray: Tray?
		/// Whether the app's root is on the main actor, also where no sheet builds the page again.
		let isRootOnMainActor: Bool
		/// Whether `Sheet` builds a `Diary` that the app's `Card` reads.
		let buildsDiary: Bool
		/// How the root holds a `Shelf`, or `nil` where the graph has none.
		let shelf: Shelf?
		/// Whether `Shelf` holds a `Rack` of the other library.
		let shelfHoldsRack: Bool
		/// Whether `Page` holds a `Booth`, which holds a `Tray`.
		let holdsBooth: Bool
		/// How the `Clerk` of the root's `Kiosk` holds a `Drawer`, or `nil` where the graph has no kiosk.
		let drawer: Drawer?
		/// Whether `Seal` reads the ledger, rather than `Pin`.
		var isLedgerReadBySeal = false

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"A\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let place = random.percentChance(25) ? nil : random.element(of: Place.allCases)
		// A place that holds an instance or a lazy value has no note to forward.
		let isActor = random.percentChance(75)
		let isDrawnBuiltByPage = place == nil || random.percentChance(50)
		// The code of a library whose actor stands only in a place that holds it itself, or lazily, isn’t valid Swift without a
		// `Sendable` builder above, which not every draw has.
		let isBuiltByPage = isDrawnBuiltByPage || isActor && place?.isBuilder == false
		let forwardsNote = place?.isBuilder != false && random.percentChance(65)
		let again = random.percentChance(60) ? random.element(of: Again.allCases) : nil
		let isReversed = (0..<4).map { _ in random.percentChance(50) }
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		// Only a builder forwards a note.
		let isHeldByPage = isBuiltByPage && !forwardsNote && random.percentChance(50)
		let ledger = random.percentChance(50) ? Ledger.sendable : nil
		let loopThroughPage = place?.isBuilder != false && random.percentChance(50) ? random.element(of: LoopThroughPage.allCases) : nil
		let declaresPlainInitializers = random.percentChance(50)
		let tray = random.percentChance(50) ? random.element(of: Tray.allCases) : nil
		let isRootOnMainActor = loopThroughPage == .fromMainActor || loopThroughPage == nil && random.percentChance(50)
		let buildsDiary = random.percentChance(50)
		let shelf = random.percentChance(50) ? random.element(of: Shelf.allCases) : nil
		let shelfHoldsRack = random.percentChance(50)
		// Each axis below came after those above, so that no seed’s other axes changed with it.
		let holdsBooth = random.percentChance(50) && tray != nil
		let drawer = random.percentChance(50) && !isRootOnMainActor ? random.element(of: Drawer.allCases) : nil
		return Draw(
			seed: seed,
			isActor: isActor,
			place: place,
			isBuiltByPage: isBuiltByPage,
			forwardsNote: forwardsNote,
			again: again,
			isReversed: isReversed,
			integration: integration,
			isHeldByPage: isHeldByPage,
			ledger: ledger,
			loopThroughPage: loopThroughPage,
			declaresPlainInitializers: declaresPlainInitializers,
			tray: tray,
			isRootOnMainActor: isRootOnMainActor,
			buildsDiary: buildsDiary,
			shelf: shelf,
			shelfHoldsRack: shelfHoldsRack,
			holdsBooth: holdsBooth,
			drawer: drawer,
		)
	}

	/// The neighbor of `draw` whose `Pin` reads a ledger that isn't `Sendable` and that the root keeps.
	static func sharingLedger(in draw: Draw) -> Draw {
		var draw = draw
		draw.ledger = .notSendable
		draw.loopThroughPage = nil
		return draw
	}

	/// The neighbor of `draw` whose `Seal` reads a ledger that isn’t `Sendable` and that the root keeps.
	static func sharingLedgerWithClerks(in draw: Draw) -> Draw {
		var draw = draw
		draw.ledger = .notSendable
		draw.isLedgerReadBySeal = true
		return draw
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "library actor seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(_ declared: String, macro: String = "@Instantiable", isActor: Bool = false, isReversed: Bool = false, members: [(attribute: String, label: String, type: String)]) -> String {
			let members = isReversed ? members.reversed() : members
			// The probes read the instances of an actor without waiting for it, but not what isn’t `Sendable`: its builder, its diary,
			// and the badge that holds a ledger.
			func modifier(of type: String) -> String {
				isActor && (!type.contains("Instantiator<") || type.hasSuffix("<\(prefix)Shelf>")) && !type.hasPrefix("LazilyInstantiated<") && !type.hasSuffix("Diary") && !(draw.ledger == .notSendable && type.hasSuffix("Badge")) ? "nonisolated " : ""
			}
			return """
			\(macro)
			public \(isActor ? "actor" : "final class") \(declared) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) \(modifier(of: $0.type))public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let libraryMacro = "@Instantiable(generateDependencyTree: true)"
		let note = draw.forwardsNote ? "\(prefix)Note" : "()"
		let placeMember: (attribute: String, label: String, type: String)? = draw.place.map { place in
			switch place {
			case .value:
				("@Instantiated", "content", "any \(prefix)Content")
			case .lazy:
				("@Instantiated", "content", "LazilyInstantiated<any \(prefix)Content>")
			case .builder:
				(#"@Instantiated(fulfilledByType: "\#(prefix)Content")"#, "contentBuilder", "ErasedInstantiator<\(note), any \(prefix)Content>")
			case .sendableBuilder:
				(#"@Instantiated(fulfilledByType: "\#(prefix)Content")"#, "contentBuilder", "SendableErasedInstantiator<\(note), any \(prefix)Content>")
			}
		}
		let rack = draw.shelf == nil || !draw.shelfHoldsRack ? "" : """

		public protocol \(prefix)Label: Sendable {}


		""" + declaration("\(prefix)Rack: Instantiable, Sendable", macro: libraryMacro, members: [(attribute: "@Instantiated", label: "label", type: "any \(prefix)Label")])
		let frames = """
		import SafeDI

		public protocol \(prefix)Content {}

		public final class \(prefix)Note: Sendable {
		    public init() {}
		}


		""" + (placeMember.map { declaration("\(prefix)Frame: Instantiable", macro: libraryMacro, isReversed: draw.isReversed[0], members: [$0]) } ?? "")
			+ rack
		let again = draw.again.map { [(attribute: "@Instantiated", label: "againBuilder", type: $0.spelling(of: "\(prefix)Sheet"))] } ?? []
		let pageAgain = draw.loopThroughPage == nil ? [] : [(label: "pageBuilder", type: "Instantiator<\(prefix)Page>")]
		let forwardedNote = draw.forwardsNote ? [(attribute: "@Forwarded", label: "note", type: "\(prefix)Note")] : []
		var sheetMembers: [(attribute: String, label: String, type: String)] = [("@Received", "user", "\(prefix)User")] + forwardedNote + [("@Instantiated", "badge", "any \(prefix)Badge")]
		let trayMembers: [(attribute: String, label: String, type: String)] = draw.tray.map { tray in
			(tray == .besideMat ? [("@Instantiated", "mat", "\(prefix)Mat")] : []) + [("@Instantiated", "tray", "\(prefix)Tray")]
		} ?? []
		sheetMembers += trayMembers
		if draw.buildsDiary {
			sheetMembers += [("@Instantiated", "diary", "\(prefix)Diary"), ("@Instantiated", "folder", "\(prefix)Folder")]
		}
		sheetMembers += again + pageAgain.map { ("@Instantiated", $0.label, $0.type) }
		// The probes read the instances of an actor without waiting for it, so `Tray` promises to be `Sendable`.
		let tray = draw.tray == nil ? "" : """
		public protocol \(prefix)Ink {}

		@Instantiable
		public final class \(prefix)Mat: Instantiable, Sendable {
		    public init() {}
		}


		""" + declaration("\(prefix)Tray: Instantiable, @unchecked Sendable", members: [(attribute: "@Instantiated", label: "ink", type: "LazilyInstantiated<any \(prefix)Ink>")]) + "\n"
		let booth = !draw.holdsBooth ? "" : declaration("\(prefix)Booth: Instantiable", isActor: true, isReversed: draw.isReversed[2], members: trayMembers) + "\n"
		// The probes read the drawer and the lobby of a clerk without waiting for it, so both promise to be `Sendable`.
		let kiosk = draw.drawer.map { drawer in
			"""
			public protocol \(prefix)Crest {}


			""" + declaration(
				"\(prefix)Drawer: Instantiable, @unchecked Sendable",
				macro: libraryMacro,
				members: [(attribute: "@Instantiated", label: "crest", type: "any \(prefix)Crest")],
			) + "\n" + declaration(
				"\(prefix)Lobby: Instantiable, @unchecked Sendable",
				members: [(attribute: "@Instantiated", label: "kioskBuilder", type: "Instantiator<\(prefix)Kiosk>")],
			) + "\n" + declaration(
				"\(prefix)Clerk: Instantiable",
				isActor: true,
				isReversed: draw.isReversed[2],
				members: [
					(attribute: "@Instantiated", label: "drawer", type: drawer.spelling(of: "\(prefix)Drawer")),
					(attribute: "@Instantiated", label: "lobby", type: "\(prefix)Lobby"),
				],
			) + "\n" + declaration(
				"\(prefix)Kiosk: Instantiable",
				macro: libraryMacro,
				members: [(attribute: "@Instantiated", label: "clerk", type: "\(prefix)Clerk")],
			) + "\n"
		} ?? ""
		let folder = !draw.buildsDiary ? "" : """
		public protocol \(prefix)Slip {}

		@Instantiable
		public final class \(prefix)Diary: Instantiable {
		    public init() {}
		    public var lines = 0
		}


		""" + declaration("\(prefix)Folder: Instantiable, @unchecked Sendable", members: [
			(attribute: "@Received", label: "diary", type: "\(prefix)Diary"),
			(attribute: "@Instantiated", label: "slip", type: "any \(prefix)Slip"),
		]) + "\n"
		var shelfMembers = [(attribute: "@Instantiated", label: "glass", type: "any \(prefix)Glass")]
		if draw.shelfHoldsRack {
			shelfMembers.append((attribute: "@Instantiated", label: "rack", type: "\(prefix)Rack"))
		}
		shelfMembers.append((attribute: "@Instantiated", label: "nextBuilder", type: "SendableInstantiator<\(prefix)Shelf>"))
		let sticker = !draw.shelfHoldsRack ? "" : declaration(
			"\(prefix)Sticker: Instantiable, \(prefix)Label",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Label).self])",
			members: [(attribute: "@Instantiated", label: "glass", type: "any \(prefix)Glass")],
		) + "\n"
		let shelf = draw.shelf == nil ? "" : """
		public protocol \(prefix)Glass: Sendable {}


		""" + sticker + declaration(
			"\(prefix)Shelf: Instantiable",
			macro: libraryMacro,
			isActor: draw.isActor,
			isReversed: draw.isReversed[2],
			members: shelfMembers,
		) + "\n"
		let social = """
		import Frames
		import SafeDI

		\(draw.declaresPlainInitializers ? "#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)" : "")

		public protocol \(prefix)Badge\(draw.ledger == .notSendable ? "" : ": Sendable") {}

		public final class \(prefix)User: Sendable {
		    public init() {}
		}


		""" + tray + booth + kiosk + folder + shelf + declaration(
			"\(prefix)Page: Instantiable",
			macro: libraryMacro,
			isReversed: draw.isReversed[1],
			members: [(attribute: "@Forwarded", label: "user", type: "\(prefix)User")]
				+ (draw.place == nil ? [] : [(attribute: "@Instantiated", label: "frame", type: "\(prefix)Frame")])
				+ (draw.isBuiltByPage ? [(attribute: "@Instantiated", label: draw.isHeldByPage ? "sheet" : "sheetBuilder", type: draw.isHeldByPage ? "\(prefix)Sheet" : "Instantiator<\(prefix)Sheet>")] : [])
				+ (draw.holdsBooth ? [(attribute: "@Instantiated", label: "booth", type: "\(prefix)Booth")] : []),
		) + "\n" + declaration(
			"\(prefix)Sheet: Instantiable, \(prefix)Content",
			macro: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(prefix)Content).self])",
			isActor: draw.isActor,
			isReversed: draw.isReversed[2],
			members: sheetMembers,
		)
		// The libraries' `Badge` promises nothing of a `Pin` that holds a ledger which isn't `Sendable`.
		let ledger = draw.ledger.map { ledger in
			"""
			@Instantiable
			public final class \(prefix)Ledger: Instantiable\(ledger == .sendable ? ", Sendable" : "") {
			    public init() {}
			\(ledger == .sendable ? "" : "    public var entries = 0\n")}


			"""
		}
		let ledgerMembers = ledger == nil ? [] : [(label: "ledger", type: "\(prefix)Ledger")]
		let seal = draw.drawer == nil ? "" : declaration(
			"\(prefix)Seal: Instantiable, \(prefix)Crest",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Crest).self])",
			members: !draw.isLedgerReadBySeal ? [] : ledgerMembers.map { (attribute: "@Received", label: $0.label, type: $0.type) },
		) + "\n"
		// `Quill` builds an object of its own that isn’t `Sendable`, which no actor shares.
		let quill = draw.tray.map { tray in
			"""
			@Instantiable
			public final class \(prefix)Bottle: Instantiable {
			    public init() {}
			    public var drops = 0
			}


			""" + declaration(
				"\(prefix)Quill: Instantiable, \(prefix)Ink",
				macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Ink).self])",
				members: [(attribute: "@Received", label: "user", type: "\(prefix)User")]
					+ (tray == .besideMat ? [(attribute: "@Received", label: "mat", type: "\(prefix)Mat")] : [])
					+ [(attribute: "@Instantiated", label: "bottle", type: "\(prefix)Bottle")],
			) + "\n"
		} ?? ""
		let card = !draw.buildsDiary ? "" : declaration(
			"\(prefix)Card: Instantiable, \(prefix)Slip",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Slip).self])",
			members: [(attribute: "@Received", label: "diary", type: "\(prefix)Diary")],
		) + "\n"
		let cup = draw.shelf == nil ? "" : """
		@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Glass).self])
		public final class \(prefix)Cup: Instantiable, \(prefix)Glass {
		    public init() {}
		}


		"""
		var rootMembers = ledgerMembers.map { (attribute: "@Instantiated", label: $0.label, type: $0.type) }
		rootMembers.append((attribute: "@Instantiated", label: "pageBuilder", type: "Instantiator<\(prefix)Page>"))
		switch draw.shelf {
		case nil:
			break
		case .held:
			rootMembers.append((attribute: "@Instantiated", label: "shelf", type: "\(prefix)Shelf"))
		case .byBuilder:
			rootMembers.append((attribute: "@Instantiated", label: "shelfBuilder", type: "Instantiator<\(prefix)Shelf>"))
		}
		if draw.drawer != nil {
			rootMembers.append((attribute: "@Instantiated", label: "kiosk", type: "\(prefix)Kiosk"))
		}
		let app = """
		import Frames
		import SafeDI
		import Social


		""" + (ledger ?? "") + quill + seal + card + cup + declaration(
			"\(prefix)Pin: Instantiable, \(prefix)Badge\(draw.ledger == .notSendable ? "" : ", @unchecked Sendable")",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badge).self])",
			isReversed: draw.isReversed[3],
			members: ([(attribute: "", label: "user", type: "\(prefix)User")] + forwardedNote + again + (pageAgain + (draw.isLedgerReadBySeal ? [] : ledgerMembers)).map { (attribute: "", label: $0.label, type: $0.type) }).map { (attribute: "@Received", label: $0.label, type: $0.type) },
		) + "\n" + declaration(
			"\(prefix)Root: Instantiable",
			macro: draw.isRootOnMainActor ? #"@Instantiable(isRoot: true, generatedInitializerAttributes: "@MainActor") @MainActor"# : "@Instantiable(isRoot: true)",
			members: rootMembers,
		)
		return [
			ModuleFixture(name: "Frames", packageName: "shop", swiftFileContent: [frames]),
			ModuleFixture(name: "Social", packageName: "shop", swiftFileContent: [social], dependencies: ["Frames"]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [app], dependencies: ["Frames", "Social"]),
		]
	}

	/// The ways to a first `Sheet` from a `Page`, each as the code of a probe spells it with a note named `note`.
	static func waysToSheets(of draw: Draw) -> [(name: String, expression: String)] {
		let argument = draw.forwardsNote ? "note" : ""
		let filled: [(name: String, expression: String)] = switch draw.place {
		case nil:
			[]
		case .value:
			[("frame", ".frame.content")]
		case .lazy:
			[("frame", ".frame.content.instance")]
		case .builder, .sendableBuilder:
			[("frame", ".frame.contentBuilder.instantiate(\(argument))")]
		}
		return filled.map { ($0.name, "(page\($0.expression) as! \(draw.typePrefix)Sheet)") } + (draw.isBuiltByPage ? [("page", draw.isHeldByPage ? "page.sheet" : "page.sheetBuilder.instantiate(\(argument))")] : [])
	}

	/// The probes of `draw`'s graph.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		probePathsToSheets(of: draw) + probePathsToBooth(of: draw) + probePathsToKiosk(of: draw) + probePathsToShelves(of: draw)
	}

	/// The probe of the `Booth` that `Page` holds, if any: the user of the page, and the booth’s own mat, reach what fills its tray.
	static func probePathsToBooth(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		return !draw.holdsBooth ? [] : [GraphFuzzerTemplateDraw.ProbePath(
			name: "booth",
			expression: """
			{ () -> String in
			    let user = \(prefix)User()
			    let booth = \(prefix)Root().pageBuilder.instantiate(user).booth
			    let quill = booth.tray.ink.instance as! \(prefix)Quill
			    return [quill.user === user\(draw.tray == .besideMat ? ", quill.mat === booth.mat" : "")].description
			}()
			""",
			expected: Array(repeating: true, count: draw.tray == .besideMat ? 2 : 1).description,
		)]
	}

	/// The probe of the root's `Kiosk`, if any: three kiosks deep, each with a clerk of its own, whose drawer holds a seal of its own
	/// where the clerk holds the drawer itself.
	static func probePathsToKiosk(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		return draw.drawer.map { drawer in
			[GraphFuzzerTemplateDraw.ProbePath(
				name: "kiosk",
				expression: """
				{ () -> String in
				    var clerk = \(prefix)Root().kiosk.clerk
				    var read = [Bool]()
				    for _ in 1...2 {
				        let next = clerk.lobby.kioskBuilder.instantiate().clerk
				        read.append(next !== clerk)
				\(drawer == .held ? "        read.append((next.drawer.crest as! \(prefix)Seal) !== (clerk.drawer.crest as! \(prefix)Seal))\n" : "")\
				        clerk = next
				    }
				    return read.description
				}()
				""",
				expected: Array(repeating: true, count: drawer == .held ? 4 : 2).description,
			)]
		} ?? []
	}

	/// The probe of the root's `Shelf`, if any: three shelves deep, each with a cup of its own, and one of its rack’s sticker.
	static func probePathsToShelves(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		return draw.shelf.map { shelf in
			[GraphFuzzerTemplateDraw.ProbePath(
				name: "shelf",
				expression: """
				{ () -> String in
				    var shelf = \(prefix)Root().\(shelf == .held ? "shelf" : "shelfBuilder.instantiate()")
				    var read = [Bool]()
				    for _ in 1...2 {
				        let next = shelf.nextBuilder.instantiate()
				        read.append((next.glass as! \(prefix)Cup) !== (shelf.glass as! \(prefix)Cup))
				\(draw.shelfHoldsRack ? "        read.append(((next.rack.label as! \(prefix)Sticker).glass as! \(prefix)Cup) !== ((shelf.rack.label as! \(prefix)Sticker).glass as! \(prefix)Cup))\n" : "")\
				        shelf = next
				    }
				    return read.description
				}()
				""",
				expected: Array(repeating: true, count: draw.shelfHoldsRack ? 4 : 2).description,
			)]
		} ?? []
	}

	private static func probePathsToSheets(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let pin = "badge as! \(prefix)Pin"
		let readsLedger = draw.ledger == nil ? "" : " && pin.ledger === root.ledger"
		return waysToSheets(of: draw).flatMap { way in
			let nextArgument = draw.forwardsNote ? "notes[round]" : ""
			let rounds = draw.again == nil ? "" : """
			 for round in 1...2 {
			    pin = pin.againBuilder.instantiate(\(nextArgument)).\(pin)
			    read.append(pin.user === user\(draw.forwardsNote ? " && pin.note === notes[round]" : "")\(readsLedger))
			}
			"""
			// The next page is forwarded a user of its own, which its sheet's `Pin` gets.
			let nextPage = draw.loopThroughPage == nil ? "" : """
			let nextUser = \(prefix)User()
			let nextPage = pin.pageBuilder.instantiate(nextUser)
			read.append({ page in (\(way.expression).\(pin)).user === nextUser }(nextPage))
			"""
			let values = GraphFuzzerTemplateDraw.ProbePath(
				name: "\(way.name).values",
				expression: """
				{ () -> String in
				    let root = \(prefix)Root()
				    var read = [Bool]()
				    for _ in 0..<2 {
				        let (user, notes) = (\(prefix)User(), [\(prefix)Note(), \(prefix)Note(), \(prefix)Note()])
				        let (page, note) = (root.pageBuilder.instantiate(user), notes[0])
				        \(draw.again == nil ? "let" : "var") pin = \(way.expression).\(pin)
				        read.append(pin.user === user\(draw.forwardsNote ? " && pin.note === note" : " && note === notes[0]")\(readsLedger))
				        \(rounds)
				        \(nextPage)
				    }
				    return read.description
				}()
				""",
				expected: Array(repeating: true, count: (draw.again == nil ? 2 : 6) + (draw.loopThroughPage == nil ? 0 : 2)).description,
			)
			let trayValues = draw.tray.map { tray in
				[GraphFuzzerTemplateDraw.ProbePath(
					name: "\(way.name).tray",
					expression: """
					{ () -> String in
					    let (user, note) = (\(prefix)User(), \(prefix)Note())
					    let page = \(prefix)Root().pageBuilder.instantiate(user)
					    let sheet = \(way.expression)
					    let quill = sheet.tray.ink.instance as! \(prefix)Quill
					    return [note === note, quill.user === user\(tray == .besideMat ? ", quill.mat === sheet.mat" : "")].description
					}()
					""",
					expected: Array(repeating: true, count: tray == .besideMat ? 3 : 2).description,
				)]
			} ?? []
			let diaryValues = !draw.buildsDiary ? [] : [GraphFuzzerTemplateDraw.ProbePath(
				name: "\(way.name).diary",
				expression: """
				{ () -> String in
				    let folders = (0..<2).map { _ in
				        let note = \(prefix)Note()
				        let page = \(prefix)Root().pageBuilder.instantiate(\(prefix)User())
				        return (note, \(way.expression).folder)
				    }.map(\\.1)
				    return (folders.map { ($0.slip as! \(prefix)Card).diary === $0.diary } + [folders[0].diary !== folders[1].diary]).description
				}()
				""",
				expected: Array(repeating: true, count: 3).description,
			)]
			guard draw.again != nil, draw.forwardsNote else { return [values] + trayValues + diaryValues }
			return [values] + trayValues + diaryValues + [
				GraphFuzzerTemplateDraw.ProbePath(
					name: "\(way.name).noteOfKeptBuilder",
					expression: """
					{ () -> String in
					    let page = \(prefix)Root().pageBuilder.instantiate(\(prefix)User())
					    weak var kept: \(prefix)Note?
					    let builder = {
					        let note = \(prefix)Note()
					        kept = note
					        return (\(way.expression).\(pin)).againBuilder
					    }()
					    let isKept = kept != nil
					    return "\\(isKept) \\((builder.instantiate(\(prefix)Note()).\(pin)).user === page.user)"
					}()
					""",
					expected: "false true",
				),
			]
		}
	}
}
