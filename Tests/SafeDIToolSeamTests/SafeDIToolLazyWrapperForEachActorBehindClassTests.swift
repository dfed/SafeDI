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

/// Two rooms of an app each hold a `Wall`, a class whose builder makes an `actor` that reads the ledger later. One room holds the
/// ledger in a `LazilyInstantiated`, so the functions beneath take that wrapper, and the other has it in another form, for which the
/// generated code makes the wrapper. A `LazilyInstantiated` has no lock, so no two actors may read one that generated code made,
/// however many types lie between the room and its actors. Nor may two objects of a class that its author marks
/// `@unchecked Sendable`: that says that each object is safe, and no author knows of the wrapper.
struct SafeDIToolLazyWrapperForEachActorBehindClassTests: ~Copyable {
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

	/// Each `actor` that the second room’s `Wall` builds holds what the room has once more, as it does in the same app whose rooms
	/// hold the ledger alike: actors that share one wrapper would add none. Two of them then read it at the same time, each on a thread
	/// of its own, which would race for a wrapper they share.
	@Test(arguments: App.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEachActorWrapperOfItsOwn_whenClassBuildsActorsForRoomsThatHoldTheLedgerInTwoForms(app: App, reversed: Bool) async throws {
		var app = app
		let modules = app.libraryApp.modules(reversed: reversed)
		app.roomsHoldLedgerAlike = true
		let known = app.libraryApp
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: known.name, modules: modules, oneModule: known.oneModule(reversed: reversed), probe: known.probe, filesToDelete: &files)
	}

