import Foundation

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library's page that is forwarded a user, and whose user keeps a closure
/// that opens the page's builder, the shape of two faults where that builder held what the page was forwarded, so that the user and
/// the page stayed in memory for as long as the program ran.
///
/// `Page` is a library type with a builder of what it opens next. Its initializer hands the user it is forwarded a closure that calls
/// that builder, as a page's coordinator does. The user goes with its page only if the builder holds nothing that leads to the user.
/// Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads, for three pages one after another: that the closure opens a value of the type that the page's builder makes,
/// that what fills the page's own place reads that page's user, and that nothing holds the user once its page is gone.
///
/// The axes of the shape matrix the draw draws:
/// - What the page opens (`Opened`): an actor with a place that the app fills, the same actor where it receives a builder of a panel
///   that receives the actor's builder in turn, a class that holds the actor, an actor of a second
///   library whose place the first one's actor fills, the next page of the same type, or a page of a second type that opens the first.
/// - How the page holds it (`Wrapper`: a plain or `Sendable` builder, a lazy value, an erased builder): drawn. A page opens the next
///   one by a builder, and what stands in a loop of builders is opened by a plain one, which is what the panel receives.
/// - What the page holds beside it (`Beside`: nothing, or a place whose fill reads the user, by a `Sendable` erased builder, a
///   `Sendable` lazy value, or in a second library type that a `Sendable` builder makes): drawn.
/// - Whether the page also holds a place in no wrapper: drawn.
/// - How many users the page is forwarded beside the one that keeps the closure (none, one, nine): drawn.
/// - The Swift language modes of the libraries and of the app (5 or 6): drawn.
/// - Declaration order: drawn, each type's properties as listed or reversed.
///
/// What a page opens and what it holds beside it are taken in turn, by seed, and the other axes at random.
///
/// The seeds below 60 that fail without a repair, each because the user stays:
/// - 1, 6, 7, 9, 13, 19, 24, 25, 31, 37, 43, 45, 49 and 55 where the library, in the Swift 5 mode, reads the actor's level inside the
///   builder that it hands to the page.
/// - 3, 12, 18, 21 and 33 where the library, in the Swift 6 mode, does.
/// - 10, 11, 16, 17, 22, 23, 34, 35, 40, 41, 46, 47, 58 and 59, whose pages open pages, where the builder of the next page holds the
///   whole level around it.
///
/// Cells not drawn, each with its reason:
/// - What fills the actor's place and reads the user: the builder then holds the user by design, on every version.
/// - A library in the Swift 6 language mode whose page opens a class that holds the actor, or whose actor receives a builder of
///   the panel: Swift refuses the library ("sending … risks causing data races"), on every version.
/// - A user that isn't `Sendable`: Swift refuses it where a `Sendable` place's fill reads it.
///   `SafeDIToolSeamLevelSentToActorTests` compiles the pages without such a place.
/// - Mocks: a library's page is opened by an app's root here. A public mock's builders are drawn by
///   `GraphFuzzerPublicMockValueOracle`.
/// - The second module integration: both generate the same functions of a library type.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerObjectKeepingBuilderDraw {
	/// "KeepBild" in ASCII.
	static let randomSeedMask: UInt64 = 0x4B65657042696C64

	/// What a page opens.
	enum Opened: CaseIterable, Equatable {
		case actor
		case actorInLoopOfBuilders
		case classHoldingActor
		case actorOfSecondLibrary
		case samePage
		case pageOfSecondType
	}

	/// How a page holds what it opens.
	enum Wrapper: CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator
		case lazy
		case erasedInstantiator
	}

	/// What a page holds beside the builder of what it opens.
	enum Beside: CaseIterable, Equatable {
		case nothing
		case erasedPlace
		case lazyPlace
		case secondLibraryType
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let opened: Opened
		let wrapper: Wrapper
		let beside: Beside
		let hasPlainPlace: Bool
		let otherUserCount: Int
		let librariesLanguageMode: String
		let appsLanguageMode: String
		let propertiesAreReversed: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether a page opens another page.
		var opensPage: Bool {
			opened == .samePage || opened == .pageOfSecondType
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// Taken in turn, so that few seeds draw every pair of the two.
		let opened = Opened.allCases[Int(seed % UInt64(Opened.allCases.count))]
		let beside = Beside.allCases[Int(seed / UInt64(Opened.allCases.count) % UInt64(Beside.allCases.count))]
		let opensPage = opened == .samePage || opened == .pageOfSecondType
		let wrappers: [Wrapper] = if opensPage {
			[.instantiator, .sendableInstantiator]
		} else if opened == .actorInLoopOfBuilders {
			[.instantiator]
		} else {
			Wrapper.allCases
		}
		let wrapper = random.element(of: wrappers)
		let otherUserCount = random.element(of: [0, 1, 9])
		let librariesLanguageMode = opened == .actorInLoopOfBuilders || opened == .classHoldingActor ? "5" : random.element(of: ["5", "6"])
		let hasPlainPlace = random.percentChance(30)
		let appsLanguageMode = random.element(of: ["5", "6"])
		let propertiesAreReversed = random.percentChance(50)
		return Draw(
			seed: seed,
			opened: opened,
			wrapper: wrapper,
			beside: beside,
			hasPlainPlace: hasPlainPlace,
			otherUserCount: otherUserCount,
			librariesLanguageMode: librariesLanguageMode,
			appsLanguageMode: appsLanguageMode,
			propertiesAreReversed: propertiesAreReversed,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "object keeping a builder seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Frames`, a second library whose actor's place `Pages` can fill, `Pages`, and `App`, which declares the
	/// root.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(of type: String, as kind: String = "final class", macroArguments: String = "", conformances: String = "", setUp: String = "", _ members: [Member]) -> String {
			let members = draw.propertiesAreReversed ? members.reversed() : members
			return """
			@Instantiable\(macroArguments.isEmpty ? "" : "(\(macroArguments))")
			public \(kind) \(prefix)\(type): Instantiable\(conformances) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())\(setUp)    }

			\(members.map { "    \($0.attribute) public \(kind == "actor" ? "nonisolated(unsafe) " : "")let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let isLibrary = "generateDependencyTree: true"
		func fills(_ protocolName: String) -> String {
			"fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self]"
		}
		func place(_ label: String, _ protocolName: String, in wrapper: (String) -> String = { $0 }) -> Member {
			Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(protocolName)Fill\")", label: label, type: wrapper("any \(prefix)\(protocolName)"))
		}
		func page(named name: String, opening opened: String) -> String {
			let next = switch draw.wrapper {
			case .instantiator:
				Member(attribute: "@Instantiated", label: "next", type: "Instantiator<\(prefix)\(opened)>")
			case .sendableInstantiator:
				Member(attribute: "@Instantiated", label: "next", type: "SendableInstantiator<\(prefix)\(opened)>")
			case .lazy:
				Member(attribute: "@Instantiated", label: "next", type: "LazilyInstantiated<\(prefix)\(opened)>")
			case .erasedInstantiator:
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(opened)\")", label: "next", type: "ErasedInstantiator<(), any \(prefix)Opened>")
			}
			var members = [Member(attribute: "@Forwarded", label: "user", type: "\(prefix)User")]
			members += (0..<draw.otherUserCount).map { Member(attribute: "@Forwarded", label: "otherUser\($0)", type: "\(prefix)User") }
			switch draw.beside {
			case .nothing:
				break
			case .erasedPlace:
				members.append(place("cover", "Cover") { "SendableErasedInstantiator<(), \($0)>" })
			case .lazyPlace:
				members.append(place("cover", "Cover") { "SendableLazilyInstantiated<\($0)>" })
			case .secondLibraryType:
				members.append(Member(attribute: "@Instantiated", label: "cover", type: "SendableInstantiator<\(prefix)Binder>"))
			}
			if draw.hasPlainPlace {
				members.append(place("plainCover", "Cover"))
			}
			if draw.opened == .actorInLoopOfBuilders {
				members.append(Member(attribute: "@Instantiated", label: "panel", type: "Instantiator<\(prefix)Panel>"))
			}
			members.append(next)
			let opening = draw.wrapper == .lazy ? "next.instance" : "next.instantiate(\(draw.opensPage ? draw.forwarded("\(prefix)User()") : ""))"
			return declaration(of: name, macroArguments: isLibrary, conformances: draw.opensPage ? ", @unchecked Sendable" : "", setUp: "        user.kept = { \(opening) }\n", members)
		}

		let badge = place("badge", "Badge")
		var pages = [
			"public protocol \(prefix)Badge: Sendable {}\n",
			"public protocol \(prefix)Cover: Sendable {}\n",
			"public protocol \(prefix)Opened: Sendable {}\n",
			"public final class \(prefix)User: @unchecked Sendable {\n    public init() {}\n    public var kept: (() -> Any)?\n}\n",
		]
		if draw.beside == .secondLibraryType {
			pages.append(declaration(of: "Binder", macroArguments: isLibrary, [place("cover", "Cover")]))
		}
		let usesSecondLibrary = draw.opened == .actorOfSecondLibrary
		func sheet() -> String {
			declaration(
				of: "Sheet",
				as: "actor",
				macroArguments: isLibrary + (usesSecondLibrary ? ", \(fills("Content"))" : ""),
				conformances: ", \(prefix)Opened" + (usesSecondLibrary ? ", \(prefix)Content" : ""),
				(draw.opened == .actorInLoopOfBuilders ? [Member(attribute: "@Received", label: "panel", type: "Instantiator<\(prefix)Panel>")] : []) + [badge],
			)
		}
		switch draw.opened {
		case .actor:
			pages += [sheet(), page(named: "Page", opening: "Sheet")]
		case .actorInLoopOfBuilders:
			pages += [
				sheet(),
				declaration(of: "Panel", [Member(attribute: "@Received", label: "next", type: "Instantiator<\(prefix)Sheet>")]),
				page(named: "Page", opening: "Sheet"),
			]
		case .classHoldingActor:
			pages += [
				sheet(),
				declaration(of: "Desk", macroArguments: isLibrary, conformances: ", \(prefix)Opened", [Member(attribute: "@Instantiated", label: "sheet", type: "\(prefix)Sheet")]),
				page(named: "Page", opening: "Desk"),
			]
		case .actorOfSecondLibrary:
			pages += [
				sheet(),
				declaration(of: "Desk", as: "actor", macroArguments: isLibrary, conformances: ", \(prefix)Opened", [Member(attribute: "@Instantiated", label: "frame", type: "\(prefix)Frame")]),
				page(named: "Page", opening: "Desk"),
			]
		case .samePage:
			pages.append(page(named: "Page", opening: "Page"))
		case .pageOfSecondType:
			pages += [page(named: "Page", opening: "Detail"), page(named: "Detail", opening: "Page")]
		}
		let app = [
			draw.opensPage ? "" : "@Instantiable(\(fills("Badge")))\npublic final class \(prefix)BadgeFill: Instantiable, \(prefix)Badge {\n    public init() {}\n}\n",
			draw.beside == .nothing && !draw.hasPlainPlace ? "" : declaration(of: "CoverFill", macroArguments: fills("Cover"), conformances: ", \(prefix)Cover", [Member(attribute: "@Received", label: "user", type: "\(prefix)User")]),
			declaration(of: "Root", macroArguments: "isRoot: true", [Member(attribute: "@Instantiated", label: "pageBuilder", type: "Instantiator<\(prefix)Page>")]),
		]
		let librariesSettings = VerificationCompilerSettings(swiftLanguageMode: draw.librariesLanguageMode)
		let frames = [
			"public protocol \(prefix)Content {}\n",
			declaration(of: "Frame", as: "actor", macroArguments: isLibrary, [Member(attribute: "@Instantiated", label: "content", type: "any \(prefix)Content")]),
		]
		return [
			ModuleFixture(name: "Frames", packageName: "framespackage", swiftFileContentByFilePath: ["Frames.swift": (["import SafeDI\n"] + (usesSecondLibrary ? frames : [])).joined(separator: "\n")], compilerSettings: librariesSettings),
			ModuleFixture(name: "Pages", packageName: "pagespackage", swiftFileContentByFilePath: ["Pages.swift": (["import Frames\nimport SafeDI\n"] + pages).joined(separator: "\n")], dependencies: ["Frames"], compilerSettings: librariesSettings),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": (["import Frames\nimport Pages\nimport SafeDI\n"] + app).joined(separator: "\n")], dependencies: ["Frames", "Pages"], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: draw.appsLanguageMode)),
		]
	}

	/// The probe of `draw`'s graph: what each of three pages opens and reads, and whether its user is gone with it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let openedType = switch draw.opened {
		case .actor, .actorInLoopOfBuilders:
			"Sheet"
		case .classHoldingActor, .actorOfSecondLibrary:
			"Desk"
		case .samePage:
			"Page"
		case .pageOfSecondType:
			"Detail"
		}
		let cover: String? = switch draw.beside {
		case .nothing:
			nil
		case .erasedPlace:
			"page.cover.instantiate()"
		case .lazyPlace:
			"page.cover.instance"
		case .secondLibraryType:
			"page.cover.instantiate().cover"
		}
		let reads = ["user.kept!() is \(prefix)\(openedType)"]
			+ ([cover, draw.hasPlainPlace ? "page.plainCover" : nil].compactMap(\.self).map { "(\($0) as! \(prefix)CoverFill).user === user" })
		let statements = [
			"let pageBuilder = \(prefix)Root().pageBuilder",
			"var found = [Bool]()",
			"for _ in 0..<3 { weak var userOfPage: \(prefix)User?; found += { () -> [Bool] in let user = \(prefix)User(); userOfPage = user; let page = pageBuilder.instantiate(\(draw.forwarded("user"))); return withExtendedLifetime(page) { [\(reads.joined(separator: ", "))] } }(); found.append(userOfPage == nil) }",
			"return found.map(\\.description).joined(separator: \" \")",
		]
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "opened values and freed users",
			expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
			expected: [String](repeating: "true", count: 3 * (reads.count + 1)).joined(separator: " "),
		)]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}

extension GraphFuzzerObjectKeepingBuilderDraw.Draw {
	/// What a page is forwarded, with `user` as the one that keeps the closure.
	fileprivate func forwarded(_ user: String) -> String {
		otherUserCount == 0 ? user : "(user: \(user), \((0..<otherUserCount).map { "otherUser\($0): \(typePrefix)User()" }.joined(separator: ", ")))"
	}
}
