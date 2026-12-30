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

/// Two rooms of a library build the same `actor`, whose open place the app fills with a `Pin`. One room hands the `actor` a lazy
/// value in a `LazilyInstantiated`, so the app’s functions take that wrapper, and the other room has the value in another form. The
/// app makes the wrapper there. A `LazilyInstantiated` has no lock, so no two actors may read one that generated code made.
struct SafeDIToolSeamLazyWrapperForEachActorTests: ~Copyable {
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

	/// What the second room has is held once more for each `actor` that it builds, by that actor’s own wrapper: actors that share
	/// one wrapper would add none. Two of them then read it at the same time, each on a thread of its own, which would race for a
	/// wrapper they share.
	@Test(arguments: App.HeldBySecondRoom.allCases.flatMap { held in App.Actor.allCases.map { App(heldBySecondRoom: held, actor: $0) } + [App(heldBySecondRoom: held, valuesBesideLedger: 8)] }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEachActorWrapperOfItsOwn_whenAnotherRoomHandsItsActorsTheLedgerInPlainWrapper(app: App, reversed: Bool) async throws {
		let app = app.libraryApp
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// The library reads the level of its `actor` once, before the builder, so its actors share the level but no wrapper.
	@Test(arguments: App.HeldBySecondRoom.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEachActorWrapperOfItsOwn_whenOnlyTheLibrariesAreCompiledInSwift6Mode(held: App.HeldBySecondRoom, reversed: Bool) async throws {
		let app = App(heldBySecondRoom: held).libraryApp
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed, swiftLanguageMode: "6").dropLast() + app.modules(reversed: reversed).suffix(1), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// A ledger that isn’t `Sendable` would be one for all actors, whichever wrapper holds it, and an `actor` that reads it later keeps
	/// a wrapper that isn’t `Sendable`, which the first room hands to each of its actors.
	@Test(arguments: [
		App(isLedgerSendable: false, reader: .pin),
		App(heldBySecondRoom: .wrapperOfInstanceThatMayBeMissing, isLedgerSendable: false, reader: .pin),
		App(),
		App(isLedgerSendable: false),
		App(heldBySecondRoom: .sendableWrapper),
		App(heldBySecondRoom: .wrapperOfInstanceThatMayBeMissing),
		App(heldBySecondRoom: .wrapperOfInstanceThatMayBeMissing, isLedgerSendable: false),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwift6RefusesInTheApp_whenActorsWouldShareWhatIsNotSendable(app: App, reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.libraryApp.modules(reversed: reversed, swiftLanguageMode: "6"), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		guard compileVerificationIsEnabled else { return }
		let failure = try #require(output.compilation?.failure)
		#expect(failure.moduleName == "App")
		// Swift 6.2.3 writes “returning task-isolated 'ledger' as a 'sending' result …”, and Swift 6.4.4 leaves out “task-isolated”.
		#expect(failure.standardError.contains("'ledger' as a 'sending' result risks causing data races"), "Unexpected compiler output \(failure.standardError)")
	}

	/// The `Pin` takes the ledger while its `actor` is built and keeps no wrapper. Where the `Pin` declares itself `Sendable`, its
	/// author vouches for what it holds.
	@Test(arguments: [
		App(reader: .pin),
		App(heldBySecondRoom: .sendableWrapper, reader: .pin),
		App(heldBySecondRoom: .wrapperOfInstanceThatMayBeMissing, reader: .pin),
		App(isLedgerSendable: false, reader: .sendablePin),
		App(heldBySecondRoom: .wrapperOfInstanceThatMayBeMissing, isLedgerSendable: false, reader: .sendablePin),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwift6Compiles_whenActorsShareOnlyWhatMayBeShared(app: App, reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.libraryApp.modules(reversed: reversed, swiftLanguageMode: "6"), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		guard compileVerificationIsEnabled else { return }
		#expect(try #require(output.compilation).failure == nil)
	}

	/// The app’s functions take a closure that returns the wrapper, which each object calls once it is built.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsTheClosureThatReturnsTheWrapperWhereEachObjectIsBuilt_whenRoomHasTheInstance() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: App(reader: .pin).libraryApp.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Foundation)
		import Foundation
		#endif
		#if canImport(Pages)
		import Pages
		import class Pages.Ledger
		#endif

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_shared<Read, Object: Sendable>(reading _: () -> Read, _ make: () -> Object) -> Object { make() }
		        @Sendable nonisolated func __safeDI_shared<Read, Object>(reading _: () -> sending Read, _ make: () -> Object) -> Object { make() }
		        @Sendable nonisolated func __safeDI_shared<Instance>(readingInstanceOf wrapper: () -> LazilyInstantiated<Instance>) -> Instance { wrapper().instance }
		        @Sendable nonisolated func __safeDI_shared<Level>(_ make: () -> Level) -> sending Level { make() }
		        func __safeDI_pin_BadgeBuilder() -> __safeDI_Pages_Page.__safeDI_Pin_BadgeCarrier<any Badge> {
		            .init(buildFirstRoom: __safeDI_buildFirstRoom(), buildSecondRoom: __safeDI_buildSecondRoom())
		        }
		        func __safeDI_buildFirstRoom() -> __safeDI_Pages_FirstRoom.__safeDI_Pin_BadgeCarrier<any Badge> {
		            .init(builder: { values_ledger in __safeDI_shared { __safeDI_builder(ledger: { values_ledger }) } })
		        }
		        #if swift(>=6)
		        nonisolated func __safeDI_builder(ledger: @escaping () -> LazilyInstantiated<Ledger>) -> __safeDI_Pages_Sheet.__safeDI_Pin_BadgeCarrier<any Badge> {
		            // The actor `Sheet` keeps this `Pin`. If Swift reports that a value read here risks causing data races, have `Pin` instantiate its own, or make the value’s type `Sendable`.
		            .init(badge: { let object = __safeDI_shared(reading: { __safeDI_shared(readingInstanceOf: ledger) }) { Pin(ledger: ledger().instance) }; return object })
		        }
		        #else
		        func __safeDI_builder(ledger: @escaping () -> LazilyInstantiated<Ledger>) -> __safeDI_Pages_Sheet.__safeDI_Pin_BadgeCarrier<any Badge> {
		            // The actor `Sheet` keeps this `Pin`. If Swift reports that a value read here risks causing data races, have `Pin` instantiate its own, or make the value’s type `Sendable`.
		            .init(badge: { let object = __safeDI_shared(reading: { __safeDI_shared(readingInstanceOf: ledger) }) { Pin(ledger: ledger().instance) }; return object })
		        }
		        #endif
		        func __safeDI_buildSecondRoom() -> __safeDI_Pages_SecondRoom.__safeDI_Pin_BadgeCarrier<any Badge> {
		            .init(builder: { values_ledger in __safeDI_shared { __safeDI_builder(ledger: { LazilyInstantiated<Ledger> { values_ledger } }) } })
		        }
		        func __safeDI_page() -> Page {
		            _ = Page.__safeDI_Page_046EC734922DF666.self // If this line does not compile, compile the code SafeDI generates for module Pages into Pages: under Bazel, add Pages’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Page(__safeDI_pin_BadgeBuilder: __safeDI_pin_BadgeBuilder())
		        }
		        let page: Page = __safeDI_page()
		        self.init(page: page)
		    }
		}
		""", "Unexpected output \(output.modules["App"]?.generatedFiles["App.swift"] ?? "")")
	}

	/// `size` pairs of rooms, or a chain of `size` classes between a room and its `actor`: each level is looked at as often as in a
	/// smaller app.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheApp_whenMoreRoomsOrLongerChainsLeadToActors(isChain: Bool) async throws {
		var work = [Int]()
		for size in [10, 20, 40] {
			let totals = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			try await GenerationWork.$observer.withValue(totals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: (isChain ? App(actor: .beneathChain(length: size)) : App(pairsOfRooms: size)).libraryApp.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			work.append(totals.recorded.reduce(0) { $0 + ($1.step == .settlingReadsOfRoot ? $1.elementCount : 0) })
		}
		#expect(work[0] > 0)
		#expect(work[2] - work[1] == 2 * (work[1] - work[0]), "\(work)")
	}

	// MARK: App

	struct App: CustomTestStringConvertible {
		/// What the second room has where the first has a `LazilyInstantiated` of the ledger.
		enum HeldBySecondRoom: CaseIterable {
			case instance
			case sendableWrapper
			/// A `LazilyInstantiated` of the ledger, where the first room’s may hold none.
			case wrapperOfInstanceThatMayBeMissing
		}

		/// Where the `actor` stands that the rooms build.
		enum Actor: CaseIterable {
			case ofRoom
			/// `Desk`, a class that each room builds, holds it.
			case ofClass
			/// The same, where `Desk` is a library type too.
			case ofLibraryClass
			/// The last of `length` classes holds it, each of which holds the next.
			case beneathChain(length: Int)

			static let allCases = [ofRoom, ofClass, ofLibraryClass]
		}

		/// What of the `Pin` reads the ledger.
		enum Reader {
			/// A child that the `Pin` builds lazily, so that the `actor` keeps the wrapper.
			case lazyChild
			case pin
			/// The `Pin`, which declares itself `Sendable`.
			case sendablePin
		}

		var heldBySecondRoom = HeldBySecondRoom.instance
		var actor = Actor.ofRoom
		var isLedgerSendable = true
		var reader = Reader.lazyChild
		var pairsOfRooms = 1
		/// How many values the second room is forwarded beside the ledger. The library hands eight and more in a struct.
		var valuesBesideLedger = 0

		var testDescription: String {
			"\(heldBySecondRoom), \(actor), \(isLedgerSendable ? "Sendable" : "not Sendable"), \(reader), \(valuesBesideLedger) values beside the ledger"
		}

		var libraryApp: LibraryOwnTreeApp {
			func type(_ name: String, _ declarations: [String], attribute: String = "@Instantiable", kind: String = "public final class", conformances: String = "", function: String? = nil) -> String {
				let properties = declarations.map { $0.components(separatedBy: "let ")[1] }
				let labels = properties.map { $0.prefix { $0 != ":" } }
				return """
				\(attribute)
				\(kind) \(name): Instantiable\(conformances) {
					public init(\(properties.joined(separator: ", "))) { \(labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }
				\((declarations + (function.map { [$0] } ?? [])).map { "\t\($0)" }.joined(separator: "\n"))
				}
				"""
			}
			let library = "@Instantiable(generateDependencyTree: true)"
			let held: (first: String, second: String, sample: String) = switch heldBySecondRoom {
			case .instance: ("LazilyInstantiated<Ledger>", "Ledger", "Ledger()")
			case .sendableWrapper: ("LazilyInstantiated<Ledger>", "SendableLazilyInstantiated<Ledger>", "SendableLazilyInstantiated { Ledger() }")
			case .wrapperOfInstanceThatMayBeMissing: ("LazilyInstantiated<Ledger?>", "LazilyInstantiated<Ledger>", "LazilyInstantiated { Ledger() }")
			}
			let readsLedger = switch heldBySecondRoom {
			case .instance, .sendableWrapper: "@Received public let ledger: Ledger"
			case .wrapperOfInstanceThatMayBeMissing: "@Received(onlyIfAvailable: true) public let ledger: Ledger?"
			}
			let builtByRoom: (type: String, others: [String]) = switch actor {
			case .ofRoom: ("Sheet", [])
			case .ofClass: ("Desk", [type("Desk", ["@Instantiated public let sheet: Sheet"])])
			case .ofLibraryClass: ("Desk", [type("Desk", ["@Instantiated public let sheet: Sheet"], attribute: library)])
			case let .beneathChain(length):
				("Desk0", (0..<length).map { index in
					type("Desk\(index)", [index + 1 == length ? "@Instantiated public let sheet: Sheet" : "@Instantiated public let desk\(index + 1): Desk\(index + 1)"], attribute: library)
				})
			}
			func room(_ name: String, forwarding ledger: String, valuesBeside: Int) -> String {
				type(name, ["@Forwarded public let ledger: \(ledger)"] + (0..<valuesBeside).map { "@Forwarded public let number\($0): Int" } + ["@Instantiated public let builder: Instantiator<\(builtByRoom.type)>"], attribute: library)
			}
			let suffixes = pairsOfRooms == 1 ? [""] : (0..<pairsOfRooms).map { "\($0)" }
			let rooms: [(name: String, ledger: String)] = suffixes.flatMap { [("FirstRoom\($0)", held.first), ("SecondRoom\($0)", held.second)] }
			let ofPin: (declaration: String, read: String, types: [String]) = switch reader {
			case .lazyChild: ("@Instantiated public let child: LazilyInstantiated<Child>", "child.instance", [type("Child", [readsLedger])])
			case .pin, .sendablePin: (readsLedger, "ledger", [])
			}
			let forwarded = valuesBesideLedger == 0 ? held.sample : "(\((["ledger: \(held.sample)"] + (0..<valuesBesideLedger).map { "number\($0): \($0)" }).joined(separator: ", ")))"
			let pathToSheet = switch actor {
			case .ofRoom: ""
			case .ofClass, .ofLibraryClass: ".sheet"
			case let .beneathChain(length): (1..<length).map { ".desk\($0)" }.joined() + ".sheet"
			}
			var modules = ["""
			// module: Pages package: Shop
			import Foundation
			public protocol Badge { func read() }
			/// Lets two threads go on once both have come.
			public final class Meeting: @unchecked Sendable {
				private let condition = NSCondition()
				private var count = 0
				public init() {}
				public func join() {
					condition.lock()
					defer { condition.unlock() }
					count += 1
					condition.broadcast()
					while count < 2 { condition.wait() }
				}
			}
			"""]
			modules.append(type("Ledger", [], conformances: isLedgerSendable ? ", @unchecked Sendable" : ""))
			modules.append(type("Sheet", ["@Instantiated(fulfilledByType: \"Pin\") public let badge: any Badge"], attribute: library, kind: "public actor", function: "public func read(meetingIn meeting: Meeting) { meeting.join(); badge.read() }"))
			modules += builtByRoom.others
			modules += rooms.map { room($0.name, forwarding: $0.ledger, valuesBeside: $0.name.hasPrefix("Second") ? valuesBesideLedger : 0) }
			modules.append(type("Page", rooms.map { "@Instantiated public let build\($0.name): Instantiator<\($0.name)>" }, attribute: library))
			modules.append("// module: App package: Shop\nimport Foundation\nimport Pages")
			modules.append(type("Pin", [ofPin.declaration], attribute: "@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])", conformances: reader == .sendablePin ? ", @unchecked Sendable, Badge" : ", Badge", function: "public func read() { _ = \(ofPin.read) }"))
			modules += ofPin.types
			modules.append(type("Root", ["@Instantiated public let page: Page"], attribute: "@Instantiable(isRoot: true)"))
			modules.append("""
			/// How often more what the second room is forwarded is held once the room has built another `actor`, and once both
			/// have read it at the same time.
			public struct Holders {
				public let addedByActor: Int
				public let addedByReads: Int
				public init() {
					let room = Root().page.build\(rooms[1].name).instantiate(\(forwarded))
					\(heldBySecondRoom == .instance ? "" : "_ = room.ledger.instance")
					let first = room.builder.instantiate()
					let count = Int(_getRetainCount(room.ledger))
					let second = room.builder.instantiate()
					addedByActor = Int(_getRetainCount(room.ledger)) - count
					let meeting = Meeting()
					let group = DispatchGroup()
					for sheet in [first\(pathToSheet), second\(pathToSheet)] {
						group.enter()
						Task.detached {
							await sheet.read(meetingIn: meeting)
							group.leave()
						}
					}
					group.wait()
					addedByReads = withExtendedLifetime((first, second)) { Int(_getRetainCount(room.ledger)) - count }
				}
			}
			""")
			return LibraryOwnTreeApp(
				name: "wrapper-for-each-actor",
				text: modules.joined(separator: "\n"),
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
				openedValues: "Holders()",
				swiftLanguageMode: "5",
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