	/// Twice as many classes between the rooms and their actors take twice as much work more.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheApp_whenMoreClassesStandBetweenTheRoomsAndTheirActors() async throws {
		var work = [Int]()
		for count in [10, 20, 40] {
			let totals = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			try await GenerationWork.$observer.withValue(totals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: App(between: .classes(count)).libraryApp.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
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

		/// What stands between a room and the builder of its actors.
		enum Between {
			/// So many classes, each of which holds the next.
			case classes(Int)
			/// The class fills the place of a library type that the room holds, and the `actor` is a library type too.
			case fillOfLibraryPlace
		}

		/// SafeDI refuses a first room whose wrapper may hold none where no library type stands beneath the rooms.
		static let allCases = [HeldBySecondRoom.instance, .sendableWrapper].flatMap { held in
			[App(heldBySecondRoom: held), App(heldBySecondRoom: held, isMock: true), App(heldBySecondRoom: held, between: .classes(2))]
		} + HeldBySecondRoom.allCases.map { App(heldBySecondRoom: $0, between: .fillOfLibraryPlace) } + [
			App(between: .classes(1), isMock: true, everyTypeHasMock: true),
			App(heldBySecondRoom: .sendableWrapper, between: .classes(2), isMock: true, everyTypeHasMock: true),
			App(isSheetActor: false),
			App(isMock: true, isSheetActor: false),
			App(between: .fillOfLibraryPlace, isSheetActor: false),
		]

		var heldBySecondRoom = HeldBySecondRoom.instance
		var between = Between.classes(1)
		/// Whether the rooms are built by the root’s mock.
		var isMock = false
		/// Whether every type of the app has a mock of its own, so that the mocks share the functions that build the types
		/// (`MockTypeHomes`).
		var everyTypeHasMock = false
		/// Whether the sheet is an `actor`, and else a class that its author marks `@unchecked Sendable`.
		var isSheetActor = true
		/// Whether the first room has the ledger in the second one’s form, so that no wrapper has to be made for the second.
		var roomsHoldLedgerAlike = false

		var testDescription: String {
			"\(heldBySecondRoom), \(between), \(isMock ? everyTypeHasMock ? "mocks of every type" : "mock" : "production")\(isSheetActor ? "" : ", sendable class")"
		}

		var libraryApp: LibraryOwnTreeApp {
			func type(_ name: String, _ declarations: [String], attribute: String? = nil, kind: String = "public final class", conformances: String = "", function: String? = nil) -> String {
				let properties = declarations.map { $0.components(separatedBy: "let ")[1] }
				let labels = properties.map { $0.prefix { $0 != ":" } }
				return """
				\(attribute ?? (everyTypeHasMock ? "@Instantiable(generateMock: true)" : "@Instantiable"))
				\(kind) \(name): Instantiable\(conformances) {
					public init(\(properties.joined(separator: ", "))) { \(labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }
				\((declarations + (function.map { [$0] } ?? [])).map { "\t\($0)" }.joined(separator: "\n"))
				}
				"""
			}
			let library = "@Instantiable(generateDependencyTree: true)"
			let second: (type: String, first: String) = switch heldBySecondRoom {
			case .instance: ("Ledger", "LazilyInstantiated<Ledger>")
			case .sendableWrapper: ("SendableLazilyInstantiated<Ledger>", "LazilyInstantiated<Ledger>")
			case .wrapperOfInstanceThatMayBeMissing: ("LazilyInstantiated<Ledger>", "LazilyInstantiated<Ledger?>")
			}
			let sample = switch heldBySecondRoom {
			case .instance: "Ledger()"
			case .sendableWrapper: "SendableLazilyInstantiated { Ledger() }"
			case .wrapperOfInstanceThatMayBeMissing: "LazilyInstantiated { Ledger() }"
			}
			let readsLedger = switch heldBySecondRoom {
			case .instance, .sendableWrapper: "@Received public let ledger: Ledger"
			case .wrapperOfInstanceThatMayBeMissing: "@Received(onlyIfAvailable: true) public let ledger: Ledger?"
			}
			let read = "public func read(meetingIn meeting: Meeting) { meeting.join(); badge.read() }"
			let pin = type("Pin", ["@Instantiated public let child: LazilyInstantiated<Child>"], attribute: "@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])", conformances: ", Badge", function: "public func read() { _ = child.instance }")
			let sheet = { type("Sheet", ["@Instantiated(fulfilledByType: \"Pin\") public let badge: any Badge"], attribute: $0, kind: isSheetActor ? "public actor" : "public final class", conformances: isSheetActor ? "" : ", @unchecked Sendable", function: read) }
			let builder = "@Instantiated public let builder: Instantiator<Sheet>"
			let ofRoom: (held: String, pathToBuilder: String, library: [String], app: [String]) = switch between {
			case let .classes(count):
				(
					"Wall1",
					"room.wall" + (1..<count).map { ".wall\($0 + 1)" }.joined() + ".builder",
					[],
					[sheet(nil)] + (1...count).map { type("Wall\($0)", [$0 == count ? builder : "@Instantiated public let wall\($0 + 1): Wall\($0 + 1)"]) },
				)
			case .fillOfLibraryPlace:
				(
					"Panel",
					"(room.wall.cover as! Wall).builder",
					[sheet(library), type("Panel", ["@Instantiated public let cover: any Cover"], attribute: library)],
					[type("Wall", [builder], attribute: "@Instantiable(fulfillingAdditionalTypes: [(any Cover).self])", conformances: ", Cover")],
				)
			}
			func room(_ name: String, holding ledger: String) -> String {
				type(name, ["@Forwarded public let ledger: \(ledger)", "@Instantiated public let wall: \(ofRoom.held)"])
			}
			var modules = ["""
			// module: Pages package: Shop
			import Foundation
			public protocol Badge { func read() }
			public protocol Cover {}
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
			modules += ofRoom.library
			modules.append("// module: App package: Shop\nimport Foundation\nimport Pages")
			modules.append(type("Ledger", [], conformances: ", @unchecked Sendable"))
			modules.append(type("Child", [readsLedger]))
			modules.append(pin)
			modules += ofRoom.app
			modules.append(room("FirstRoom", holding: roomsHoldLedgerAlike ? second.type : second.first))
			modules.append(room("SecondRoom", holding: second.type))
			let roomBuilders = ["FirstRoom", "SecondRoom"].map { "@Instantiated public let build\($0): Instantiator<\($0)>" }
			modules.append(type("Root", roomBuilders, attribute: isMock ? "@Instantiable(isRoot: true, generateMock: true)" : "@Instantiable(isRoot: true)"))
			let settledLedger = heldBySecondRoom == .instance ? "" : "_ = room.ledger.instance"
			let root = isMock ? "Root.mock()" : "Root()"
			modules.append("""
			/// How often more what the second room is forwarded is held once its wall has built another `actor`, and once both
			/// have read it at the same time.
			public struct Holders {
				public let addedByActor: Int
				public let addedByReads: Int
				public init() {
					let room = \(root).buildSecondRoom.instantiate(\(sample))
					\(settledLedger)
					let builder = \(ofRoom.pathToBuilder)
					let first = builder.instantiate()
					let count = Int(_getRetainCount(room.ledger))
					let second = builder.instantiate()
					addedByActor = Int(_getRetainCount(room.ledger)) - count
					let meeting = Meeting()
					let group = DispatchGroup()
					for sheet in [first, second] {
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
				name: "wrapper-for-each-actor-behind-class",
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
