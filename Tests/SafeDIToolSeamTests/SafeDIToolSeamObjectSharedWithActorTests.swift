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
import Testing
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// Library types that build an `actor` that is a library type too and has an open place, which the app fills with an object that
/// reads a value of the app. The app keeps that value, so the actor and the app would change it at once where it isn’t
/// `Sendable`: Swift refuses the app in its generated code, where it hands the object over, as it refuses the same types in
/// one module.
struct SafeDIToolSeamObjectSharedWithActorTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	/// The generated code of an app whose actor keeps an object that reads the app’s ledger.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_checksWhatTheObjectReads_whenAppFillsPlaceOfActor() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.app(.heldByActor, isLedgerSendable: true, isRootOnMainActor: false).modules(reversed: false),
			integration: .swiftPackagePlugin,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles["App+SafeDI.swift"] == """
		""", "Unexpected output \(output.modules["App"]?.generatedFiles["App+SafeDI.swift"] ?? "")")
	}

	@Test(arguments: Route.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwiftRefusesInTheApp_whenActorWouldShareTheLedgerOfTheApp(route: Route, reversed: Bool) async throws {
		for isRootOnMainActor in [false, true] {
			try await expectSwiftRefusesLedger(in: Self.app(route, isLedgerSendable: false, isRootOnMainActor: isRootOnMainActor), isolation: isRootOnMainActor ? "main actor-isolated" : "task-isolated", reversed: reversed)
		}
	}

	@Test(arguments: Route.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPinTheLedgerOfTheApp_whenActorKeepsPinAndLedgerIsSendable(route: Route, reversed: Bool) async throws {
		for isRootOnMainActor in [false, true] {
			try await expectSameValuesAsInOneModule(Self.app(route, isLedgerSendable: true, isRootOnMainActor: isRootOnMainActor), reversed: reversed)
		}
	}

	/// `Pin` is `Sendable`, so its author answers for the ledger in it, and Swift takes the app as in one module.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPinTheLedgerOfTheApp_whenPinIsSendableAndLedgerIsNot(isRootOnMainActor: Bool, reversed: Bool) async throws {
		try await expectSameValuesAsInOneModule(Self.app(.heldByActor, isLedgerSendable: false, isPinSendable: true, isRootOnMainActor: isRootOnMainActor), reversed: reversed)
	}

	/// The app reads the root’s ledger through a lazy wrapper, which is no more `Sendable` than the ledger.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwiftRefusesInTheApp_whenActorWouldShareLazyLedgerOfTheApp(reversed: Bool) async throws {
		try await expectSwiftRefusesLedger(in: Self.app(.heldByActor, isLedgerSendable: true, isLedgerLazy: true, isRootOnMainActor: false), reversed: reversed)
	}

	/// The actor’s level is made in the closure that the app hands the second library’s level.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPinTheLedgerOfTheApp_whenAnotherLibraryFillsPlaceOfActor(reversed: Bool) async throws {
		try await expectSameValuesAsInOneModule(Self.appWhoseActorsPlaceAnotherLibraryFills(isLedgerSendable: true), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwiftRefusesInTheApp_whenAnotherLibraryFillsPlaceOfActorThatWouldShareTheLedger(reversed: Bool) async throws {
		try await expectSwiftRefusesLedger(in: Self.appWhoseActorsPlaceAnotherLibraryFills(isLedgerSendable: false), reversed: reversed)
	}

	/// The member of the library’s level gives the actor’s level away, which holds closures of the app that capture one another.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPinTheLedgerOfThePage_whenActorsBuildEachOther(reversed: Bool) async throws {
		try await expectSameValuesAsInOneModule(Self.appWhoseActorsBuildEachOther, reversed: reversed)
	}

	/// The actor `Sheet` also fills the place of `Frame`, another library type. `Pin` is `Sendable`, so its author answers for the user
	/// in it, and the member that says `sending` has to give the level away though its closure holds the user.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPinTheUserOfItsPage_whenActorAlsoFillsPlaceOfAnotherLibraryAndPinIsSendable(opensNextPage: Bool, reversed: Bool) async throws {
		try await expectSameValuesAsInOneModule(Self.appWhoseActorAlsoFillsPlaceOfAnotherLibrary(isPinSendable: true, opensNextPage: opensNextPage), reversed: reversed)
	}

	/// A `Sendable` builder opens the next page, so SafeDI 2.4.6’s code captured the user in a `@Sendable` function, which Swift refused.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwiftRefusesInTheApp_whenActorAlsoFillsPlaceOfAnotherLibraryAndSendableBuilderOpensNextPage(reversed: Bool) async throws {
		try await expectSwiftRefusesLedger(in: Self.appWhoseActorAlsoFillsPlaceOfAnotherLibrary(isPinSendable: false, opensNextPage: true), naming: "user", reversed: reversed)
	}

	/// `size` pages, each with an actor of its own, whose place the app fills with a `Pin` that reads the app’s ledger, itself or
	/// through a builder of the app’s root. What the check costs grows with the places it is written at.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithThePlaces_whenMoreActorsKeepObjectsOfTheApp(readingBuilder: Bool) async throws {
		var work = [[Int]]()
		for size in [10, 20, 40] {
			let totals = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let output = try await GenerationWork.$observer.withValue(totals.observer) {
				try await executeSafeDIToolMultiModuleTest(
					modules: Self.modulesOfPages(size, readingBuilder: readingBuilder),
					integration: .moduleInfo,
					compileVerification: .skipped,
					checksEveryWorldReport: false,
					filesToDelete: &files,
				)
			}
			let code = try #require(output.modules["App"]?.generatedFiles).values.joined()
			#expect(code.components(separatedBy: "__safeDI_shared(reading: {").count - 1 == size)
			work.append([GenerationWork.Step.answeringReadsFromAbove, .settlingReadsOfRoot].map { step in
				totals.recorded.reduce(0) { $0 + ($1.step == step ? $1.elementCount : 0) }
			})
		}
		for step in work[0].indices {
			#expect(work[0][step] > 0)
			#expect(work[2][step] - work[1][step] == 2 * (work[1][step] - work[0][step]), "\(work)")
		}
	}

	// MARK: Route

	/// How the actor comes to keep the app’s `Pin`, or how `Pin` comes to the ledger.
	enum Route: String, CaseIterable {
		case heldByActor
		/// The actor holds a class that holds the place.
		case throughClass
		/// Another library type builds the actor’s library type.
		case throughLibrary
		/// The actor builds its `Pin` when it needs it.
		case inBuilder
		/// `Pin` builds a note with a builder that the root makes from its ledger.
		case throughSharedBuilder
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects Swift to refuse the code generated for the app’s own module, and to name the ledger.
	private mutating func expectSwiftRefusesLedger(in app: LibraryOwnTreeApp, isolation: String = "task-isolated", naming name: String = "ledger", reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		guard compileVerificationIsEnabled else { return }
		let failure = try #require(output.compilation?.failure)
		#expect(failure.moduleName == "App")
		#expect(failure.standardError.contains("returning \(isolation) '\(name)' as a 'sending' result risks causing data races"), "Unexpected compiler output \(failure.standardError)")
	}

	private mutating func expectSameValuesAsInOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// `Page` builds `Sheet`, an actor and library type, and `Medal`, a type of a second library, fills its place and asks the
	/// app for the `Pin`.
	private static func appWhoseActorsPlaceAnotherLibraryFills(isLedgerSendable: Bool) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(
			name: "actor-whose-place-another-library-fills",
			text: """
			// module: Pages package: Shop
			public protocol Badge {}
			@Instantiable(generateDependencyTree: true)
			public actor Sheet: Instantiable {
				public init(badge: any Badge) {
					self.badge = badge
				}
				@Instantiated public let badge: any Badge
			}
			@Instantiable(generateDependencyTree: true)
			public final class Page: Instantiable {
				public init(sheet: Sheet) {
					self.sheet = sheet
				}
				@Instantiated public let sheet: Sheet
			}
			// module: Streets package: Shop
			import Pages
			public protocol Crest {}
			@Instantiable(generateDependencyTree: true)
			public final class Street: Instantiable {
				public init(page: Page) {
					self.page = page
				}
				@Instantiated public let page: Page
			}
			@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
			public final class Medal: Instantiable, Badge {
				public init(crest: any Crest) {
					self.crest = crest
				}
				@Instantiated public let crest: any Crest
			}
			// module: App package: Shop
			import Pages
			import Streets
			@Instantiable
			public final class Ledger: Instantiable\(isLedgerSendable ? ", @unchecked Sendable" : "") {
				public init() {}
				public var count = 0
			}
			@Instantiable(fulfillingAdditionalTypes: [(any Crest).self])
			public final class Pin: Instantiable, Crest {
				public init(ledger: Ledger) {
					self.ledger = ledger
				}
				@Received public let ledger: Ledger
			}
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(ledger: Ledger, street: Street) {
					self.ledger = ledger; self.street = street
				}
				@Instantiated public let ledger: Ledger
				@Instantiated public let street: Street
			}
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: "Root()",
		)
	}

	/// The page’s actor `Sheet` fills the place of the page’s `Frame` too, whose library knows nothing of it, and `Pin` reads the user
	/// that each page is forwarded.
	private static func appWhoseActorAlsoFillsPlaceOfAnotherLibrary(isPinSendable: Bool, opensNextPage: Bool) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(
			name: "actor-that-also-fills-place-of-another-library",
			text: """
			// module: Frames package: Shop
			public protocol Content: Sendable {}
			public final class User {
				public init() {}
				public var count = 0
			}
			@Instantiable(generateDependencyTree: true)
			public final class Frame: Instantiable {
				public init(content: ErasedInstantiator<(), any Content>) { self.content = content }
				@Instantiated(fulfilledByType: "Sheet") public let content: ErasedInstantiator<(), any Content>
			}
			// module: Pages package: Shop
			import Frames
			public protocol Badge {}
			@Instantiable(generateDependencyTree: true)
			public final class Page: Instantiable {
				public init(\(opensNextPage ? "next: SendableInstantiator<Page>, " : "")sheet: Instantiator<Sheet>, user: User, frame: Frame) { \(opensNextPage ? "self.next = next; " : "")self.sheet = sheet; self.user = user; self.frame = frame }
				\(opensNextPage ? "@Instantiated public let next: SendableInstantiator<Page>" : "")
				@Instantiated public let sheet: Instantiator<Sheet>
				@Forwarded public let user: User
				@Instantiated public let frame: Frame
			}
			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Content).self])
			public actor Sheet: Instantiable, Content {
				public init(badge: any Badge) { self.badge = badge }
				@Instantiated(fulfilledByType: "Pin") public let badge: any Badge
			}
			// module: App package: Shop
			import Frames
			import Pages
			@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
			public final class Pin: Instantiable, Badge\(isPinSendable ? ", @unchecked Sendable" : "") {
				public init(user: User) { self.user = user }
				@Received public let user: User
			}
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(page: SendableInstantiator<Page>) { self.page = page }
				@Instantiated public let page: SendableInstantiator<Page>
			}
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: "Root().page.instantiate(User())",
		)
	}

	/// `Sheet` and `Desk` are actors that build each other, and each has a place for `Pin`, which reads the ledger of the page.
	private static var appWhoseActorsBuildEachOther: LibraryOwnTreeApp {
		LibraryOwnTreeApp(
			name: "actors-that-build-each-other",
			text: """
			// module: Pages package: Shop
			public protocol Badge {}
			@Instantiable
			public final class Ledger: Instantiable, @unchecked Sendable {
				public init() {}
				public var count = 0
			}
			@Instantiable(generateDependencyTree: true)
			public actor Sheet: Instantiable {
				public init(badgeBuilder: ErasedInstantiator<(), any Badge>, deskBuilder: Instantiator<Desk>) { self.badgeBuilder = badgeBuilder; self.deskBuilder = deskBuilder }
				@Instantiated(fulfilledByType: "Pin") public let badgeBuilder: ErasedInstantiator<(), any Badge>
				@Instantiated public let deskBuilder: Instantiator<Desk>
			}
			@Instantiable
			public actor Desk: Instantiable {
				public init(badge: any Badge, sheetBuilder: Instantiator<Sheet>) { self.badge = badge; self.sheetBuilder = sheetBuilder }
				@Instantiated(fulfilledByType: "Pin") public let badge: any Badge
				@Instantiated public let sheetBuilder: Instantiator<Sheet>
			}
			@Instantiable(generateDependencyTree: true)
			public final class Page: Instantiable {
				public init(ledger: Ledger, sheetBuilder: Instantiator<Sheet>) { self.ledger = ledger; self.sheetBuilder = sheetBuilder }
				@Forwarded public let ledger: Ledger
				@Instantiated public let sheetBuilder: Instantiator<Sheet>
			}
			// module: App package: Shop
			import Pages
			@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
			public final class Pin: Instantiable, Badge {
				public init(ledger: Ledger) { self.ledger = ledger }
				@Received public let ledger: Ledger
			}
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
				@Instantiated public let pageBuilder: Instantiator<Page>
			}
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: "Root().pageBuilder.instantiate(Ledger())",
		)
	}

	private static func modulesOfPages(_ size: Int, readingBuilder: Bool) -> [ModuleFixture] {
		func actor(_ index: Int) -> String {
			"""
			@Instantiable(generateDependencyTree: true)
			public actor Sheet\(index): Instantiable {
				public init(badge: any Badge\(index)) { self.badge = badge }
				@Instantiated public let badge: any Badge\(index)
			}
			"""
		}
		return [
			ModuleFixture(
				name: "Pages",
				packageName: "shop",
				swiftFileContent: (0..<size).flatMap { index in
					[
						"public protocol Badge\(index) {}",
						actor(index),
						seamFixtureType(named: "Page\(index)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let sheet: Sheet\(index)"]),
					]
				},
			),
			ModuleFixture(
				name: "App",
				packageName: "shop",
				swiftFileContent: [
					seamFixtureType(named: "Ledger", isFinalClass: true, declarations: []),
					"import Pages\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let ledger: Ledger"]
						+ (readingBuilder ? (0..<size).map { "@Instantiated public let noteBuilder\($0): Instantiator<Note\($0)>" } : [])
						+ (0..<size).map { "@Instantiated public let page\($0): Page\($0)" }),
				] + (0..<size).flatMap { index in
					[
						seamFixtureType(named: "Note\(index)", isFinalClass: true, declarations: ["@Received public let ledger: Ledger"]),
						"import Pages\n" + seamFixtureType(named: "Pin\(index)", isFinalClass: true, declarations: [readingBuilder ? "@Received public let noteBuilder\(index): Instantiator<Note\(index)>" : "@Received public let ledger: Ledger"], conformances: ", Badge\(index)")
							.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Badge\(index)).self])\n"),
					]
				},
				dependencies: ["Pages"],
			),
		]
	}

	private static func app(_ route: Route, isLedgerSendable: Bool, isLedgerLazy: Bool = false, isPinSendable: Bool = false, isRootOnMainActor: Bool) -> LibraryOwnTreeApp {
		let (label, type) = switch route {
		case .heldByActor, .throughLibrary, .throughSharedBuilder: ("badge", "any Badge")
		case .throughClass: ("tray", "Tray")
		case .inBuilder: ("badgeBuilder", "SendableErasedInstantiator<(), any Badge>")
		}
		let fulfilled = route == .inBuilder ? "(fulfilledByType: \"Pin\")" : ""
		let readsBuilder = route == .throughSharedBuilder
		let page = route == .throughLibrary ? ("desk", "Desk") : ("page", "Page")
		let ledger = isLedgerLazy ? "LazilyInstantiated<Ledger>" : "Ledger"
		let pin = readsBuilder ? ("noteBuilder", "Instantiator<Note>") : ("ledger", ledger)
		return LibraryOwnTreeApp(
			name: "actor-that-keeps-object-of-the-app",
			text: """
			// module: Pages package: Shop
			public protocol Badge {}
			@Instantiable
			public final class Tray: Instantiable {
				public init(badge: any Badge) { self.badge = badge }
				@Instantiated public let badge: any Badge
			}
			@Instantiable(generateDependencyTree: true)
			public actor Sheet: Instantiable {
				public init(\(label): \(type)) { self.\(label) = \(label) }
				@Instantiated\(fulfilled) public let \(label): \(type)
			}
			@Instantiable(generateDependencyTree: true)
			public final class Page: Instantiable {
				public init(sheet: Sheet) { self.sheet = sheet }
				@Instantiated public let sheet: Sheet
			}
			// module: Desks package: Shop
			import Pages
			@Instantiable(generateDependencyTree: true)
			public final class Desk: Instantiable {
				public init(page: Page) { self.page = page }
				@Instantiated public let page: Page
			}
			// module: App package: Shop
			import Desks
			import Pages
			@Instantiable
			public final class Ledger: Instantiable\(isLedgerSendable ? ", Sendable" : "") {
				public init() {}
				\(isLedgerSendable ? "public let entries = 0" : "public var entries = 0")
			}
			@Instantiable
			public final class Note: Instantiable {
				public init(ledger: Ledger) { self.ledger = ledger }
				@Received public let ledger: Ledger
			}
			@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
			public final class Pin: Instantiable, Badge\(isPinSendable ? ", @unchecked Sendable" : "") {
				public init(\(pin.0): \(pin.1)) { self.\(pin.0) = \(pin.0) }
				@Received public let \(pin.0): \(pin.1)
			}
			@Instantiable(isRoot: true)
			\(isRootOnMainActor ? "@MainActor " : "")public final class Root: Instantiable {
				public init(ledger: \(ledger), \(readsBuilder ? "noteBuilder: Instantiator<Note>, " : "")\(page.0): \(page.1)) { self.ledger = ledger; \(readsBuilder ? "self.noteBuilder = noteBuilder; " : "")self.\(page.0) = \(page.0) }
				@Instantiated public let ledger: \(ledger)
				\(readsBuilder ? "@Instantiated public let noteBuilder: Instantiator<Note>" : "")
				@Instantiated public let \(page.0): \(page.1)
			}
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: "Root()",
		)
	}
}
