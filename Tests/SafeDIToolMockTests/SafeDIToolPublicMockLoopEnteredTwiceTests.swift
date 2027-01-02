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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// What a generated public `mock()` builds where two builders lead into one loop of thread-safe builders and nothing in the
/// module builds a value the loop’s type needs, compared by value with what published SafeDI 2.4.6 built from the same
/// fixture. Under `SAFEDI_SKIP_COMPILE_CHECK` only the generation runs.
struct SafeDIToolPublicMockLoopEnteredTwiceTests: ~Copyable {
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

	@Test(arguments: ["actor", "final class"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValuesOnEveryRoundFromEitherBuilder_whenTypeInLoopTakesValueNothingBuilds(keyword: String, isReversed: Bool) async throws {
		let fixtureFiles = ["App.swift": Self.fixture(sheetIs: keyword, isReversed: isReversed)]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			running: #"""
			let author = Author()
			func rounds(from first: Sheet) async -> String {
			    var sheet = first
			    var described = [String]()
			    for _ in 0..<3 {
			        await described.append("\(sheet.badge.name) \(sheet.author === author)")
			        sheet = await sheet.again()
			    }
			    return described.joined(separator: ", ")
			}
			for (name, overrides) in [
			    ("nothing overridden", .init()),
			    ("cover's sheets overridden", .init(cover: .init(previewBuilder: .init { author, _, againBuilder in Sheet(author: author, badge: Pin(name: "cover's"), againBuilder: againBuilder) }))),
			    ("book's sheets overridden", .init(sheetBuilder: .init { author, _, againBuilder in Sheet(author: author, badge: Pin(name: "book's"), againBuilder: againBuilder) })),
			] as [(String, Book.SafeDIOverrides)] {
			    let book = Book.mock(author: author, badgeBuilder: { Pin(name: "plain") }, badgeSendableBuilder: { Pin(name: "Sendable") }, safeDIOverrides: overrides)
			    print("\(name): cover \(await rounds(from: book.cover.previewBuilder.instantiate())) | book \(await rounds(from: book.sheetBuilder.instantiate()))")
			}
			"""#,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == """
		nothing overridden: cover plain true, Sendable true, Sendable true | book plain true, Sendable true, Sendable true
		cover's sheets overridden: cover cover's true, cover's true, cover's true | book plain true, Sendable true, Sendable true
		book's sheets overridden: cover plain true, Sendable true, Sendable true | book book's true, book's true, book's true

		""")
	}

	/// A function of the loop outside every `@Sendable` one is handed the level of the plain builders by the way that its own
	/// round of the loop has, in each round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsReleasedBuilderOnEveryRound_whenPlainBuildersAndSendableOneLeadIntoTheLoop(isReversed: Bool) async throws {
		let fixtureFiles = ["App.swift": Self.houseFixture(isReversed: isReversed)]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			running: #"""
			func rounds(from first: Door) -> String {
			    var door = first
			    var names = [String]()
			    for _ in 0..<3 {
			        names.append(door.bell.name)
			        door = door.room.instantiate().door.instance
			    }
			    return names.joined(separator: ", ")
			}
			let hall = House.mock(bellBuilder: { Bell(name: "plain") }, bellSendableBuilder: { Bell(name: "Sendable") }).hall
			print("room \(rounds(from: hall.room.door.instance)) | door \(rounds(from: hall.door)) | annex \(rounds(from: hall.annexBuilder.instantiate().door.instance))")
			"""#,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == "room plain, plain, plain | door plain, plain, plain | annex Sendable, Sendable, Sendable\n")
	}

	/// The closure that hands on the plain builder of a round of `Hall` takes the values of that round, though it reads none.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsReleasedBuilderOnEveryRound_whenSendableLazyValueAndPlainOneLeadIntoTheLoop(isReversed: Bool) async throws {
		let fixtureFiles = ["App.swift": Self.doorFixture(isReversed: isReversed)]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			running: #"""
			func rounds(from first: Attic) -> String {
			    var attic = first
			    var names = [String]()
			    for _ in 0..<3 {
			        names.append(attic.pane.name)
			        attic = attic.hall.instantiate().attic
			    }
			    return names.joined(separator: ", ")
			}
			let door = Door.mock(paneBuilder: { Pane(name: "plain") }, paneSendableBuilder: { Pane(name: "Sendable") })
			print("attic \(rounds(from: door.attic.instance)) | hall \(rounds(from: door.hall.attic))")
			"""#,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == "attic Sendable, Sendable, Sendable | hall plain, plain, plain\n")
	}

	/// `Hall` receives nothing and only opens `Lobby` again, whose room receives `seal`. So the builder’s level beneath `Hall`
	/// tells the value that `Hall`’s function is handed for it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReleasedBuilderValueBehindTypeThatOnlyLeadsBack_whenTypeFurtherRoundTheLoopReceivesIt() async throws {
		let fixtureFiles = ["App.swift": Self.lobbyFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			running: #"""
			let seal = Seal()
			let told = Told()
			let lobby = Lobby.__safeDI_mock(
			    engineBuilder: .init(
			        hallBuilder: { _ in .init(lobbyBuilder: { values in .init(__safeDI_noScope: { told.seals.append(values.seal); return Engine() }) }) },
			        roomBuilder: { _ in .init(__safeDI_noScope: { Engine() }) }
			    ),
			    seal: seal
			)
			let room = lobby.hallBuilder.instantiate().lobbyBuilder.instantiate().roomBuilder.instantiate()
			print("room's seal \(room.seal === seal) | told \(told.seals.map { $0 === seal })")
			"""#,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == "room's seal true | told [true]\n")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let lobbyFixture = """
	@Instantiable
	public final class Seal: Instantiable {
	    public init() {}
	}

	public final class Engine {
	    public init() {}
	}

	final class Told {
	    var seals = [Seal]()
	}

	@Instantiable(generateMock: .public)
	public final class Lobby: Instantiable {
	    public init(hallBuilder: Instantiator<Hall>, roomBuilder: Instantiator<Room>) {
	        self.hallBuilder = hallBuilder
	        self.roomBuilder = roomBuilder
	    }

	    @Instantiated public let hallBuilder: Instantiator<Hall>

	    @Instantiated public let roomBuilder: Instantiator<Room>
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(lobbyBuilder: Instantiator<Lobby>) {
	        self.lobbyBuilder = lobbyBuilder
	    }

	    @Instantiated public let lobbyBuilder: Instantiator<Lobby>
	}

	@Instantiable
	public final class Room: Instantiable {
	    public init(seal: Seal, lobbyBuilder: Instantiator<Lobby>, closetBuilder: Instantiator<Closet>, engine: Engine) {
	        self.seal = seal
	        self.lobbyBuilder = lobbyBuilder
	        self.closetBuilder = closetBuilder
	        self.engine = engine
	    }

	    @Received public let seal: Seal

	    @Instantiated public let lobbyBuilder: Instantiator<Lobby>

	    @Instantiated public let closetBuilder: Instantiator<Closet>

	    @Instantiated public let engine: Engine
	}

	@Instantiable
	public final class Closet: Instantiable {
	    public init(seal: Seal, roomBuilder: Instantiator<Room>) {
	        self.seal = seal
	        self.roomBuilder = roomBuilder
	    }

	    @Instantiated public let seal: Seal

	    @Instantiated public let roomBuilder: Instantiator<Room>
	}
	"""

	/// `Door` enters the loop of `Attic` and `Hall` at the first through a `SendableLazilyInstantiated` and at the second directly.
	/// Nothing in the module builds the `Pane` each attic needs.
	private static func doorFixture(isReversed: Bool) -> String {
		func arranged(_ properties: [String]) -> String {
			(isReversed ? properties.reversed() : properties).map { "    \($0)" }.joined(separator: "\n")
		}
		return """
		public final class Pane: Sendable {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		@Instantiable
		public final class Hall: Instantiable, @unchecked Sendable {
		    public init(attic: Attic) {
		        self.attic = attic
		    }

		    @Instantiated public let attic: Attic
		}

		@Instantiable
		public final class Attic: Instantiable, @unchecked Sendable {
		    public init(hall: Instantiator<Hall>, pane: Pane) {
		        self.hall = hall
		        self.pane = pane
		    }

		\(arranged([
			"@Instantiated public let hall: Instantiator<Hall>",
			"@Instantiated public let pane: Pane",
		]))
		}

		@Instantiable(generateMock: .public)
		public final class Door: Instantiable, @unchecked Sendable {
		    public init(attic: SendableLazilyInstantiated<Attic>, hall: Hall) {
		        self.attic = attic
		        self.hall = hall
		    }

		\(arranged([
			"@Instantiated public let attic: SendableLazilyInstantiated<Attic>",
			"@Instantiated public let hall: Hall",
		]))
		}
		"""
	}

	/// `Hall` enters the loop of `Room` and `Door` at both of them, and once more through a `SendableInstantiator`. Nothing in the
	/// module builds the `Bell` each door needs.
	private static func houseFixture(isReversed: Bool) -> String {
		func arranged(_ properties: [String]) -> String {
			(isReversed ? properties.reversed() : properties).map { "    \($0)" }.joined(separator: "\n")
		}
		return """
		public final class Bell: Sendable {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		@Instantiable(generateMock: .public)
		public final class House: Instantiable {
		    public init(hall: Hall) {
		        self.hall = hall
		    }

		    @Instantiated public let hall: Hall
		}

		@Instantiable
		public final class Hall: Instantiable {
		    public init(room: Room, door: Door, annexBuilder: SendableInstantiator<Room>) {
		        self.room = room
		        self.door = door
		        self.annexBuilder = annexBuilder
		    }

		\(arranged([
			"@Instantiated public let room: Room",
			"@Instantiated public let door: Door",
			"@Instantiated public let annexBuilder: SendableInstantiator<Room>",
		]))
		}

		@Instantiable
		public final class Room: Instantiable, @unchecked Sendable {
		    public init(door: LazilyInstantiated<Door>) {
		        self.door = door
		    }

		    @Instantiated public let door: LazilyInstantiated<Door>
		}

		@Instantiable
		public final class Door: Instantiable, @unchecked Sendable {
		    public init(room: Instantiator<Room>, bell: Bell) {
		        self.room = room
		        self.bell = bell
		    }

		\(arranged([
			"@Instantiated public let room: Instantiator<Room>",
			"@Instantiated public let bell: Bell",
		]))
		}
		"""
	}

	/// `Book`’s mock enters the loop of `Sheet`, which builds itself through a `SendableInstantiator`, by its own builder and
	/// by `Cover`’s. Nothing in the module builds the `Badge` each sheet needs.
	private static func fixture(sheetIs keyword: String, isReversed: Bool) -> String {
		func arranged(_ properties: [String]) -> String {
			(isReversed ? properties.reversed() : properties).map { "    \($0)" }.joined(separator: "\n")
		}
		return """
		public protocol Badge: Sendable {
		    var name: String { get }
		}

		public struct Pin: Badge {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		public final class Author: Sendable {
		    public init() {}
		}

		@Instantiable(generateMock: .public)
		public final class Book: Instantiable {
		    public init(author: Author, cover: Cover, sheetBuilder: Instantiator<Sheet>) {
		        self.author = author
		        self.cover = cover
		        self.sheetBuilder = sheetBuilder
		    }

		\(arranged([
			"@Forwarded public let author: Author",
			"@Instantiated public let cover: Cover",
			"@Instantiated public let sheetBuilder: Instantiator<Sheet>",
		]))
		}

		@Instantiable
		public final class Cover: Instantiable {
		    public init(previewBuilder: Instantiator<Sheet>) {
		        self.previewBuilder = previewBuilder
		    }

		    @Instantiated public let previewBuilder: Instantiator<Sheet>
		}

		@Instantiable
		public \(keyword) Sheet: Instantiable, Sendable {
		    public init(author: Author, badge: any Badge, againBuilder: SendableInstantiator<Sheet>) {
		        self.author = author
		        self.badge = badge
		        self.againBuilder = againBuilder
		    }

		\(arranged([
			"@Received public let author: Author",
			"@Instantiated public let badge: any Badge",
			"@Instantiated public let againBuilder: SendableInstantiator<Sheet>",
		]))

		    public func again() -> Sheet {
		        againBuilder.instantiate()
		    }
		}
		"""
	}
}
