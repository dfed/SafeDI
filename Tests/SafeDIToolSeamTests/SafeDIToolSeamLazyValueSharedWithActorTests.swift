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

/// A library’s `actor` with an open place, which the app fills with a `Pin` that reads a ledger which the library holds in a lazy
/// wrapper. Swift is asked about what the `actor` keeps of the ledger: the ledger alone where the `Pin` is built while the `actor`
/// is, and what creates it for every thread, which its library’s wrapper carries, where the `actor` keeps something that reads it
/// later.
struct SafeDIToolSeamLazyValueSharedWithActorTests: ~Copyable {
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

	@Test(arguments: [App(), App(reader: .renamed), App(reader: .child), App(reader: .grandchild), App(place: .ofTypeHeldByActor), App(place: .ofTypeHeldByActor, reader: .child)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPinTheLazyLedgerOfItsPanel_whenActorKeepsTheLedgerAlone(app: App, reversed: Bool) async throws {
		let app = app.libraryApp
		var files = [URL]()
		defer { filesToDelete += files }
		// One module hands the wrapper to a function of its own, which Swift 6 takes for one that may keep it.
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed, swiftLanguageMode: "5"), probe: app.probe, filesToDelete: &files)
	}

	/// The `actor` keeps something that reads the ledger later: the same one that the library’s `Panel` holds, created by whoever
	/// reads it first.
	@Test(arguments: appsKeepingTheWrapper, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPinTheLazyLedgerOfItsPanel_whenActorKeepsWhatReadsItLater(app: App, reversed: Bool) async throws {
		let app = app.libraryApp
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed, swiftLanguageMode: "5"), probe: app.probe, filesToDelete: &files)
	}

	/// A class that isn’t `Sendable`, whatever keeps it.
	@Test(arguments: [
		App(isLedgerSendable: false),
		App(reader: .renamed, isLedgerSendable: false),
		App(reader: .grandchild, isLedgerSendable: false),
		App(place: .ofTypeHeldByActor, isLedgerSendable: false),
	] + appsKeepingTheWrapper.map(\.withLedgerThatIsNotSendable), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwiftRefusesInTheApp_whenActorWouldShareTheLazyLedgerOfThePanel(app: App, reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.libraryApp.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		guard compileVerificationIsEnabled else { return }
		let failure = try #require(output.compilation?.failure)
		#expect(failure.moduleName == "App")
		#expect(failure.standardError.contains("'ledger' as a 'sending' result risks causing data races"), "Unexpected compiler output \(failure.standardError)")
	}

	/// What the library creates the ledger in. A superclass, a protocol or an attribute that SafeDI doesn’t know may put the
	/// ledger on a global actor, where no other thread may create it, until its initializer is spelled `nonisolated`.
	@Test(arguments: [
		(ledger: App.Ledger.plain, isShared: true),
		(ledger: .conformingToProtocol, isShared: false),
		(ledger: .conformingToProtocolWithNonisolatedInitializer, isShared: true),
		(ledger: .withUnknownAttribute, isShared: false),
		(ledger: .withDependency, isShared: false),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_createsLedgerForEveryThread_whenDeclarationSaysThatAnyThreadMayCreateIt(ledger: App.Ledger, isShared: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: App(reader: .wrapper, declaredLedger: ledger).libraryApp.modules(reversed: false), integration: .moduleInfo, compileVerification: isShared ? .recordingIssues : .skipped, filesToDelete: &filesToDelete)

		let code = try #require(output.modules["Pages"]?.generatedFiles).values.joined(separator: "\n").split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
		#expect(Set(code.filter { $0.hasPrefix("let ledger") }) == [isShared
				? "let ledger = LazilyInstantiated<Ledger>(__safeDI_sharedValue: __safeDI_SharedLazyValue { Ledger() })"
				: "let ledger = LazilyInstantiated<Ledger>(__safeDI_ledger)"])
	}

	/// What the comment above such a line tells an app to do.
	@Test(arguments: [
		App(reader: .childInBuilder, wrapper: "SendableLazilyInstantiated"),
		App(reader: .wrapper, wrapper: "SendableLazilyInstantiated"),
		App(reader: .renamedWrapper, wrapper: "SendableLazilyInstantiated"),
		App(reader: .childWithWrapper, wrapper: "SendableLazilyInstantiated"),
		App(place: .ofTypeInBuilder, wrapper: "SendableLazilyInstantiated"),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwiftCompiles_whenActorKeepsSendableWrapperOfSendableLedger(app: App, reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.libraryApp.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		guard compileVerificationIsEnabled else { return }
		#expect(try #require(output.compilation).failure == nil)
	}

	/// What the comment tells an app to do that supports systems without `SendableLazilyInstantiated`: hold the ledger itself.
	@Test(arguments: [
		App(isLedgerLazy: false),
		App(reader: .childInBuilder, isLedgerLazy: false),
		App(place: .ofTypeInBuilder, isLedgerLazy: false),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwiftCompiles_whenPanelHoldsSendableLedgerItself(app: App, reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.libraryApp.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		guard compileVerificationIsEnabled else { return }
		#expect(try #require(output.compilation).failure == nil)
	}

	/// The comment doesn’t suggest this, since the `Pin` then no longer reads the ledger of the `Panel`. It needs nothing of the
	/// ledger’s type.
	@Test(arguments: [App(reader: .own, isLedgerSendable: false), App(place: .ofTypeInBuilder, reader: .own, isLedgerSendable: false)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwiftCompiles_whenPinInstantiatesItsOwnLedger(app: App, reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.libraryApp.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		guard compileVerificationIsEnabled else { return }
		#expect(try #require(output.compilation).failure == nil)
	}

	/// The lines that Swift checks, each under a comment on what to do about its error.
	@Test(arguments: [
		(app: App(), lines: [
			"// The actor `Sheet` keeps this `Pin`. If Swift reports that a value read here risks causing data races, make the value’s type `Sendable`.",
			".init(badge: { _ in let object = __safeDI_shared(reading: { ledger.instance }) { Pin(ledger: ledger.instance) }; return object })",
		]),
		(app: App(reader: .childInBuilder), lines: [
			"// The actor `Sheet` keeps this `Pin`. If Swift reports that a value read here risks causing data races, make the value’s type `Sendable`.",
			".init(badge: { _ in let object = __safeDI_shared(reading: { ledger }) { __safeDI_badge(ledger: ledger) }; return object })",
		]),
		(app: App(reader: .wrapper), lines: [
			"// The actor `Sheet` keeps this `Pin`. If Swift reports that a value read here risks causing data races, make the value’s type `Sendable`.",
			".init(badge: { _ in let object = __safeDI_shared(reading: { ledger }) { Pin(ledger: LazilyInstantiated<Ledger>(__safeDI_sharedValue: ledger)) }; return object })",
		]),
		(app: App(reader: .childWithWrapper), lines: [
			"// The actor `Sheet` keeps this `Pin`. If Swift reports that a value read here risks causing data races, make the value’s type `Sendable`.",
			".init(badge: { _ in let object = __safeDI_shared(reading: { ledger }) { __safeDI_badge(ledger: ledger) }; return object })",
		]),
		(app: App(reader: .wrapper, isLedgerSendable: false), lines: [
			"// The actor `Sheet` keeps this `Pin`. If Swift reports that a value read here risks causing data races, make the value’s type `Sendable` and declare a lazy value as a `SendableLazilyInstantiated`, or as the value itself where the app supports systems before iOS 18 or macOS 15.",
			".init(badge: { _ in let object = __safeDI_shared(reading: { ledger }) { Pin(ledger: ledger) }; return object })",
		]),
		(app: App(reader: .wrapper, wrapper: "SendableLazilyInstantiated"), lines: [
			"// The actor `Sheet` keeps this `Pin`. If Swift reports that a value read here risks causing data races, make the value’s type `Sendable`.",
			".init(badge: { _ in let object = __safeDI_shared(reading: { ledger }) { Pin(ledger: ledger) }; return object })",
		]),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_checksWhatTheActorKeeps_whenLedgerIsLazy(app: App, lines: [String]) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.libraryApp.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)

		let code = try #require(output.modules["App"]?.generatedFiles).values.joined(separator: "\n").split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
		let checked = code.indices.filter { code[$0].contains("reading: {") }.flatMap { [code[$0 - 1], code[$0]] }
		// The function that holds the lines is written once for each language mode.
		#expect(checked == lines + lines)
	}

	/// The `actor` holds a chain of `size` types, each with a place of its own, or a place beneath the last alone. Which places are
	/// built with the `actor` is asked of the properties that lead to them, each once.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheTypes_whenActorHoldsLongChainOfThem(eachHasPlace: Bool) async throws {
		var work = [Int]()
		for size in [10, 20, 40] {
			let totals = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			try await GenerationWork.$observer.withValue(totals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: App(place: .beneathChain(length: size, eachHasPlace: eachHasPlace)).libraryApp.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			work.append(totals.recorded.reduce(0) { $0 + ($1.step == .findingPlacesBuiltWithActors ? $1.elementCount : 0) })
		}
		#expect(work == (eachHasPlace ? [51, 101, 201] : [33, 63, 123]))
	}

	/// The library’s `Panel` holds `size` more lazy values beside the ledger. Which of them the library creates for every thread is
	/// asked of each once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheLazyValues_whenPanelHoldsManyBesideTheActor() async throws {
		var work = [Int]()
		for size in [10, 20, 40] {
			let totals = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			try await GenerationWork.$observer.withValue(totals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: App(reader: .wrapper, otherLazyValueCount: size).libraryApp.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			work.append(totals.recorded.reduce(0) { $0 + ($1.step == .declaringLevelsOfHoleTypes ? $1.elementCount : 0) })
		}
		#expect(work == [116, 156, 236])
	}

	// MARK: App

	/// The apps in which the `actor` keeps the wrapper, whether in the `Pin` or in a builder of its own.
	static let appsKeepingTheWrapper = [
		App(reader: .wrapper),
		App(reader: .renamedWrapper),
		App(reader: .childWithWrapper),
		App(reader: .childInBuilder),
		App(reader: .lazyChild),
		App(place: .ofTypeInBuilder),
		App(place: .ofLazyType),
	]

	struct App: CustomTestStringConvertible {
		/// Where the place stands that the app fills with a `Pin`.
		enum Place {
			case ofActor
			/// The place of `Tile`, which the actor holds.
			case ofTypeHeldByActor
			case ofTypeInBuilder
			case ofLazyType
			/// The place of the last of `length` types, each held by the one before it, or of each.
			case beneathChain(length: Int, eachHasPlace: Bool)
		}

		/// What of the `Pin` reads the ledger.
		enum Reader {
			case pin
			/// The `Pin`, under a name of its own.
			case renamed
			case child
			case grandchild
			case childInBuilder
			case lazyChild
			/// The `Pin`, which instantiates a ledger of its own.
			case own
			/// The `Pin` itself, which takes the wrapper.
			case wrapper
			/// The same under a name of its own.
			case renamedWrapper
			/// The child of the `Pin`, which takes the wrapper.
			case childWithWrapper
		}

		/// How the library declares the ledger.
		enum Ledger {
			case plain
			case conformingToProtocol
			case conformingToProtocolWithNonisolatedInitializer
			case withUnknownAttribute
			case withDependency
		}

		var place = Place.ofActor
		var reader = Reader.pin
		var declaredLedger = Ledger.plain
		/// How many lazy values the library’s `Panel` holds besides the ledger.
		var otherLazyValueCount = 0
		var isLedgerSendable = true
		/// Whether the library’s `Panel` holds the ledger in a `wrapper`.
		var isLedgerLazy = true
		var wrapper = "LazilyInstantiated"

		var withLedgerThatIsNotSendable: Self {
			var app = self
			app.isLedgerSendable = false
			return app
		}

		var testDescription: String {
			"\(place), \(reader), \(isLedgerSendable ? "Sendable" : "not Sendable"), \(isLedgerLazy ? wrapper : "not lazy")"
		}

		var libraryApp: LibraryOwnTreeApp {
			func type(_ name: String, _ declarations: [String], attribute: String = "@Instantiable", kind: String = "public final class", conformances: String = "") -> String {
				let properties = declarations.map { $0.components(separatedBy: "let ")[1] }
				let labels = properties.map { $0.prefix { $0 != ":" } }
				return """
				\(attribute)
				\(kind) \(name): Instantiable\(conformances) {
					public init(\(properties.joined(separator: ", "))) { \(labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }
				\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
				}
				"""
			}
			let badge = "@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?"
			let heldByActor: (declaration: String, types: [String]) = switch place {
			case .ofActor: (badge, [])
			case .ofTypeHeldByActor: ("@Instantiated public let tile: Tile", [type("Tile", [badge])])
			case .ofTypeInBuilder: ("@Instantiated public let tileBuilder: Instantiator<Tile>", [type("Tile", [badge])])
			case .ofLazyType: ("@Instantiated public let tile: LazilyInstantiated<Tile>", [type("Tile", [badge])])
			case let .beneathChain(length, eachHasPlace):
				("@Instantiated public let tile0: Tile0", (0..<length).map { index in
					type("Tile\(index)", (index + 1 < length ? ["@Instantiated public let tile\(index + 1): Tile\(index + 1)"] : []) + (index + 1 == length || eachHasPlace ? [badge] : []))
				})
			}
			let ledger = "@Received public let ledger: Ledger"
			let ofPin: (declaration: String, types: [String]) = switch reader {
			case .pin: (ledger, [])
			case .renamed: ("@Received(fulfilledByDependencyNamed: \"ledger\", ofType: Ledger.self) public let book: Ledger", [])
			case .child: ("@Instantiated public let child: Child", [type("Child", [ledger])])
			case .grandchild: ("@Instantiated public let child: Child", [type("Child", ["@Instantiated public let grandchild: Grandchild"]), type("Grandchild", [ledger])])
			case .childInBuilder: ("@Instantiated public let childBuilder: Instantiator<Child>", [type("Child", [ledger])])
			case .lazyChild: ("@Instantiated public let child: LazilyInstantiated<Child>", [type("Child", [ledger])])
			case .own: ("@Instantiated public let ledger: Ledger", [])
			case .wrapper: ("@Received public let ledger: \(wrapper)<Ledger>", [])
			case .renamedWrapper: ("@Received(fulfilledByDependencyNamed: \"ledger\", ofType: \(wrapper)<Ledger>.self) public let book: \(wrapper)<Ledger>", [])
			case .childWithWrapper: ("@Instantiated public let child: Child", [type("Child", ["@Received public let ledger: \(wrapper)<Ledger>"])])
			}
			let library = "@Instantiable(generateDependencyTree: true)"
			let propertiesOfLedger = declaredLedger == .withDependency ? ["@Instantiated public let clock: Clock"] : []
			let attributeOfLedger = declaredLedger == .withUnknownAttribute ? "@dynamicMemberLookup @Instantiable" : "@Instantiable"
			let plainLedger = type("Ledger", propertiesOfLedger, attribute: attributeOfLedger, conformances: isLedgerSendable ? ", Sendable" : "")
			let declarationsOfLedger: [String] = switch declaredLedger {
			case .plain: [plainLedger]
			case .conformingToProtocol: ["@MainActor public protocol Counted {}", plainLedger.replacingOccurrences(of: ", Sendable", with: ", Sendable, Counted")]
			case .conformingToProtocolWithNonisolatedInitializer: ["@MainActor public protocol Counted {}", plainLedger.replacingOccurrences(of: ", Sendable", with: ", Sendable, Counted").replacingOccurrences(of: "public init", with: "public nonisolated init")]
			case .withUnknownAttribute: [plainLedger.replacingOccurrences(of: "\tpublic init() {", with: "\tpublic subscript(dynamicMember _: String) -> Int { 0 }\n\tpublic init() {")]
			case .withDependency: [plainLedger, type("Clock", [], conformances: ", Sendable")]
			}
			var modules = [
				"// module: Frames package: Shop\npublic protocol Content: AnyObject, Sendable {}",
				type("Frame", ["@Instantiated public let content: any Content"], attribute: library),
				"// module: Pages package: Shop\nimport Frames\npublic protocol Badge: AnyObject {}",
			]
			modules += declarationsOfLedger
			modules += (0..<otherLazyValueCount).map { type("Note\($0)", [], conformances: ", Sendable") }
			let otherLazyValues = (0..<otherLazyValueCount).map { "@Instantiated public let note\($0): LazilyInstantiated<Note\($0)>" }
			modules += [
				type("Panel", ["@Instantiated public let shelf: Shelf", "@Instantiated public let ledger: \(isLedgerLazy ? "\(wrapper)<Ledger>" : "Ledger")"] + otherLazyValues),
				type("Shelf", ["@Instantiated public let frame: Frame"]),
				type("Page", ["@Instantiated public let panelBuilder: Instantiator<Panel>"], attribute: library),
				type("Sheet", [heldByActor.declaration], attribute: "@Instantiable(fulfillingAdditionalTypes: [(any Content).self])", kind: "public actor", conformances: ", Content"),
			]
			modules += heldByActor.types
			modules += [
				"// module: App package: Shop\nimport Pages",
				type("Pin", [ofPin.declaration], attribute: "@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])", conformances: ", Badge"),
			]
			modules += ofPin.types
			modules.append(type("Root", ["@Instantiated public let page: Page"], attribute: "@Instantiable(isRoot: true)"))
			return LibraryOwnTreeApp(
				name: "actor-that-keeps-lazy-value",
				text: modules.joined(separator: "\n"),
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
				openedValues: "Root()",
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
