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

/// Which types on a loop get the override that a mock takes of `lamp`, which types instantiate only if available and nothing
/// provides. Each test compiles a fixture and its generated mock with a program that prints what the types hold, and compares
/// the print with what each type should hold, in both orders of its properties: the override in every type that the mock
/// reaches without a `Sendable` builder, and `nil` beyond one. Published SafeDI 2.4.6 prints the same but where a test says
/// what it loses.
/// Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and every test passes without judging.
struct SafeDIToolMockLoopUnprovidedReleasedValueTests: ~Copyable {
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

	/// `Screen` is on the loop, and `Hall` builds `Door` a second time in a thread-safe wrapper. The `Screen` that `Hall` builds
	/// gets the override where plain builders alone lead to it, and `nil` beyond the wrapper. Published SafeDI 2.4.6 gives it
	/// `nil` on both ways.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToMemberOfLoopBeforeThreadSafeWrapperOnly_whenLoopBuildsItOnBothWays(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Door", properties: [
					("@Received", "lamp", "Lamp?"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "door", "SendableLazilyInstantiated<Door>"),
					("@Instantiated", "screen", "Screen"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let hall = screen.doorBuilder.instantiate().hallBuilder.instantiate()
			print([screen.lamp, hall.screen.lamp, hall.door.instance.lamp, hall.door.instance.hallBuilder.instantiate().screen.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set", "nil"]"#,
		)
	}

	/// `Door` opens `Hall` through a builder of an existential, and `Shelf` opens it again through the thread-safe one of the
	/// same label. Published SafeDI 2.4.6 makes a function for each of the four builders, so the first `Hall` gets the override.
	@Test(arguments: [("ErasedInstantiator<(), any Opening>", "SendableErasedInstantiator<(), any Opening>"), ("ErasedInstantiator<(), any Opening>", "Hall"), ("Instantiator<Hall>", "ErasedInstantiator<(), any Opening>")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToFirstTypeOnLoopOnly_whenBuilderOfAnotherKindReopensItUnderSameLabel(properties: (first: String, later: String), reversesProperties: Bool) async throws {
		func hall(_ type: String) -> (macro: String, label: String, type: String) {
			(type.contains("Erased") ? "@Instantiated(fulfilledByType: \"Hall\")" : "@Instantiated", "hall", type)
		}
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Door", properties: [
					hall(properties.first),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "shelfBuilder", "SendableInstantiator<Shelf>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Shelf", properties: [
					hall(properties.later),
				]),
			],
			besides: """
			public protocol Opening {
			    var hall: Hall { get }
			}
			extension Hall: Opening {
			    public var hall: Hall { self }
			}

			""",
			reversesProperties: reversesProperties,
			running: """
			let hall = screen.doorBuilder.instantiate().hall.instantiate().hall
			print([hall.lamp, hall.shelfBuilder.instantiate().hall\(properties.later == "Hall" ? "" : ".instantiate().hall").lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "nil"]"#,
		)
	}

	/// `Door` opens `Hall` as one type and `Shelf` opens it again under the same label as another. Published SafeDI 2.4.6 counts
	/// the two as two properties, whatever their wrapper, and makes a function for each, so the first `Hall` gets the override.
	@Test(arguments: [
		(first: "ErasedInstantiator<(), any Opening>", later: "ErasedInstantiator<(), any Closing>"),
		(first: "any Opening", later: "any Closing"),
		(first: "Hall", later: "any Opening"),
		(first: "LazilyInstantiated<any Opening>", later: "Hall"),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToFirstTypeOnLoopOnly_whenPropertyOfAnotherTypeReopensItUnderSameLabel(properties: (first: String, later: String), reversesProperties: Bool) async throws {
		func hall(_ type: String) -> (macro: String, label: String, type: String) {
			(type.contains("any") ? "@Instantiated(fulfilledByType: \"Hall\")" : "@Instantiated", "hall", type)
		}
		func opened(_ type: String) -> String {
			type.contains("Instantiator") ? ".hall.instantiate().hall" : type.contains("Lazily") ? ".hall.instance.hall" : ".hall.hall"
		}
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Door", properties: [
					hall(properties.first),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "shelfBuilder", "SendableInstantiator<Shelf>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Shelf", properties: [
					hall(properties.later),
				]),
			],
			besides: """
			public protocol Opening {
			    var hall: Hall { get }
			}
			public protocol Closing {
			    var hall: Hall { get }
			}
			extension Hall: Opening, Closing {
			    public var hall: Hall { self }
			}

			""",
			reversesProperties: reversesProperties,
			running: """
			let hall = screen.doorBuilder.instantiate()\(opened(properties.first))
			print([hall.lamp, hall.shelfBuilder.instantiate()\(opened(properties.later)).lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "nil"]"#,
		)
	}

	/// The label also names the `Sendable` builder of `Card`, which `Shelf` needs and which makes the first `Card` on the loop.
	/// A function that hands the override round the loop would capture a `Lamp` that isn’t `Sendable`, so no `Reader` on it gets
	/// one, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToMockedTypesReaderOnly_whenSendableBuilderOfSameLabelMakesTypeOnLoop(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "shelf", "Shelf"),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Shelf", properties: [
					("@Received", "lamp", "SendableInstantiator<Card>"),
					("@Instantiated", "card", "Card"),
				]),
				FixtureType("Card", properties: [
					("@Instantiated", "desk", "Desk"),
				]),
				FixtureType("Desk", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "screenBuilder", "SendableInstantiator<Screen>"),
				]),
				Self.reader,
			],
			overriding: "lamp_Lamp",
			isLampSendable: false,
			reversesProperties: reversesProperties,
			running: """
			let desks = [screen.shelf.card.desk, screen.shelf.lamp.instantiate().desk, screen.shelf.card.desk.screenBuilder.instantiate().shelf.card.desk]
			print(([screen.reader] + desks.map(\\.reader)).map { $0.lamp?.name ?? "nil" })
			""",
			printed: #"["set", "nil", "nil", "nil"]"#,
		)
	}

	/// The label also names the `Sendable` builder of `Card`, which `Desk` needs. Only `Screen`’s own `Reader` gets a `Lamp` that
	/// isn’t `Sendable`, since that builder’s function would capture it for a type beneath the mocked one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToMockedTypesReaderOnly_whenSendableBuilderOfSameLabelMakesTypeThatReopensMockedType(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "cardBuilder", "Instantiator<Card>"),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Card", properties: [
					("@Instantiated", "desk", "SendableLazilyInstantiated<Desk>"),
				]),
				FixtureType("Desk", properties: [
					("@Instantiated", "screenBuilder", "SendableInstantiator<Screen>"),
					("@Instantiated", "reader", "Reader"),
					("@Received", "lamp", "SendableInstantiator<Card>"),
				]),
				Self.reader,
			],
			overriding: "lamp_Lamp",
			isLampSendable: false,
			reversesProperties: reversesProperties,
			running: """
			let desk = screen.cardBuilder.instantiate().desk.instance
			print([screen.reader, desk.reader, desk.screenBuilder.instantiate().reader].map { $0.lamp?.name ?? "nil" })
			""",
			printed: #"["set", "nil", "nil"]"#,
		)
	}

	/// The label also names the `Sendable` builder of the mocked `Screen`, which `Lobby` needs. The `Screen` that it makes gets no
	/// `Lamp` that isn’t `Sendable`, although `Hall` and the mocked `Screen` make their `Reader` as the same property.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToMockedTypesReaderOnly_whenSendableBuilderOfSameLabelMakesMockedType(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "lobby", "Lobby"),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Lobby", properties: [
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
					("@Received", "lamp", "SendableInstantiator<Screen>"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "lobbyBuilder", "SendableInstantiator<Lobby>"),
				]),
				Self.reader,
			],
			overriding: "lamp_Lamp",
			isLampSendable: false,
			reversesProperties: reversesProperties,
			running: """
			let hall = screen.lobby.hallBuilder.instantiate()
			print([screen.reader, hall.reader, hall.lobbyBuilder.instantiate().lamp.instantiate().reader, screen.lobby.lamp.instantiate().reader].map { $0.lamp?.name ?? "nil" })
			""",
			printed: #"["set", "nil", "nil", "nil"]"#,
		)
	}

	/// The label also names the `Sendable` builder of `Card`, which `Desk` needs. `Card` and `Tag` make their `Reader` as the same
	/// property, but every `Tag` stands beneath a `Card`, so the `Card` that this builder makes gets no `Lamp` that isn’t `Sendable`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToFirstTypeOnly_whenTypeBuiltAlikeStandsBeneathTypeOfSendableBuilderOfSameLabel(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "cardBuilder", "Instantiator<Card>"),
				]),
				FixtureType("Card", properties: [
					("@Instantiated", "deskBuilder", "Instantiator<Desk>"),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Desk", properties: [
					("@Instantiated", "tagBuilder", "SendableInstantiator<Tag>"),
					("@Received", "lamp", "SendableInstantiator<Card>"),
				]),
				FixtureType("Tag", properties: [
					("@Instantiated", "reader", "Reader"),
				]),
				Self.reader,
			],
			overriding: "lamp_Lamp",
			isLampSendable: false,
			reversesProperties: reversesProperties,
			running: """
			let card = screen.cardBuilder.instantiate()
			let desk = card.deskBuilder.instantiate()
			print([card.reader, desk.tagBuilder.instantiate().reader, desk.lamp.instantiate().reader].map { $0.lamp?.name ?? "nil" })
			""",
			printed: #"["set", "nil", "nil"]"#,
		)
	}

	/// `Screen` builds `Door`, whose thread-safe builder opens a loop, and `Hall`, which enters the same loop at another type. The
	/// `Door` that `Screen`’s own `Hall` opens is one of the first round and gets the override, as `Screen`’s own `Door` does.
	/// Published SafeDI 2.4.6 gives it `nil`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToFirstRoundOnly_whenMockedTypeEntersThreadSafeLoopAtTwoTypes(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "door", "Door"),
					("@Instantiated", "hall", "Hall"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			print([screen.door.lamp, screen.hall.doorBuilder.instantiate().lamp, screen.door.hallBuilder.instantiate().doorBuilder.instantiate().lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "nil"]"#,
		)
	}

	/// As above, where `Hall` is a library type and `Door` fills its place, so that the loop runs through two modules.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToFirstRoundOnly_whenThreadSafeLoopRunsThroughPlaceOfLibraryType(reversesProperties: Bool) async throws {
		let types = [
			FixtureType("Screen", properties: [
				("@Instantiated", "door", "Door"),
				("@Instantiated", "hall", "Hall"),
			]),
			FixtureType("Door", properties: [
				("@Instantiated(fulfilledByType: \"Hall\", erasedToConcreteExistential: true)", "hallBuilder", "SendableErasedInstantiator<(), AnyHall>"),
				("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
			]),
		]
		let modules = [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: ["""
			import SafeDI
			public protocol Opening: Sendable {}
			@Instantiable(generateDependencyTree: true)
			public final class Hall: Instantiable, @unchecked Sendable {
			    public init(openingBuilder: ErasedInstantiator<(), any Opening>) {
			        self.openingBuilder = openingBuilder
			    }
			    @Instantiated(fulfilledByType: "Door") public let openingBuilder: ErasedInstantiator<(), any Opening>
			}
			public struct AnyHall: Sendable {
			    public init(_ hall: Hall) { self.hall = hall }
			    public let hall: Hall
			}
			"""]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Library
			import SafeDI
			public final class Lamp: Sendable {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}
			extension Door: Opening {}

			""" + types.enumerated().map { $1.source(isMocked: $0 == 0, reversesProperties: reversesProperties) }.joined()], dependencies: ["Library"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: """
			let screen = Screen.mock(safeDIOverrides: .init(lamp: Lamp("set")))
			func door(beyond hall: Hall) -> Door? { hall.openingBuilder.instantiate() as? Door }
			print([screen.door, door(beyond: screen.hall), door(beyond: screen.door.hallBuilder.instantiate().hall)].map { $0?.lamp?.name ?? "nil" })
			""",
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == #"["set", "set", "nil"]"# + "\n")
	}

	/// Plain builders alone close the loop of `Door` and `Hall`, and `Hall` also makes `Door` through a thread-safe one. One
	/// function builds the first `Door` and those of later rounds, and each gets the override until the thread-safe builder,
	/// which gives `nil`, as do the plain builders beyond it. Published SafeDI 2.4.6 gives `nil` to every `Door` but the first.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToEachRoundOfPlainBuilders_whenThreadSafeBuilderClosesLoopToo(isLampSendable: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "door", "Door"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "door", "LazilyInstantiated<Door>"),
					("@Instantiated", "safeDoorBuilder", "SendableInstantiator<Door>"),
				]),
			],
			isLampSendable: isLampSendable,
			reversesProperties: reversesProperties,
			running: """
			let halls = [screen.door.hallBuilder.instantiate(), screen.door.hallBuilder.instantiate().door.instance.hallBuilder.instantiate()]
			print(([screen.door] + halls.flatMap { [$0.door.instance, $0.safeDoorBuilder.instantiate(), $0.safeDoorBuilder.instantiate().hallBuilder.instantiate().door.instance] }).map { $0.lamp?.name ?? "nil" })
			""",
			printed: #"["set", "set", "nil", "nil", "set", "nil", "nil"]"#,
		)
	}

	/// `Door` hands what it holds to `Reader`, which receives it, by a plain builder and by a thread-safe one. The first gets the
	/// override and the second `nil`, for it would capture a `Lamp` that may not be `Sendable`.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToReceiverOfPlainBuilderOnly_whenTypeOnLoopBuildsItInThreadSafeBuilderToo(isLampSendable: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "hall", "Hall"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "door", "Door"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "readerBuilder", "Instantiator<Reader>"),
					("@Instantiated", "safeReaderBuilder", "SendableInstantiator<Reader>"),
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
				]),
				Self.reader,
			],
			isLampSendable: isLampSendable,
			reversesProperties: reversesProperties,
			running: """
			let door = screen.hall.door, next = door.hallBuilder.instantiate().door
			print([door.lamp, door.readerBuilder.instantiate().lamp, door.safeReaderBuilder.instantiate().lamp, next.lamp, next.readerBuilder.instantiate().lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "nil", "nil", "nil"]"#,
		)
	}

	/// `Door` declares its own `lamp` in the first round, and the `Reader` of the next round reads it past a thread-safe builder,
	/// which would capture it. A `Lamp` that isn’t `Sendable` doesn’t compile there, so the first `Door` gets the override and
	/// that builder `nil`, whatever `Lamp` is. Published SafeDI 2.4.6 gives the first `Door` `nil` too where `Lamp` is
	/// `Sendable`, and its code for the other doesn’t compile.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeOnLoopAlone_whenThreadSafeBuilderBeneathItWouldCaptureOverride(isLampSendable: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "hall", "Hall"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "door", "Door"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
				]),
				Self.reader,
			],
			isLampSendable: isLampSendable,
			reversesProperties: reversesProperties,
			running: """
			let next = screen.hall.door.hallBuilder.instantiate()
			print([screen.lamp, screen.hall.reader.lamp, screen.hall.door.lamp, next.reader.lamp, next.door.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set", "nil", "nil"]"#,
		)
	}

	/// `Door`, which stands on the loop, is an `actor`. A mock can’t hand it a `Lamp` that isn’t `Sendable` and that a test may go
	/// on using, so no `Door` gets the override, whatever `Lamp` is. Published SafeDI 2.4.6 prints the same.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoOverrideToTypeOnLoop_whenActorWouldTakeOverride(isLampSendable: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "hall", "Hall"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "door", "Door"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
				], actorsLamp: "lamp"),
			],
			isLampSendable: isLampSendable,
			reversesProperties: reversesProperties,
			running: """
			print(screen.lamp != nil, screen.hall.door.hasLamp)
			""",
			printed: "true false",
		)
	}

	/// `Door` builds the `actor` `Vault`, which receives the `lamp` that `Door` declares. `Door` gets the override and `Vault`
	/// `nil`, whatever `Lamp` is. Published SafeDI 2.4.6 gives both `nil` where `Lamp` is `Sendable`, and its code for the other
	/// doesn’t compile.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeOnLoopAlone_whenActorBeneathItWouldTakeOverride(isLampSendable: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "hall", "Hall"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "door", "Door"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "vault", "Vault"),
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
				]),
				FixtureType("Vault", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				], actorsLamp: "lamp"),
			],
			isLampSendable: isLampSendable,
			reversesProperties: reversesProperties,
			running: """
			print(screen.lamp != nil, screen.hall.door.lamp != nil, screen.hall.door.vault.hasLamp)
			""",
			printed: "true true false",
		)
	}

	/// The `actor` `Hall` takes a builder of `Door`, which gets the override where `Screen` builds it. What `Hall`’s builder makes
	/// gets `nil`, since the builder would carry a `Lamp` that may not be `Sendable` into the `actor`. Published SafeDI 2.4.6
	/// prints the same.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoOverrideToTypeOnLoop_whenActorTakesBuilderOfIt(isLampSendable: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "door", "Door"),
					("@Instantiated", "hall", "Hall"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				], actorsLamp: "doorBuilder.instantiate().lamp"),
				FixtureType("Door", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
				]),
			],
			isLampSendable: isLampSendable,
			reversesProperties: reversesProperties,
			running: """
			print(screen.lamp != nil, screen.door.lamp != nil, screen.hall.hasLamp)
			""",
			printed: "true true false",
		)
	}

	/// The `actor` `Lobby`, which stands on no loop, holds a `Hall` that isn’t `Sendable`, itself or in a `Shelf`, and `Hall`
	/// holds a builder of `Door`. What that builder makes gets `nil`, since it would carry a `Lamp` that may not be `Sendable`
	/// into the `actor`. Published SafeDI 2.4.6 prints the same.
	@Test(arguments: [(isLampSendable: false, hasShelf: false), (isLampSendable: false, hasShelf: true), (isLampSendable: true, hasShelf: false), (isLampSendable: true, hasShelf: true)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoOverrideToTypeOnLoop_whenActorHoldsTypeThatTakesBuilderOfIt(shape: (isLampSendable: Bool, hasShelf: Bool), reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "lobby", "Lobby"),
				]),
				FixtureType("Lobby", properties: [
					shape.hasShelf ? ("@Instantiated", "shelf", "Shelf") : ("@Instantiated", "hall", "Hall"),
				], actorsLamp: shape.hasShelf ? "shelf.hall.doorBuilder.instantiate().lamp" : "hall.doorBuilder.instantiate().lamp"),
				FixtureType("Shelf", properties: [
					("@Instantiated", "hall", "Hall"),
				], isSendable: false),
				FixtureType("Hall", properties: [
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				], isSendable: false),
				FixtureType("Door", properties: [
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				], isSendable: false),
			],
			isLampSendable: shape.isLampSendable,
			reversesProperties: reversesProperties,
			running: """
			print(screen.lamp != nil, screen.lobby.hasLamp)
			""",
			printed: "true false",
		)
	}

	/// The `actor` `Vault` receives a `Door`, which the mock makes for it: itself or in the `Box` that receives it.
	/// That `Door` gets `nil`, since it would carry a `Lamp` that may not be `Sendable` into the `actor`. Published SafeDI 2.4.6 prints the same.
	@Test(arguments: [false, true].flatMap { isLampSendable in [false, true].map { (isLampSendable: isLampSendable, isDoorInBox: $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoOverrideToTypeOnLoop_whenActorReceivesIt(shape: (isLampSendable: Bool, isDoorInBox: Bool), reversesProperties: Bool) async throws {
		let vault = FixtureType("Vault", properties: [
			shape.isDoorInBox ? ("@Received", "box", "Box") : ("@Received", "door", "Door"),
		], actorsLamp: shape.isDoorInBox ? "box.door.lamp" : "door.lamp")
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "vault", "Vault"),
				], isSendable: false),
				FixtureType("Door", properties: [
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				], isSendable: false),
				FixtureType("Hall", properties: [
					("@Instantiated", "door", "Door"),
				], isSendable: false),
				vault,
			] + (shape.isDoorInBox ? [FixtureType("Box", properties: [("@Received", "door", "Door")], isSendable: false)] : []),
			isLampSendable: shape.isLampSendable,
			reversesProperties: reversesProperties,
			running: """
			print(screen.lamp != nil, screen.vault.hasLamp)
			""",
			printed: "true false",
		)
	}

	/// The `actor` `Lobby` enters the loop at `Door`, which a thread-safe builder makes again, and the mocked type enters it at
	/// `Hall`. What the `actor` makes gets `nil` in every round, and what the mocked type’s `Hall` makes gets the override, though
	/// one function builds both. Published SafeDI 2.4.6 gives `nil` to both.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeOnLoop_whenActorBesideEntersLoopAtAnotherType(isLampSendable: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "hall", "Hall"),
					("@Instantiated", "lobby", "Lobby"),
				], isSendable: false),
				FixtureType("Lobby", properties: [
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				], actorsLamp: "doorBuilder.instantiate().plainHallBuilder.instantiate().doorBuilder.instantiate().lamp"),
				FixtureType("Hall", properties: [
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				], isSendable: false),
				FixtureType("Door", properties: [
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
					("@Instantiated", "plainHallBuilder", "Instantiator<Hall>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				], isSendable: false),
			],
			isLampSendable: isLampSendable,
			reversesProperties: reversesProperties,
			running: """
			print(screen.lamp != nil, screen.hall.doorBuilder.instantiate().lamp != nil, screen.lobby.hasLamp)
			""",
			printed: "true true false",
		)
	}

	/// `Screen` builds `Door` as `door`, as `Hall` does in a thread-safe wrapper, and in a builder of another label: `Hall` is one
	/// function’s for both. Where `Alarm` asks for another type under the label, the mock holds the label in two forms.
	/// Both doors and their halls are the first round’s and get the override. Published SafeDI 2.4.6 hands it to the first door
	/// alone.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToFirstRoundOnly_whenAnotherLabelBuildsTypeOnLoopToo(asksForLabelInTwoForms: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "gateBuilder", "Instantiator<Door>"),
					("@Instantiated", "door", "LazilyInstantiated<Door>"),
				] + (asksForLabelInTwoForms ? [("@Instantiated", "alarm", "Alarm")] : [])),
				FixtureType("Alarm", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Siren?"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "door", "SendableLazilyInstantiated<Door>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			overriding: asksForLabelInTwoForms ? "lamp_Lamp" : "lamp",
			reversesProperties: reversesProperties,
			running: """
			let doors = [screen.gateBuilder.instantiate(), screen.door.instance]
			print([doors[0].lamp, doors[0].hallBuilder.instantiate().lamp, doors[0].hallBuilder.instantiate().door.instance.lamp, doors[1].lamp, doors[1].hallBuilder.instantiate().lamp, doors[1].hallBuilder.instantiate().door.instance.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "nil", "set", "set", "nil"]"#,
		)
	}

	/// `Hall`’s `Peek` reads the label under another name and gets what `Hall` has: the override in the first round, of either
	/// door, and nothing later. Published SafeDI 2.4.6 hands the override to the first door alone.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToFirstRoundOnly_whenTypeBesideLoopReadsItUnderAnotherName(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "gateBuilder", "Instantiator<Door>"),
					("@Instantiated", "door", "LazilyInstantiated<Door>"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "door", "SendableLazilyInstantiated<Door>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: Lamp.self, onlyIfAvailable: true)", "seen", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for door in [screen.gateBuilder.instantiate(), screen.door.instance] {
			    let hall = door.hallBuilder.instantiate(), next = hall.door.instance
			    print([door.lamp, hall.lamp, hall.peek.seen, next.lamp, next.hallBuilder.instantiate().peek.seen].map { $0?.name ?? "nil" })
			}
			""",
			printed: #"""
			["set", "set", "set", "nil", "nil"]
			["set", "set", "set", "nil", "nil"]
			"""#,
		)
	}

	/// `Door` builds itself in a thread-safe builder of the label that `Screen` gives its own thread-safe builder of `Door`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToPlainBuildersType_whenOnlyBuildersOfAnotherLabelAreThreadSafe(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "doorBuilder", "SendableInstantiator<Door>"),
					("@Instantiated", "gateBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "doorBuilder", "SendableInstantiator<Door>"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let door = screen.doorBuilder.instantiate(), gate = screen.gateBuilder.instantiate()
			print([door.lamp, door.doorBuilder.instantiate().lamp, gate.lamp, gate.doorBuilder.instantiate().lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["nil", "nil", "set", "nil"]"#,
		)
	}

	/// The mocked type declares the value itself, beside a loop that it isn’t on.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToThreadSafeWrappersType_whenMockedTypeDeclaresItBesideLoop(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "door", "Door"),
					("@Instantiated", "leaf", "SendableLazilyInstantiated<Leaf>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated", "hall", "LazilyInstantiated<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "gateBuilder", "Instantiator<Door>"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Leaf", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			print([screen.lamp, screen.leaf.instance.lamp, screen.door.hall.instance.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set"]"#,
		)
	}

	/// `Door` requires the value that only the mocked type declares, in every round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToThreadSafeBuildersTypeInEveryRound_whenLoopRequiresIt(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Door", properties: [
					("@Received", "lamp", "Lamp?"),
					("@Instantiated", "leafBuilder", "SendableInstantiator<Leaf>"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Leaf", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let door = screen.doorBuilder.instantiate()
			print([screen.lamp, door.lamp, door.leafBuilder.instantiate().lamp, door.doorBuilder.instantiate().leafBuilder.instantiate().lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set", "set"]"#,
		)
	}

	/// `Hall` reads the value of the mocked type in the first round and that of the `Screen` which `Room` builds in later ones.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesNilToThreadSafeWrappersType_whenLoopReadsValueOfTwoDeclarations(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated", "hall", "LazilyInstantiated<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "room", "LazilyInstantiated<Room>"),
				]),
				FixtureType("Room", properties: [
					("@Instantiated", "leaf", "SendableLazilyInstantiated<Leaf>"),
					("@Instantiated", "screen", "LazilyInstantiated<Screen>"),
				]),
				FixtureType("Leaf", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let hall = screen.doorBuilder.instantiate().hall.instance
			let next = hall.room.instance.screen.instance
			print([screen.lamp, hall.lamp, hall.room.instance.leaf.instance.lamp, next.lamp, next.doorBuilder.instantiate().hall.instance.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "nil", "set", "set"]"#,
		)
	}

	/// Nothing in the module builds the `Lamp` that `Screen` requires, so `mock()` takes it, beside the override that `Vault`
	/// reads. `Door` builds `Screen` again in a thread-safe builder.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsItsOwnParameterToLaterRounds_whenAnotherTypeInstantiatesTheValueOnlyIfAvailable(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "lamp", "Lamp"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
					("@Instantiated", "vault", "Vault"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated", "screenBuilder", "SendableInstantiator<Screen>"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			passing: "lamp: Lamp(\"passed\"), ",
			overriding: "lamp_Lamp",
			reversesProperties: reversesProperties,
			running: """
			let second = screen.doorBuilder.instantiate().screenBuilder.instantiate()
			let third = second.doorBuilder.instantiate().screenBuilder.instantiate()
			print([screen.lamp, screen.vault.lamp, second.lamp, second.vault.lamp, third.lamp, third.vault.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["passed", "set", "passed", "nil", "passed", "nil"]"#,
		)
	}

	/// `Notes`, an app’s root, says what the erased `Lamp` is made of, so the mock makes one for `Screen`’s `Desk`, which requires
	/// it. `Vault` names nothing that fulfills its own, so it and the `Peek` it builds have none, as in the app.
	@Test(arguments: [false, true], [("Peek", false), ("Peek", true), ("SendableInstantiator<Peek>", false), ("SendableInstantiator<Peek>", true)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoMadeValuePastTypeThatCannotBuildIt_whenAnotherTypeNamesWhatFulfillsIt(reversesProperties: Bool, peek: (type: String, isRenamed: Bool)) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "desk", "Desk"),
					("@Instantiated", "vault", "Vault"),
				]),
				FixtureType("Desk", properties: [
					("@Received", "lamp", "Lamp"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "peek", peek.type),
				]),
				FixtureType("Peek", properties: [
					peek.isRenamed
						? ("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: Lamp.self, onlyIfAvailable: true)", "seen", "Lamp?")
						: ("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			besides: Self.rootThatMakesLamp,
			overriding: nil,
			reversesProperties: reversesProperties,
			running: """
			print([screen.lamp, screen.desk.lamp, screen.vault.lamp, screen.vault.peek\(peek.type == "Peek" ? "" : ".instantiate()").\(peek.isRenamed ? "seen" : "lamp")].map { $0?.name ?? "nil" })
			""",
			printed: #"["made", "made", "nil", "nil"]"#,
		)
	}

	/// As above, where `Alarm` asks for another type under the label, so the mock holds the label in two forms.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoMadeValuePastTypeThatCannotBuildIt_whenAnotherTypeAsksForLabelAsAnotherType(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "desk", "Desk"),
					("@Instantiated", "alarm", "Alarm"),
					("@Instantiated", "vault", "Vault"),
				]),
				FixtureType("Desk", properties: [
					("@Received", "lamp", "Lamp"),
				]),
				FixtureType("Alarm", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Siren?"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			besides: Self.rootThatMakesLamp,
			overriding: nil,
			reversesProperties: reversesProperties,
			running: """
			print([screen.desk.lamp, screen.vault.lamp, screen.vault.peek.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["made", "nil", "nil"]"#,
		)
	}

	/// `Notes` says what the erased `Lamp` is made of, as above. `Vault` is on a loop and the mock enters it in thread-safe wrappers alone.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoMadeValueToAnyRound_whenLoopEnteredInThreadSafeWrappersCannotBuildIt(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: Lamp.self)", "light", "Lamp"),
					("@Instantiated", "vaultBuilder", "SendableInstantiator<Vault>"),
					("@Instantiated", "vault", "SendableLazilyInstantiated<Vault>"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated", "vault", "Instantiator<Vault>"),
					("@Instantiated", "peek", "LazilyInstantiated<Peek>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			besides: Self.rootThatMakesLamp,
			overriding: nil,
			reversesProperties: reversesProperties,
			running: """
			let vaults = [screen.vaultBuilder.instantiate(), screen.vault.instance]
			print(([screen.light] + vaults.flatMap { [$0.lamp, $0.peek.instance.lamp, $0.vault.instantiate().peek.instance.lamp] }).map { $0?.name ?? "nil" })
			""",
			printed: #"["made", "nil", "nil", "nil", "nil", "nil", "nil"]"#,
		)
	}

	/// `Hall` is forwarded a value of its own for the `Peek` that `Vault` builds too, so `Leaf` is the only type that asks for one
	/// in a thread-safe function. `Holder`’s function is `Screen`’s own, or both mocks’.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToThreadSafeBuildersType_whenTypeBesideForwardsItsOwn(isSharedWithAnotherMock: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "vault", "Vault"),
					("@Instantiated", "holder", "Holder"),
					("@Instantiated", "leafBuilder", "SendableInstantiator<Leaf>"),
				]),
				FixtureType("Holder", properties: [
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Forwarded", "lamp", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Leaf", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			besides: isSharedWithAnotherMock ? FixtureType("Other", properties: [("@Instantiated", "holder", "Holder")]).source(isMocked: true, reversesProperties: false) : "",
			reversesProperties: reversesProperties,
			running: """
			let hall = screen.holder.hallBuilder.instantiate(Lamp("own"))
			print([screen.vault.lamp, screen.vault.peek.lamp, screen.leafBuilder.instantiate().lamp, hall.peek.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set", "own"]"#,
		)
	}

	/// `Peek` reads the mocked type’s own value in `Holder` and `Vault`’s in `Vault`. The function that builds `Holder` is
	/// `Screen`’s own, or both mocks’.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesNilToThreadSafeBuildersType_whenTypeReadsMockedTypesValueAndNearerOne(isSharedWithAnotherMock: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "vault", "Vault"),
					("@Instantiated", "holder", "Holder"),
					("@Instantiated", "leafBuilder", "SendableInstantiator<Leaf>"),
				]),
				FixtureType("Holder", properties: [
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Leaf", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			besides: isSharedWithAnotherMock ? FixtureType("Other", properties: [("@Instantiated", "holder", "Holder")]).source(isMocked: true, reversesProperties: false) : "",
			reversesProperties: reversesProperties,
			running: """
			print([screen.lamp, screen.holder.peek.lamp, screen.vault.lamp, screen.vault.peek.lamp, screen.leafBuilder.instantiate().lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set", "set", "nil"]"#,
		)
	}

	/// `Peek` reads the mocked type’s own value where `Screen` builds it and `Vault`’s where `Vault` does, as two properties,
	/// which differ in the label or in the wrapper alone.
	@Test(arguments: [("vaultsPeek", "Peek", ""), ("peek", "Instantiator<Peek>", ".instantiate()"), ("peek", "LazilyInstantiated<Peek>", ".instance")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToThreadSafeBuildersType_whenTypeReadsMockedTypesValueAndNearerOneAsTwoProperties(vaultsPeek: (label: String, type: String, read: String), reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
					("@Instantiated", "vault", "Vault"),
					("@Instantiated", "leafBuilder", "SendableInstantiator<Leaf>"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", vaultsPeek.label, vaultsPeek.type),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Leaf", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			print([screen.lamp, screen.peek.lamp, screen.vault.lamp, screen.vault.\(vaultsPeek.label)\(vaultsPeek.read).lamp, screen.leafBuilder.instantiate().lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set", "set", "set"]"#,
		)
	}

	/// `Peek` reads the value under another name and is built twice: for `Screen` and for `Vault`, both outside thread-safe
	/// builders, for `Screen` outside and `Vault` inside one, or as two properties inside one. An app that builds the value hands
	/// it to `Leaf` too. The mock would capture it for that, and a `Lamp` that isn’t `Sendable` stops it from compiling then.
	@Test(arguments: [
		(screensPeek: true, vault: "Vault", vaultsPeeks: ["Peek"], printed: #"["set", "nil", "set", "set", "set"]"#),
		(screensPeek: true, vault: "SendableInstantiator<Vault>", vaultsPeeks: ["Peek"], printed: #"["set", "nil", "set", "nil", "nil"]"#),
		(screensPeek: false, vault: "SendableInstantiator<Vault>", vaultsPeeks: ["Peek", "LazilyInstantiated<Peek>"], printed: #"["set", "nil", "nil", "nil", "nil"]"#),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesNilToThreadSafeBuildersType_whenTypeBuiltTwiceReadsValueUnderAnotherName(places: (screensPeek: Bool, vault: String, vaultsPeeks: [String], printed: String), reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "vault", places.vault),
					("@Instantiated", "leafBuilder", "SendableInstantiator<Leaf>"),
				] + (places.screensPeek ? [("@Instantiated", "peek", "Peek")] : [])),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				] + places.vaultsPeeks.enumerated().map { ("@Instantiated", "vaultsPeek\($0)", $1) }),
				Self.renamingPeek,
				FixtureType("Leaf", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			isLampSendable: false,
			reversesProperties: reversesProperties,
			running: """
			let vault = screen.vault\(places.vault == "Vault" ? "" : ".instantiate()")
			print([screen.lamp, screen.leafBuilder.instantiate().lamp, \(places.screensPeek ? "screen.peek.seen" : "vault.vaultsPeek1.instance.seen"), vault.lamp, vault.vaultsPeek0.seen].map { $0?.name ?? "nil" })
			""",
			printed: places.printed,
		)
	}

	/// `Peek` reads the value under another name, as one property of `Holder`, which stands outside a thread-safe builder and
	/// inside one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesNilToThreadSafeBuildersType_whenTypeReadsValueUnderAnotherNameOutsideThreadSafeBuilderAndInside(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "holder", "Holder"),
					("@Instantiated", "vaultBuilder", "SendableInstantiator<Vault>"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated", "holder", "Holder"),
				]),
				FixtureType("Holder", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				Self.renamingPeek,
			],
			isLampSendable: false,
			reversesProperties: reversesProperties,
			running: """
			let vault = screen.vaultBuilder.instantiate()
			print([screen.lamp, screen.holder.lamp, screen.holder.peek.seen, vault.holder.lamp, vault.holder.peek.seen].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set", "nil", "nil"]"#,
		)
	}

	/// `Peek` is built as two properties, and builds `Deep`, which reads the value, as one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesNilToThreadSafeBuildersType_whenTypeBeneathOneBuiltAsTwoPropertiesReadsMockedTypesValueAndNearerOne(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
					("@Instantiated", "vault", "Vault"),
					("@Instantiated", "leafBuilder", "SendableInstantiator<Leaf>"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "vaultsPeek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Instantiated", "deep", "Deep"),
				]),
				FixtureType("Deep", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Leaf", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			print([screen.lamp, screen.peek.deep.lamp, screen.vault.lamp, screen.vault.vaultsPeek.deep.lamp, screen.leafBuilder.instantiate().lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set", "set", "nil"]"#,
		)
	}

	/// `Peek` reads the mocked type’s own value, and another’s only beneath another mock.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToThreadSafeBuildersType_whenOnlyAnotherMocksTypeReadsNearerOne(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
					("@Instantiated", "leafBuilder", "SendableInstantiator<Leaf>"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Leaf", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			besides: FixtureType("Other", properties: [("@Instantiated", "vault", "Vault")]).source(isMocked: true, reversesProperties: false),
			reversesProperties: reversesProperties,
			running: """
			print([screen.lamp, screen.peek.lamp, screen.leafBuilder.instantiate().lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set"]"#,
		)
	}

	/// `Peek`, whose initializer has a default value, is built in `Hall`’s thread-safe function and in `Mid`’s. `Other` is
	/// mocked too, so the mocks share `Mid`’s function: two calls build `Peek` beneath `Screen`, although only one stands in
	/// `Screen`’s own functions.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToThreadSafeBuildersType_whenFunctionMocksShareBuildsTypeOfAnotherThreadSafeFunction(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "vault", "Vault"),
					("@Instantiated", "holder", "Holder"),
					("@Instantiated", "leafBuilder", "SendableInstantiator<Leaf>"),
				]),
				FixtureType("Holder", properties: [("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>")]),
				FixtureType("Hall", properties: [
					("@Forwarded", "lamp", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "mid", "Mid"),
				]),
				FixtureType("Mid", properties: [("@Instantiated", "peek", "Peek")]),
				FixtureType("Peek", properties: [("@Received(onlyIfAvailable: true)", "lamp", "Lamp?")], hasDefaultValue: true),
				FixtureType("Leaf", properties: [("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?")]),
			],
			besides: FixtureType("Other", properties: [("@Instantiated", "holder", "Holder")]).source(isMocked: true, reversesProperties: false),
			reversesProperties: reversesProperties,
			running: """
			let hall = screen.holder.hallBuilder.instantiate(Lamp("own"))
			print([screen.vault.lamp, screen.vault.mid.peek.lamp, screen.leafBuilder.instantiate().lamp, hall.peek.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set", "own"]"#,
		)
	}

	/// `Leaf` reads the mocked type’s own value in one thread-safe builder and `Mid`’s beneath the other. Each builder has a
	/// function of its own, so `Leaf` is written in two places and none is asked for both values.
	@Test(arguments: ["SendableInstantiator", "SendableLazilyInstantiated"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideBeneathThreadSafeBuilders_whenOneReaderGetsMockedTypesValueInOneAndNearerOneInOther(wrapper: String, reversesProperties: Bool) async throws {
		let read = wrapper == "SendableInstantiator" ? "instantiate()" : "instance"
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "mid", "\(wrapper)<Mid>"),
					("@Instantiated", "leaf", "\(wrapper)<Leaf>"),
				]),
				FixtureType("Mid", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "leaf", "Leaf"),
				]),
				FixtureType("Leaf", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let mid = screen.mid.\(read)
			print([screen.lamp, mid.lamp, mid.leaf.lamp, screen.leaf.\(read).lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set", "set"]"#,
		)
	}

	/// The mocked type and `Depot`, two types beneath the one that the thread-safe builder makes, both instantiate the value.
	/// `Screen` is the module’s only mock, or one of two.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideBeneathThreadSafeBuilder_whenTypeFurtherBeneathInstantiatesMockedTypesValueToo(hasAnotherMock: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [("@Instantiated", "mid", "Mid")]),
				FixtureType("Mid", properties: [("@Instantiated", "depot", "Depot")]),
				FixtureType("Depot", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "leaf", "Leaf"),
				]),
				FixtureType("Leaf", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			besides: hasAnotherMock ? FixtureType("Other", properties: []).source(isMocked: true, reversesProperties: false) : "",
			reversesProperties: reversesProperties,
			running: """
			let depot = screen.hallBuilder.instantiate().mid.depot
			print([screen.lamp, depot.lamp, depot.leaf.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set"]"#,
		)
	}

	// MARK: Private

	/// A root of an app that builds `Screen` and says that the erased `Lamp` is made of a `Bulb`.
	private static let rootThatMakesLamp = """
	@Instantiable
	public final class Bulb: Instantiable {
	    public init() {}
	}
	extension Lamp {
	    public convenience init(_: Bulb) { self.init("made") }
	}
	@Instantiable(isRoot: true)
	public final class Notes: Instantiable {
	    public init(lamp: Lamp, screen: Screen) {
	        self.lamp = lamp
	        self.screen = screen
	    }
	    @Instantiated(fulfilledByType: "Bulb", erasedToConcreteExistential: true) let lamp: Lamp
	    @Instantiated let screen: Screen
	}

	"""

	/// The label also names the `Sendable` builder of `Card`, and `Hall`, which another one makes, builds the same `Reader`. No
	/// `Reader` gets a `Lamp` that isn’t `Sendable` where only the mocked type hides the label from `Hall`, where a type beneath
	/// `Hall` builds the `Reader`, or where a `Sendable` builder stands inside the function that makes `Hall`.
	@Test(arguments: OtherOwner.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToNoReader_whenSendableFunctionBesideBuilderOfSameLabelHoldsReader(hall: OtherOwner, reversesProperties: Bool) async throws {
		let needsLamp = ("@Received", "lamp", "SendableInstantiator<Card>")
		let reader = ("@Instantiated", "reader", "Reader")
		let propertiesOfHall = switch hall {
		case .withoutTheBuilder: [reader]
		case .withReaderBeneath: [("@Instantiated", "shelf", "Shelf"), needsLamp]
		case .withSendableBuilder: [reader, ("@Instantiated", "shelfBuilder", "SendableInstantiator<Shelf>"), needsLamp]
		}
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
					hall == .withoutTheBuilder ? needsLamp : ("@Instantiated", "deskBuilder", "Instantiator<Desk>"),
				]),
				FixtureType("Card", properties: [
					("@Instantiated", "desk", "Desk"),
					reader,
				]),
				FixtureType("Desk", properties: [
					needsLamp,
				]),
				FixtureType("Hall", properties: propertiesOfHall),
				FixtureType("Shelf", properties: hall == .withReaderBeneath ? [reader] : []),
				Self.reader,
			],
			overriding: "lamp_Lamp",
			isLampSendable: false,
			isLampRead: false,
			reversesProperties: reversesProperties,
			running: """
			let card = screen\(hall == .withoutTheBuilder ? "" : ".deskBuilder.instantiate()").lamp.instantiate()
			let hall = screen.hallBuilder.instantiate()
			print([card.reader, card.desk.lamp.instantiate().reader, hall\(hall == .withReaderBeneath ? ".shelf" : "").reader].map { $0.lamp?.name ?? "nil" })
			""",
			printed: #"["nil", "nil", "nil"]"#,
		)
	}

	/// What `Hall` holds in `mock_handsOverrideToNoReader_whenSendableFunctionBesideBuilderOfSameLabelHoldsReader`.
	enum OtherOwner: CaseIterable {
		case withoutTheBuilder
		case withReaderBeneath
		case withSendableBuilder
	}

	/// `Card`, which the builder of the label makes, reads the `Lamp` itself as well as through its `Reader`, which `Hall` builds
	/// alike. The builder that `Desk` needs hides the label from `Card` alone.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToReaderBeneathOnly_whenTypeOfSendableBuilderOfSameLabelReadsItToo(reversesProperties: Bool) async throws {
		let needsLamp = ("@Received", "lamp", "SendableInstantiator<Card>")
		let reader = ("@Instantiated", "reader", "Reader")
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
					("@Instantiated", "deskBuilder", "Instantiator<Desk>"),
				]),
				FixtureType("Card", properties: [
					("@Instantiated", "desk", "Desk"),
					reader,
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Desk", properties: [needsLamp]),
				FixtureType("Hall", properties: [reader, needsLamp]),
				Self.reader,
			],
			overriding: "lamp_Lamp",
			reversesProperties: reversesProperties,
			running: """
			let card = screen.deskBuilder.instantiate().lamp.instantiate()
			print([card.lamp, card.reader.lamp, card.desk.lamp.instantiate().lamp, card.desk.lamp.instantiate().reader.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["nil", "set", "nil", "set"]"#,
		)
	}

	/// `Screen` needs the `Sendable` builder of `Card`, which goes by the label `lamp` too. A test’s value reaches the loop
	/// through that builder in every round, whatever else enters the loop, and reaches nothing that `Screen` builds itself.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToReaderOnLoop_whenMockedTypeNeedsBuilderOfSameLabelAndEntersLoopByPropertiesOfItsOwn(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: Self.typesOfLoop(enteredBy: [
				("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
				("@Instantiated", "spareBuilder", "SendableInstantiator<Hall>"),
			]),
			overriding: "lamp_Lamp",
			reversesProperties: reversesProperties,
			running: """
			let desks = [screen.lamp.instantiate().hall.desk, screen.hallBuilder.instantiate().desk, screen.spareBuilder.instantiate().desk]
			print((desks + desks.map { $0.cardBuilder.instantiate().hall.desk }).map { $0.lamp?.name ?? "nil" })
			""",
			printed: #"["set", "nil", "nil", "set", "nil", "nil"]"#,
		)
	}

	/// `Screen` builds the `Hall` as the property that `Card` builds it as, so the loop is written for both.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToReaderOnLoop_whenMockedTypeNeedsBuilderOfSameLabelAndEntersLoopByPropertyOfLoop(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: Self.typesOfLoop(enteredBy: [("@Instantiated", "hall", "Hall")]),
			overriding: "lamp_Lamp",
			reversesProperties: reversesProperties,
			running: """
			let desks = [screen.lamp.instantiate().hall.desk, screen.hall.desk]
			print(desks.map { $0.lamp?.name ?? "nil" })
			""",
			printed: #"["set", "nil"]"#,
		)
	}

	private static func typesOfLoop(enteredBy properties: [(macro: String, label: String, type: String)]) -> [FixtureType] {
		[
			FixtureType("Screen", properties: [("@Received", "lamp", "SendableInstantiator<Card>")] + properties),
			FixtureType("Card", properties: [("@Instantiated", "hall", "Hall")]),
			FixtureType("Hall", properties: [("@Instantiated", "desk", "Desk")]),
			FixtureType("Desk", properties: [
				("@Instantiated", "cardBuilder", "SendableInstantiator<Card>"),
				("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
			]),
		]
	}

	/// Reads `lamp` only if available.
	private static let reader = FixtureType("Reader", properties: [
		("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
	])

	private static let renamingPeek = FixtureType("Peek", properties: [
		("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: Lamp.self, onlyIfAvailable: true)", "seen", "Lamp?"),
	])

	private var filesToDelete: [URL]

	/// One type of a fixture: its name and its properties, each its macro, label and type.
	private struct FixtureType {
		init(_ name: String, properties: [(macro: String, label: String, type: String)], hasDefaultValue: Bool = false, isSendable: Bool = true, actorsLamp: String? = nil) {
			self.name = name
			self.properties = properties
			self.hasDefaultValue = hasDefaultValue
			self.isSendable = isSendable
			self.actorsLamp = actorsLamp
		}

		let name: String
		let properties: [(macro: String, label: String, type: String)]
		/// Whether the initializer takes one more parameter, with a default value, so that a mock configures it.
		let hasDefaultValue: Bool
		/// Whether a class of the type is `Sendable`, unchecked.
		let isSendable: Bool
		/// How the initializer of an `actor` finds the `lamp` in what it takes. The `actor` says from outside whether there is one
		/// (`hasLamp`). `nil` where the type is a class.
		let actorsLamp: String?

		func source(isMocked: Bool, reversesProperties: Bool) -> String {
			let properties = reversesProperties ? properties.reversed() : properties
			return """
			@Instantiable\(isMocked ? "(generateMock: true)" : "")
			public \(actorsLamp == nil ? "final class \(name): Instantiable\(isSendable ? ", @unchecked Sendable" : "")" : "actor \(name): Instantiable") {
			    public init(\((properties.map { "\($0.label): \($0.type)" } + (hasDefaultValue ? ["size: Int = 1"] : [])).joined(separator: ", "))) {
			\(((actorsLamp.map { ["        hasLamp = \($0) != nil"] } ?? []) + properties.map { "        self.\($0.label) = \($0.label)" }).joined(separator: "\n"))
			    }
			\((properties.map { "    \($0.macro) public let \($0.label): \($0.type)" } + (actorsLamp == nil ? [] : ["    public nonisolated let hasLamp: Bool"])).joined(separator: "\n"))
			}

			"""
		}
	}

	/// Generates the code of `types`, whose first one is mocked, and of `declarations`, compiles it with a `main.swift` that hands
	/// `mock()` `arguments`, sets `override` in `screen`, if any, and goes on with `program`, runs it, and expects it to print `expected`. Where no type reads the
	/// `Lamp` (`isLampRead`), the compiler warns of the unused override, as in published SafeDI 2.4.6’s code, so the code is
	/// compiled with the program alone, which accepts a warning.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectReleasedPrint(ofTypes types: [FixtureType], besides declarations: String = "", passing arguments: String = "", overriding override: String? = "lamp", isLampSendable: Bool = true, isLampRead: Bool = true, reversesProperties: Bool, running program: String, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let fixtureFiles = ["Types.swift": """
		import SafeDI
		public final class Lamp\(isLampSendable ? ": Sendable" : "") {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}
		public final class Siren: Sendable {}

		""" + declarations + types.enumerated().map { $1.source(isMocked: $0 == 0, reversesProperties: reversesProperties) }.joined()]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: !isLampRead)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles, sourceLocation: sourceLocation)),
			running: """
			let screen = Screen.mock(\(arguments)\(override.map { "safeDIOverrides: .init(\($0): Lamp(\"set\"))" } ?? ""))
			\(program)
			""",
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}
}
