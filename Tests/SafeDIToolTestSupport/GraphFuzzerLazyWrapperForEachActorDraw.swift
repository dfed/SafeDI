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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a value that two rooms hold in two forms and that several actors beneath
/// one of them read later, the shape of a fault where the actors shared one `LazilyInstantiated` that generated code had made: it
/// has no lock, so two of them would race for it.
///
/// `FirstRoom` and `SecondRoom` are each forwarded a `Ledger` and build the same types beneath. The first has it in a
/// `LazilyInstantiated`, so what they build takes that wrapper, and the second in another form, for which the generated code makes
/// one. Beneath each room stands a builder that makes many an actor, and `Child`, which each actor holds or builds later, reads the
/// ledger. Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: that each actor adds holders to what the second room is forwarded, as only a wrapper of its own does, and that
/// the `Child` of each reads that room's `Ledger`.
///
/// The axes of the shape matrix the draw draws:
/// - What the second room has (the instance, a `SendableLazilyInstantiated`, a `LazilyInstantiated` where the first room's may hold
///   none): drawn.
/// - Where the builder of the actors stands (`Site`): taken in turn, by seed. In a library, whose place the app fills with what the actor holds; in the
///   app alone; in the fill of a library type's place; in the fill of the place of a library's actor; and in a library whose actor
///   fills the place of a second library, so that the builder makes a type of that one.
/// - How many classes stand between a room and that builder (none, one, two): drawn.
/// - How the actor reaches `Child` (a lazy value, a builder, a lazy value whose own child reads the ledger): drawn.
/// - Whether the root's mock builds the rooms: drawn where the app alone declares them.
/// - Whether every type of that app has a mock of its own, so that the mocks share the functions that build the types: drawn where
///   the mock builds the rooms.
/// - Declaration order: drawn, each type's properties as listed or reversed.
/// - The library's Swift language mode (5 or 6): drawn where the library's rooms hold the builder of an actor, or
///   of the second library's type, themselves. The app is in the Swift 5 mode.
///
/// Cells not drawn, each with its reason:
/// - A first room whose wrapper may hold no ledger, where no library type stands beneath the rooms: SafeDI refuses it, since one
///   function can't read the ledger of both rooms (“is hidden in chain”).
/// - An app in the Swift 6 language mode: Swift refuses there that two actors take one closure, on every version.
///   `SafeDIToolSeamLazyWrapperForEachActorTests` compiles the forms that it accepts.
/// - A library in the Swift 6 language mode whose class stands between a room and the builder of an actor: Swift refuses the
///   library (“sending … risks causing data races”), on every version.
/// - Two actors that read at the same time: nothing of what a probe prints shows a race. The tests of
///   `SafeDIToolLazyWrapperForEachActorBehindClassTests` read on two threads.
/// - A `SendableInstantiator` of the actors: SafeDI refuses it, as its function would capture the first room's plain wrapper.
/// - A value that both rooms hold alike: every call hands on what it has, and no wrapper is made.
/// - A wrapper that the app's code declares: it is one for all actors, as the code says.
/// - The second module integration: both generate the same functions of a root.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLazyWrapperForEachActorDraw {
	/// "WrpActor" in ASCII.
	static let randomSeedMask: UInt64 = 0x5772704163746F72

	/// What the second room has where the first has a `LazilyInstantiated`.
	enum HeldBySecondRoom: CaseIterable, Equatable {
		case instance
		case sendableWrapper
		case wrapperOfInstanceThatMayBeMissing
	}

	/// Where the builder of the actors stands.
	enum Site: CaseIterable, Equatable {
		/// The rooms and the actor are library types, and the app fills the actor's place with the class that holds `Child`.
		case libraryRooms
		/// The app declares every type but the protocols and the ledger.
		case appRooms
		/// The app's class with the builder fills the place of a library type that each room holds.
		case fillOfLibraryPlace
		/// The app's class with the builder fills the place of an actor that library rooms build.
		case fillOfLibraryActor
		/// The library's class with the builder opens a type of a second library, whose place an actor of the first one fills, and the
		/// app fills that actor's place with the class that holds `Child`.
		case actorInPlaceOfSecondLibrary
	}

	/// How an actor, or the class that fills its place, reaches what reads the ledger.
	enum Reader: CaseIterable, Equatable {
		case lazyChild
		case childBuilder
		case lazyParentOfChild
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let heldBySecondRoom: HeldBySecondRoom
		let site: Site
		let classesBetween: Int
		let reader: Reader
		let isMock: Bool
		let everyTypeHasMock: Bool
		let propertiesAreReversed: Bool
		let isLibraryInSwift6Mode: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// Taken in turn, so that few seeds draw each site with every form.
		let site = Site.allCases[Int(seed % UInt64(Site.allCases.count))]
		let heldBySecondRoom = random.element(of: HeldBySecondRoom.allCases.filter { site != .appRooms || $0 != .wrapperOfInstanceThatMayBeMissing })
		let classesBetween = random.element(of: [0, 1, 2])
		let reader = random.element(of: Reader.allCases)
		let isMock = random.percentChance(40)
		let propertiesAreReversed = random.percentChance(50)
		let isLibraryInSwift6Mode = random.percentChance(50)
		let everyTypeHasMock = random.percentChance(50)
		return Draw(
			seed: seed,
			heldBySecondRoom: heldBySecondRoom,
			site: site,
			classesBetween: classesBetween,
			reader: reader,
			isMock: site == .appRooms && isMock,
			everyTypeHasMock: site == .appRooms && isMock && everyTypeHasMock,
			propertiesAreReversed: propertiesAreReversed,
			isLibraryInSwift6Mode: isLibraryInSwift6Mode && classesBetween == 0 && [.libraryRooms, .fillOfLibraryActor, .actorInPlaceOfSecondLibrary].contains(site),
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "lazy wrapper for each actor seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `SecondLibrary`, `Library`, and `App`, which declares the root.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(of type: String, as kind: String = "final class", macroArguments: String = "", conformances: String = "", _ members: [Member]) -> String {
			let members = draw.propertiesAreReversed ? members.reversed() : members
			let macroArguments = macroArguments.isEmpty && draw.everyTypeHasMock ? "generateMock: true" : macroArguments
			return """
			@Instantiable\(macroArguments.isEmpty ? "" : "(\(macroArguments))")
			public \(kind) \(prefix)\(type): Instantiable\(conformances) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public \(kind == "actor" ? "nonisolated(unsafe) " : "")let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		let isLibrary = "generateDependencyTree: true"
		func fills(_ protocolName: String) -> (arguments: String, conformances: String) {
			("fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self]", ", \(prefix)\(protocolName)")
		}
		let ledgerInstance = Member(attribute: draw.mayLedgerBeMissing ? "@Received(onlyIfAvailable: true)" : "@Received", label: "ledger", type: "\(prefix)Ledger\(draw.mayLedgerBeMissing ? "?" : "")")
		var readers = [declaration(of: "Child", [ledgerInstance])]
		let read: Member
		switch draw.reader {
		case .lazyChild:
			read = instantiated("child", "LazilyInstantiated<\(prefix)Child>")
		case .childBuilder:
			read = instantiated("childBuilder", "Instantiator<\(prefix)Child>")
		case .lazyParentOfChild:
			read = instantiated("parent", "LazilyInstantiated<\(prefix)Parent>")
			readers.append(declaration(of: "Parent", [instantiated("child", "\(prefix)Child")]))
		}
		let sheetBuilder = instantiated("sheetBuilder", "Instantiator<\(prefix)Sheet>")
		/// The classes between a room and the member `last`, the first of which the room holds, and the room's own member.
		func between(and last: Member, macroArguments: String) -> (declarations: [String], member: Member) {
			(0..<draw.classesBetween).reversed().reduce((declarations: [String](), member: last)) { found, index in
				(
					found.declarations + [declaration(of: "Wall\(index)", macroArguments: macroArguments, [found.member])],
					instantiated("wall\(index)", "\(prefix)Wall\(index)"),
				)
			}
		}
		func rooms(holding member: Member, macroArguments: String) -> [String] {
			let (first, second) = draw.formsOfLedger
			return [("FirstRoom", first), ("SecondRoom", second)].map { name, ledger in
				declaration(of: name, macroArguments: macroArguments, [Member(attribute: "@Forwarded", label: "ledger", type: ledger), member])
			}
		}
		let roomBuilders = [instantiated("firstRoomBuilder", "Instantiator<\(prefix)FirstRoom>"), instantiated("secondRoomBuilder", "Instantiator<\(prefix)SecondRoom>")]
		func page(macroArguments: String) -> String {
			declaration(of: "Page", macroArguments: macroArguments, roomBuilders)
		}
		let badge = Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Pin\")", label: "badge", type: "any \(prefix)Badge")
		var library = [
			"public protocol \(prefix)Badge {}\n",
			"public protocol \(prefix)Cover {}\n",
			"@Instantiable\npublic final class \(prefix)Ledger: Instantiable, @unchecked Sendable {\n    public init() {}\n}\n",
		]
		var secondLibrary = [String]()
		var app = readers
		switch draw.site {
		case .libraryRooms:
			let (walls, member) = between(and: sheetBuilder, macroArguments: isLibrary)
			library += [declaration(of: "Sheet", as: "actor", macroArguments: isLibrary, [badge])] + walls + rooms(holding: member, macroArguments: isLibrary) + [page(macroArguments: isLibrary)]
			app.append(declaration(of: "Pin", macroArguments: fills("Badge").arguments, conformances: fills("Badge").conformances, [read]))
		case .actorInPlaceOfSecondLibrary:
			let content = fills("Content")
			let (walls, member) = between(and: instantiated("frameBuilder", "Instantiator<\(prefix)Frame>"), macroArguments: isLibrary)
			secondLibrary = [
				"public protocol \(prefix)Content {}\n",
				declaration(of: "Frame", macroArguments: isLibrary, [instantiated("content", "any \(prefix)Content")]),
			]
			library += [
				declaration(of: "Sheet", as: "actor", macroArguments: "\(isLibrary), \(content.arguments)", conformances: content.conformances, [badge]),
			] + walls + rooms(holding: member, macroArguments: isLibrary) + [page(macroArguments: isLibrary)]
			app.append(declaration(of: "Pin", macroArguments: fills("Badge").arguments, conformances: fills("Badge").conformances, [read]))
		case .appRooms:
			let (walls, member) = between(and: sheetBuilder, macroArguments: "")
			app += [declaration(of: "Sheet", as: "actor", [read])] + walls + rooms(holding: member, macroArguments: "") + [page(macroArguments: "")]
		case .fillOfLibraryPlace:
			let (walls, member) = between(and: instantiated("panel", "\(prefix)Panel"), macroArguments: "")
			library.append(declaration(of: "Panel", macroArguments: isLibrary, [instantiated("cover", "any \(prefix)Cover")]))
			app += [
				declaration(of: "Sheet", as: "actor", [read]),
				declaration(of: "Pin", macroArguments: fills("Cover").arguments, conformances: fills("Cover").conformances, [sheetBuilder]),
			] + walls + rooms(holding: member, macroArguments: "") + [page(macroArguments: "")]
		case .fillOfLibraryActor:
			let (walls, member) = between(and: instantiated("lampBuilder", "Instantiator<\(prefix)Lamp>"), macroArguments: isLibrary)
			library += [declaration(of: "Lamp", as: "actor", macroArguments: isLibrary, [badge])] + walls + rooms(holding: member, macroArguments: isLibrary) + [page(macroArguments: isLibrary)]
			app += [
				declaration(of: "Sheet", as: "actor", [read]),
				declaration(of: "Pin", macroArguments: fills("Badge").arguments, conformances: fills("Badge").conformances, [sheetBuilder]),
			]
		}
		app.append(declaration(of: "Root", macroArguments: draw.isMock ? "isRoot: true, generateMock: true" : "isRoot: true", [instantiated("page", "\(prefix)Page")]))
		if draw.isMock {
			// The mock is internal, and the probe stands in a module of its own.
			app.append("extension \(prefix)Root {\n    public static func mocked() -> \(prefix)Root { mock() }\n}\n")
		}
		let librariesSettings = VerificationCompilerSettings(swiftLanguageMode: draw.isLibraryInSwift6Mode ? "6" : "5")
		return [
			ModuleFixture(name: "SecondLibrary", packageName: "secondlibrarypackage", swiftFileContentByFilePath: ["SecondLibrary.swift": (["import SafeDI\n"] + secondLibrary).joined(separator: "\n")], compilerSettings: librariesSettings),
			ModuleFixture(name: "Library", packageName: "librarypackage", swiftFileContentByFilePath: ["Library.swift": (["import SafeDI\nimport SecondLibrary\n"] + library).joined(separator: "\n")], dependencies: ["SecondLibrary"], compilerSettings: librariesSettings),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": (["import Library\nimport SafeDI\nimport SecondLibrary\n"] + app).joined(separator: "\n")], dependencies: ["SecondLibrary", "Library"], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: "5")),
		]
	}

	/// The probe of `draw`'s graph: whether each of two more actors beneath the second room adds holders to what the room is forwarded,
	/// and whether the three read the room's ledger.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let walls = (0..<draw.classesBetween).map { ".wall\($0)" }.joined()
		let builder = switch draw.site {
		case .libraryRooms, .appRooms:
			"room\(walls).sheetBuilder"
		case .fillOfLibraryPlace:
			"(room\(walls).panel.cover as! \(prefix)Pin).sheetBuilder"
		case .fillOfLibraryActor:
			"(room\(walls).lampBuilder.instantiate().badge as! \(prefix)Pin).sheetBuilder"
		case .actorInPlaceOfSecondLibrary:
			"room\(walls).frameBuilder"
		}
		let holderOfReader = switch draw.site {
		case .libraryRooms:
			"(sheet.badge as! \(prefix)Pin)"
		case .appRooms, .fillOfLibraryPlace, .fillOfLibraryActor:
			"sheet"
		case .actorInPlaceOfSecondLibrary:
			"((sheet.content as! \(prefix)Sheet).badge as! \(prefix)Pin)"
		}
		let ledgerRead = switch draw.reader {
		case .lazyChild:
			"child.instance.ledger"
		case .childBuilder:
			"childBuilder.instantiate().ledger"
		case .lazyParentOfChild:
			"parent.instance.child.ledger"
		}
		let (sample, held) = switch draw.heldBySecondRoom {
		case .instance:
			("\(prefix)Ledger()", "room.ledger")
		case .sendableWrapper:
			("SendableLazilyInstantiated { \(prefix)Ledger() }", "room.ledger.instance")
		case .wrapperOfInstanceThatMayBeMissing:
			("LazilyInstantiated { \(prefix)Ledger() }", "room.ledger.instance")
		}
		let statements = [
			"let room = \(prefix)Root\(draw.isMock ? ".mocked" : "")().page.secondRoomBuilder.instantiate(\(sample))",
			"let held = \(held)",
			"let builder = \(builder)",
			"var sheets = [builder.instantiate()]",
			"var counts = [Int(_getRetainCount(room.ledger))]",
			"for _ in 0..<2 { sheets.append(builder.instantiate()); counts.append(Int(_getRetainCount(room.ledger))) }",
			"return withExtendedLifetime(sheets) { ([counts[1] > counts[0], counts[2] > counts[1]] + sheets.map { sheet in \(holderOfReader).\(ledgerRead) === held }).map(\\.description).joined(separator: \" \") }",
		]
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "holders and ledger",
			expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
			expected: [String](repeating: "true", count: 5).joined(separator: " "),
		)]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}

extension GraphFuzzerLazyWrapperForEachActorDraw.Draw {
	/// Whether the first room's wrapper may hold no ledger, so that what reads it does only if available.
	fileprivate var mayLedgerBeMissing: Bool {
		heldBySecondRoom == .wrapperOfInstanceThatMayBeMissing
	}

	/// The types of what the two rooms are forwarded.
	fileprivate var formsOfLedger: (first: String, second: String) {
		let ledger = "\(typePrefix)Ledger"
		return switch heldBySecondRoom {
		case .instance:
			("LazilyInstantiated<\(ledger)>", ledger)
		case .sendableWrapper:
			("LazilyInstantiated<\(ledger)>", "SendableLazilyInstantiated<\(ledger)>")
		case .wrapperOfInstanceThatMayBeMissing:
			("LazilyInstantiated<\(ledger)?>", "LazilyInstantiated<\(ledger)>")
		}
	}
}
