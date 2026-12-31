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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A library’s loop makes a value in each round, and a level that it opens for the next step doesn’t take that value: a `Sendable`
/// level takes few, and one that leads to a place on several ways takes what each of them makes. What the app fills the place with
/// would get the app’s first value in every later round, where one module’s code hands it the nearest one, so the app is refused
/// (`SeamValuesLeftOutOfLevels`).
///
/// `Kit`’s seam `Room` leads to a `Shelf`, whose place `hat` `Middle`’s `HatFill` fills. It opens a `Den`, which holds a `Room`
/// again. The app’s `VentFill` fills the place `vent` in the loop and reads its `lamp`.
struct SafeDIToolLibraryValueLeftOutOfLevelTests: ~Copyable {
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

	@Test(arguments: Loop.allCases.filter { $0 != .nookOpensRoomAgainBesideHall }, [false, true])
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenLevelOfSomeRoundLeavesOutValueThatTheLoopMakes(loop: Loop, reversed: Bool) async {
		let app = loop.app()
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: \(loop.message)
			\(fixtures[loop.makerModule]!["\(loop.makerModule).swift"]):\(Self.line(ofLampIn: loop.maker, of: app.modules(reversed: reversed).first { $0.name == loop.makerModule }!)):2: note: `\(loop.maker)` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A level of this loop leaves the lamp out too, but in this app no type reads one there.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenLevelThatLeavesItOutLeadsToNoReader(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.nookOpensRoomAgainBesideHall.app(), reversed: reversed)
	}

	/// What the error advises, and for a shelf that reads the lamp only if available what the next error does: that it requires one.
	/// Where the way back is a `Sendable` builder, a plain one, and a `Room` that receives the lamp.
	@Test(arguments: Loop.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenTheAppFollowsTheAdvice(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop.app(isRemedied: true), reversed: reversed)
	}

	/// Every way to the place makes a lamp, so no level leaves one out.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenEachWayToThePlaceMakesOne(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.everyWayMakesLamp, reversed: reversed)
	}

	/// Only some ways to the place make a lamp nearer than the round’s, but what holds the place requires one, so every level has it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenTypeAroundThePlaceRequiresOne(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.shelfRequiresLamp, reversed: reversed)
	}

	/// A library type that takes an optional lamp itself hands it on to what reads one only if available, in every round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenFillReadsItOnlyIfAvailable(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.shelfReceivesLampOnlyIfAvailable.app(readsOnlyIfAvailable: true), reversed: reversed)
	}

	/// The app fills a place of the called library’s shelf beside the library’s own place, and both get the lamp of their round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenTheAppFillsPlaceOfCalledLibraryToo(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.appFillsPlaceOfShelfToo, reversed: reversed)
	}

	/// The library below makes the shelf’s level, so the nook’s lamp reaches the place as the shelf’s own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenAnotherLibrarysShelfReceivesIt(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.shelfIsOfLibraryBelow, reversed: reversed)
	}

	/// `HatFill` opens the next `Room` itself, as a recipe’s row of related recipes opens the page of the next one. `Kit` makes the
	/// level for that `Room` anew in each round and hands it to `HatFill`’s builder, so the app’s builder for `vent` holds the lamp of
	/// the last nook. Where a `Den` stands between, the level that `HatFill` hands on is the one around, without that lamp
	/// (`shelfReceivesLampOnlyIfAvailable`).
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenHatFillOpensRoomItself(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.hatFillOpensRoomItself, reversed: reversed)
	}

	/// `Den` opens one library type through a `Sendable` builder and the other through a plain one. Its `Sendable` level leaves out the
	/// lamp of the way to the plain one, but its function has the plain level beside it, which holds the lamp.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenPlainLevelBesideSendableOneHoldsIt(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.denOpensTwoLibraryTypes, reversed: reversed)
	}

	/// A `Sendable` builder of `House` opens the loop, but no way round leads back to `House`. Each round opens its levels anew, so the
	/// app’s builder for `vent` holds the lamp of the last `CapFill`, though the shelf takes a lamp only if one is handed on.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenOnlyTheWayIntoTheLoopIsSendableBuilder(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.app(
			kit: [
				("Room", ["@Instantiated let cap: LazilyInstantiated<any Cap>", "@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("Shelf", ["@Received(onlyIfAvailable: true) let lamp: Lamp?", "@Instantiated let hat: any Hat"]),
			],
			middle: [
				("CapFill", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]),
				("HatFill", ["@Instantiated let vent: any Vent", "@Instantiated let den: Instantiator<Den>"]),
				("Den", ["@Instantiated let room: Instantiator<Room>"]),
				("House", ["@Instantiated let room: SendableInstantiator<Room>"]),
			],
		), reversed: reversed)
	}

	/// `Hall` opens the place in a `@Sendable` function itself and outside one through its `Room`, which makes a lamp, as a shop’s tab
	/// opens a product’s page itself and through its list. Each has a level of its own, and only the `Room`’s lamp is on the loop.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenHallOpensPlaceInSendableFunctionBesideRoom(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.hallOpensPlaceBesideRoom, reversed: reversed)
	}

	/// `House`’s public mock leads round the same loop through what fills the place of `Room`’s public mock, and a test’s mock that
	/// calls it is refused as the app is.
	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenLevelOfPublicMocksRoundLeavesOutValue(reversed: Bool) async {
		let app = Loop.roomIsBehindSendableBuilder.app(isMock: true)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: \(Loop.roomIsBehindSendableBuilder.message)
			\(fixtures["Kit"]!["Kit.swift"]):\(Self.line(ofLampIn: "Nook", of: app.modules(reversed: reversed)[0])):2: note: `Nook` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `House` opens the loop in a `@Sendable` function, whose `Nook` comes back to a level that no way leads to there, or that one
	/// leads to in some order of the properties alone. Nothing on the loop makes a value, so a level made for it leaves none out.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundTheCallersLamp_whenLevelMadeForLaterRoundsLeavesOutNoValue(shelfReceivesLamp: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(Loop.app(
			kit: [
				("Room", ["@Instantiated let shelfBuilder: Instantiator<Shelf>", "@Instantiated let nookBuilder: SendableInstantiator<Nook>"]),
				("Nook", ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("Shelf", (shelfReceivesLamp ? ["@Received let lamp: Lamp"] : []) + ["@Instantiated let hat: any Hat"]),
			],
			middle: [
				("HatFill", ["@Instantiated let den: Instantiator<Den>"]),
				("Den", ["@Instantiated let vent: any Vent", "@Instantiated let room: Room"]),
				("House", ["@Instantiated let den: SendableInstantiator<Den>"]),
			],
		), reversed: reversed)
	}

	// MARK: Growth

	/// Each of the ways makes a value of its own, and the loop comes round through each.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesLeftOutInProportionToWays_whenEachWayMakesValueOfItsOwn() async {
		var steps = [Int]()
		var labels = [Int]()
		for ways in [8, 16, 32, 64] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Loop.manyNooks(count: ways).modules(reversed: false)
			_ = await GenerationWork.$observer.withValue(work.observer) {
				try? await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesLeftOutOfLevels ? $0 + $1.elementCount : $0 })
			labels.append(work.recorded.reduce(0) { $1.step == .settlingLabelsOfLevels ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [5_573, 9_613, 18_248, 35_273])
		#expect(labels == [580, 580, 800, 1_110])
		// Twice the ways take no more than twice the steps.
		#expect(steps[3] - steps[2] <= 2 * (steps[2] - steps[1]))
		#expect(labels[3] - labels[2] <= 2 * (labels[2] - labels[1]))
	}

	// MARK: Loop

	/// Where the level that leaves the lamp out stands.
	enum Loop: CaseIterable {
		/// The place is a `Sendable` builder, and what fills another place of `Room` makes the lamp and leads back.
		case placeIsSendableBuilder
		/// The nook’s way back to the next `Room` leads through a `Sendable` builder, and `Room` opens the place beside the nook.
		case wayBackIsSendableBuilder
		/// `Den` opens `Room` through a `Sendable` builder, and `Room` opens its `Shelf` itself and through the nook.
		case roomIsBehindSendableBuilder
		/// All builders are plain, `Room` opens its `Shelf` itself and through the nook, and the shelf reads the lamp only where one is
		/// handed on, so the way without a nook hands on what the level around has.
		case shelfReceivesLampOnlyIfAvailable
		/// All builders are plain, `Room` opens its `Shelf` itself and through the nook, and the shelf requires a lamp, so the way
		/// without a nook hands on the app’s in the first round. The place is beside the next `Room`.
		case shelfRequiresLampFromAbove
		/// `HatFill` opens `Loft` through a `Sendable` builder, whose function hands `Den` and the porch beneath a `Sendable` level alone,
		/// and each of `Room`’s shelves is behind a `Sendable` builder.
		case denIsBehindLoft
		/// `HatFill` opens `Den` through a `Sendable` builder. What fills `cap` in the `Room` beneath makes the lamp, and `Den`’s function
		/// hands it a `Sendable` level alone, though the plain one leads the same way and holds the lamp.
		case capIsBeneathSendableDen
		/// All that `Hall` opens is plain but for its own place beside `Room`. `Room` makes the lamp, and its nook’s way back is a
		/// `Sendable` builder, in whose function `Room`’s place is filled from the level of `Hall`’s.
		case nookOpensRoomAgainBesideHall

		var maker: String {
			switch self {
			case .denIsBehindLoft: "Shelf"
			case .nookOpensRoomAgainBesideHall: "Room"
			case .placeIsSendableBuilder, .capIsBeneathSendableDen: "CapFill"
			case .wayBackIsSendableBuilder, .roomIsBehindSendableBuilder, .shelfReceivesLampOnlyIfAvailable, .shelfRequiresLampFromAbove: "Nook"
			}
		}

		var makerModule: String {
			switch self {
			case .placeIsSendableBuilder, .capIsBeneathSendableDen: "Middle"
			case .wayBackIsSendableBuilder, .roomIsBehindSendableBuilder, .shelfReceivesLampOnlyIfAvailable, .shelfRequiresLampFromAbove, .denIsBehindLoft, .nookOpensRoomAgainBesideHall: "Kit"
			}
		}

		var message: String {
			let advice = "Move `VentFill` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies."
			func declaresBetween(_ opening: String, _ reopening: String, _ remade: String, _ place: String, _ builder: String) -> String {
				"`VentFill` receives `lamp: Lamp`, which `\(maker)` declares between where \(opening) and where `\(reopening)` instantiates it again. Inline, the `\(remade)` built again receives `\(maker)`’s `lamp`, but SafeDI can hand the builder for \(place) (`vent` of `\(builder)`) the `lamp` of an earlier level of that cycle. \(advice)"
			}
			func declaresOutside(_ opened: String, _ place: String, _ builder: String) -> String {
				"`VentFill` receives `lamp: Lamp`, which `\(maker)` declares outside the `@Sendable` function that builds `\(opened)`, and SafeDI hands the builder for \(place) (`vent` of `\(builder)`) only what that function binds. \(advice)"
			}
			return switch self {
			case .placeIsSendableBuilder:
				declaresOutside("vent: SendableErasedInstantiator<(), any Vent>", "`Den`’s `vent: SendableErasedInstantiator<(), any Vent>`", "ventFill_VentSendableBuilder")
			case .wayBackIsSendableBuilder:
				declaresOutside("hat: SendableErasedInstantiator<(), any Hat>", "`EndFill`’s `vent: any Vent`", "ventSendableBuilder")
			case .roomIsBehindSendableBuilder:
				declaresBetween("`Shelf` instantiates `hat: any Hat`", "Shelf", "Room", "`Den`’s `vent: any Vent`", "ventSendableBuilder")
			case .shelfReceivesLampOnlyIfAvailable:
				declaresBetween("`House` instantiates `den: Instantiator<Den>`", "HatFill", "Den", "`HatFill`’s `vent: any Vent`", "ventBuilder")
			case .shelfRequiresLampFromAbove:
				declaresBetween("`House` instantiates `den: Instantiator<Den>`", "HatFill", "Den", "`Den`’s `vent: any Vent`", "ventBuilder")
			case .denIsBehindLoft:
				declaresBetween("`House` instantiates `den: SendableInstantiator<Den>`", "HatFill", "Den", "`HatFill`’s `vent: any Vent`", "ventSendableBuilder")
			case .capIsBeneathSendableDen:
				declaresBetween("`House` instantiates `room: Instantiator<Room>`", "CapFill", "Room", "`HatFill`’s `vent: any Vent`", "ventSendableBuilder")
			case .nookOpensRoomAgainBesideHall:
				preconditionFailure("Every round gets its lamp.")
			}
		}

		/// - Parameters:
		///   - isRemedied: Whether the app follows the advice of the errors.
		///   - readsOnlyIfAvailable: Whether `VentFill` takes an optional lamp, where `shelfReceivesLampOnlyIfAvailable`.
		func app(isRemedied: Bool = false, readsOnlyIfAvailable: Bool = false, isMock: Bool = false) -> LibraryOwnTreeApp {
			let vent = "@Instantiated let vent: any Vent"
			let den = "@Instantiated let den: Instantiator<Den>"
			let lamp = "@Instantiated let lamp: Lamp"
			let shelfBuilder = "@Instantiated let shelfBuilder: Instantiator<Shelf>"
			let nook = "@Instantiated let nookBuilder: Instantiator<Nook>"
			let hat = "@Instantiated let hat: any Hat"
			let room = "@Instantiated let room: Room"
			return switch self {
			case .placeIsSendableBuilder:
				Self.app(
					kit: [
						("Room", ["@Instantiated(fulfilledByType: \"CapFill\") let cap: ErasedInstantiator<(), any Cap>", shelfBuilder]),
						("Shelf", ["@Received let lamp: Lamp", hat]),
					],
					middle: [
						("CapFill", [lamp, "@Instantiated let room: Instantiator<Room>"]),
						("HatFill", [den]),
						("Den", ["@Instantiated(fulfilledByType: \"VentFill\") let vent: SendableErasedInstantiator<(), any Vent>", room]),
						("House", ["@Instantiated let room: SendableInstantiator<Room>"]),
					],
					isRemedied: isRemedied,
					isMock: isMock,
				)
			case .wayBackIsSendableBuilder:
				Self.app(
					kit: [
						("Room", (isRemedied ? ["@Received let lamp: Lamp"] : []) + [nook, "@Instantiated(fulfilledByType: \"EndFill\") let end: ErasedInstantiator<(), any End>"]),
						("Nook", [lamp, shelfBuilder]),
						("Shelf", ["@Instantiated(fulfilledByType: \"HatFill\") let hat: \(isRemedied ? "" : "Sendable")ErasedInstantiator<(), any Hat>"]),
					],
					middle: [
						("EndFill", [vent]),
						("HatFill", [den]),
						("Den", [room]),
						("House", ["@Instantiated let room: Instantiator<Room>"]),
					],
					isRemedied: false,
					isMock: isMock,
				)
			case .roomIsBehindSendableBuilder:
				Self.app(
					kit: [
						("Room", [nook, shelfBuilder]),
						("Nook", [lamp, shelfBuilder]),
						("Shelf", [isRemedied ? "@Received let lamp: Lamp" : "@Received(onlyIfAvailable: true) let lamp: Lamp?", hat]),
					],
					middle: [
						("HatFill", [den]),
						("Den", [vent, "@Instantiated let room: SendableInstantiator<Room>"]),
						("House", ["@Instantiated let room: Instantiator<Room>"]),
					],
					isRemedied: isRemedied,
					isMock: isMock,
				)
			case .shelfReceivesLampOnlyIfAvailable:
				Self.app(
					kit: [
						("Room", [nook, shelfBuilder]),
						("Nook", [lamp, shelfBuilder]),
						("Shelf", [isRemedied ? "@Received let lamp: Lamp" : "@Received(onlyIfAvailable: true) let lamp: Lamp?", hat]),
					],
					middle: [
						("HatFill", [vent, den]),
						("Den", [room]),
						("House", [den]),
					],
					isRemedied: isRemedied,
					readsOnlyIfAvailable: readsOnlyIfAvailable,
					isMock: isMock,
				)
			case .shelfRequiresLampFromAbove:
				Self.app(
					kit: [
						("Room", [shelfBuilder, nook]),
						("Nook", [lamp, shelfBuilder]),
						("Shelf", ["@Received let lamp: Lamp", hat]),
					],
					middle: [
						("HatFill", [den]),
						("Den", [vent, room]),
						("House", [den]),
					],
					isRemedied: isRemedied,
					isMock: isMock,
				)
			case .denIsBehindLoft:
				Self.app(
					kit: [
						("Room", ["@Instantiated let shelf: SendableInstantiator<Shelf>", "@Instantiated let bareShelf: SendableInstantiator<BareShelf>"]),
						("Shelf", [hat, lamp]),
						("BareShelf", [hat]),
					],
					middle: [
						("HatFill", [den, "@Instantiated let loft: SendableInstantiator<Loft>", vent]),
						("Loft", [lamp, den]),
						("Den", ["@Instantiated let porch: Porch"]),
						("Porch", [room]),
						("House", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let den: SendableInstantiator<Den>"]),
					],
					isRemedied: isRemedied,
					isMock: isMock,
				)
			case .capIsBeneathSendableDen:
				Self.app(
					kit: [
						("Room", [shelfBuilder, "@Instantiated(fulfilledByType: \"CapFill\") let cap: ErasedInstantiator<(), any Cap>"]),
						("Shelf", [hat, isRemedied ? "@Received let lamp: Lamp" : "@Received(onlyIfAvailable: true) let lamp: Lamp?"]),
					],
					middle: [
						("CapFill", ["@Instantiated let room: Instantiator<Room>", lamp]),
						("HatFill", ["@Instantiated let den: SendableInstantiator<Den>", vent]),
						("Den", ["@Instantiated let room: Instantiator<Room>", lamp]),
						("House", ["@Instantiated let room: Instantiator<Room>"]),
					],
					isRemedied: isRemedied,
					isMock: isMock,
				)
			case .nookOpensRoomAgainBesideHall:
				Self.app(
					kit: [
						("Nook", ["@Instantiated let room: SendableInstantiator<Room>"]),
						("Room", ["@Instantiated(fulfilledByType: \"HatFill\") let hat: ErasedInstantiator<(), any Hat>", lamp, "@Instantiated let nook: Nook"]),
						("Hall", ["@Instantiated(fulfilledByType: \"HatFill\") let hat: SendableErasedInstantiator<(), any Hat>", room]),
					],
					middle: [
						("HatFill", [room, vent]),
						("House", ["@Instantiated let hall: Hall"]),
					],
					isRemedied: isRemedied,
					isMock: isMock,
				)
			}
		}

		/// `Room` makes a lamp and opens its `Shelf` through two nooks, of which one makes a nearer one.
		static let everyWayMakesLamp = app(
			kit: [
				("Room", ["@Instantiated let lamp: Lamp", "@Instantiated let nookBuilder: Instantiator<Nook>", "@Instantiated let bareNookBuilder: Instantiator<BareNook>"]),
				("Nook", ["@Instantiated let lamp: Lamp", "@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("BareNook", ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("Shelf", ["@Received let lamp: Lamp", "@Instantiated let vent: any Vent", "@Instantiated let hat: any Hat"]),
			],
			middle: [
				("HatFill", ["@Instantiated let den: Instantiator<Den>"]),
				("Den", ["@Instantiated let room: SendableInstantiator<Room>"]),
				("House", ["@Instantiated let den: Instantiator<Den>"]),
			],
		)

		/// `Den` makes a lamp in each round, and one of `Room`’s two nooks makes a nearer one. The shelf requires a lamp, so the level of
		/// each way to it holds the lamp of its round, also where `HatFill` opens the next `Den` through a `Sendable` builder.
		static let shelfRequiresLamp = app(
			kit: [
				("Room", ["@Instantiated let nookBuilder: Instantiator<Nook>", "@Instantiated let bareNookBuilder: Instantiator<BareNook>"]),
				("Nook", ["@Instantiated let lamp: Lamp", "@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("BareNook", ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("Shelf", ["@Received let lamp: Lamp", "@Instantiated let hat: any Hat"]),
			],
			middle: [
				("HatFill", ["@Instantiated let vent: any Vent", "@Instantiated let den: SendableInstantiator<Den>"]),
				("Den", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Room"]),
				("House", ["@Instantiated let den: Instantiator<Den>"]),
			],
		)

		/// `shelfRequiresLamp` with a place of the shelf that `Middle` leaves to the app, so that `House` passes it up beside its own.
		static let appFillsPlaceOfShelfToo = app(
			kit: [
				("Room", ["@Instantiated let nookBuilder: Instantiator<Nook>", "@Instantiated let bareNookBuilder: Instantiator<BareNook>"]),
				("Nook", ["@Instantiated let lamp: Lamp", "@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("BareNook", ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("Shelf", ["@Received let lamp: Lamp", "@Instantiated let vent: any Vent", "@Instantiated let hat: any Hat"]),
			],
			middle: [
				("HatFill", ["@Instantiated let vent: any Vent", "@Instantiated let den: SendableInstantiator<Den>"]),
				("Den", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Room"]),
				("House", ["@Instantiated let den: Instantiator<Den>"]),
			],
		)

		/// `Shelf` is a library type of a module beneath `Kit`, and the nook that opens it makes its lamp. All builders are plain.
		static let shelfIsOfLibraryBelow = app(
			low: [
				("Shelf", ["@Received let lamp: Lamp", "@Instantiated let hat: any Hat"]),
			],
			kit: [
				("Nook", ["@Instantiated let lamp: Lamp", "@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("Room", ["@Instantiated let nookBuilder: Instantiator<Nook>"]),
			],
			middle: [
				("HatFill", ["@Instantiated let vent: any Vent", "@Instantiated let den: Instantiator<Den>"]),
				("Den", ["@Instantiated let room: Room"]),
				("House", ["@Instantiated let room: Instantiator<Room>"]),
			],
		)

		/// `Room` opens its `Shelf` itself and through the nook that makes a lamp, and the shelf takes a lamp only if one is handed on.
		/// What fills the shelf’s place opens the next `Room`.
		static let hatFillOpensRoomItself = app(
			kit: [
				("Room", ["@Instantiated let nookBuilder: Instantiator<Nook>", "@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("Nook", ["@Instantiated let lamp: Lamp", "@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				("Shelf", ["@Received(onlyIfAvailable: true) let lamp: Lamp?", "@Instantiated let hat: any Hat"]),
			],
			middle: [
				("HatFill", ["@Instantiated let vent: any Vent", "@Instantiated let room: Instantiator<Room>"]),
				("House", ["@Instantiated let room: Instantiator<Room>"]),
			],
		)

		/// `Den` opens the library type `Front`, whose fill makes a lamp and opens the next `Den`, and the library type `Back`, whose fill
		/// holds the place and opens the next `Den` too.
		static let denOpensTwoLibraryTypes = app(
			kit: [
				("Front", ["@Instantiated let hat: any Hat"]),
				("Back", ["@Instantiated let cap: any Cap"]),
			],
			middle: [
				("HatFill", ["@Instantiated let lamp: Lamp", "@Instantiated let den: Instantiator<Den>"]),
				("CapFill", ["@Instantiated let vent: any Vent", "@Instantiated let den: Instantiator<Den>"]),
				("Den", ["@Instantiated let front: SendableInstantiator<Front>", "@Instantiated let back: Instantiator<Back>"]),
				("House", ["@Instantiated let den: Den"]),
			],
		)

		/// `Hall` opens the place behind a `Sendable` builder, and holds a `Room` that makes a lamp and opens the place by a plain one.
		static let hallOpensPlaceBesideRoom = app(
			kit: [
				("Room", ["@Instantiated(fulfilledByType: \"HatFill\") let hat: ErasedInstantiator<(), any Hat>", "@Instantiated let lamp: Lamp"]),
				("Hall", ["@Instantiated(fulfilledByType: \"HatFill\") let hat: SendableErasedInstantiator<(), any Hat>", "@Instantiated let room: Room"]),
			],
			middle: [
				("HatFill", ["@Instantiated let room: Room", "@Instantiated(fulfilledByType: \"VentFill\") let vent: ErasedInstantiator<(), any Vent>"]),
				("House", ["@Instantiated let hall: Hall"]),
			],
		)

		/// `Room` opens its `Shelf` through each of `count` nooks, each with a value of its own beside the lamp.
		static func manyNooks(count: Int) -> LibraryOwnTreeApp {
			app(
				kit: [
					("Room", (0..<count).map { "@Instantiated let nook\($0)Builder: Instantiator<Nook\($0)>" } + ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
					("Shelf", ["@Received(onlyIfAvailable: true) let lamp: Lamp?", "@Instantiated let hat: any Hat"]),
				] + (0..<count).flatMap { number in
					[
						("Nook\(number)", ["@Instantiated let lamp: Lamp", "@Instantiated let rope\(number): Rope\(number)", "@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
						("Rope\(number)", []),
					]
				},
				middle: [
					("HatFill", ["@Instantiated let den: Instantiator<Den>"]),
					("Den", ["@Instantiated let vent: any Vent", "@Instantiated let room: SendableInstantiator<Room>"]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
			)
		}

		/// The app of `Kit`’s and `Middle`’s types, each with its properties. `Room`, `Hall`, `House`, `Front` and `Back` are library types, or, where
		/// `isMock`, types with public mocks whose trees only their own modules can build. The types of `low` are library types of a module beneath.
		static func app(low: [(type: String, properties: [String])] = [], kit: [(type: String, properties: [String])], middle: [(type: String, properties: [String])], isRemedied: Bool = false, readsOnlyIfAvailable: Bool = false, isMock: Bool = false) -> LibraryOwnTreeApp {
			func declaration(_ name: String, _ properties: [String]) -> String {
				let place = ["CapFill": "Cap", "EndFill": "End", "HatFill": "Hat", "VentFill": "Vent"][name].map { "any \($0)" }
				let isLibraryType = ["Back", "Front", "Hall", "House", "Room"].contains(name) || low.contains { $0.type == name }
				let text = SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: name == "Root", conformance: place.map { String($0.dropFirst("any ".count)) }, fulfilling: place.map { "(\($0))" }, properties)
				guard isMock else { return text }
				let isBuiltAnywhere = ["Lamp", "Room", "Root", "VentFill"].contains(name)
				return (isBuiltAnywhere ? text : text.replacingOccurrences(of: "public init", with: "package init"))
					.replacingOccurrences(of: "generateDependencyTree: true", with: "generateMock: .public")
					.replacingOccurrences(of: "isRoot: true", with: "generateMock: true")
			}
			let ventFill = declaration("VentFill", [readsOnlyIfAvailable ? "@Received(onlyIfAvailable: true) let lamp: Lamp?" : "@Received let lamp: Lamp"])
			return LibraryOwnTreeApp(
				name: "value left out of level",
				text: """
				// module: \(low.isEmpty ? "Kit" : "Low") package: \(isMock ? "kit" : "shop")
				public protocol Cap: AnyObject, Sendable {}
				public protocol End: AnyObject, Sendable {}
				public protocol Hat: AnyObject, Sendable {}
				public protocol Vent: AnyObject, Sendable {}
				\(declaration("Lamp", []))
				\(low.isEmpty ? "" : low.map { declaration($0.type, $0.properties) }.joined(separator: "\n") + "\n// module: Kit package: shop\nimport Low\n")\(kit.map { declaration($0.type, $0.properties) }.joined(separator: "\n"))
				// module: Middle package: \(isMock ? "middle" : "shop")
				import Kit\(low.isEmpty ? "" : "\nimport Low")
				\(middle.map { declaration($0.type, $0.properties) }.joined(separator: "\n"))
				\(isRemedied ? ventFill : "")
				// module: App package: \(isMock ? "app" : "shop")
				import Kit\(low.isEmpty ? "" : "\nimport Low")
				import Middle
				\(isRemedied ? "" : ventFill)
				\(declaration("Root", ["@Instantiated let lamp: Lamp", "@Instantiated let house: Instantiator<House>"]))
				""",
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The number of the line of `module`’s file on which `type` declares its lamp.
	private static func line(ofLampIn type: String, of module: ModuleFixture) -> Int {
		let lines = module.swiftFileContentByFilePath["\(module.name).swift"]!.split(separator: "\n", omittingEmptySubsequences: false)
		let start = lines.firstIndex { $0.contains("final class \(type):") }!
		return lines[start...].firstIndex { $0.contains(" let lamp: ") }! + 1
	}

	/// Compiles `app` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}
}
