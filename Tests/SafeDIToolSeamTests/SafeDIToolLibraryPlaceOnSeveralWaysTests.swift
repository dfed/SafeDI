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
@testable import SafeDIToolTestSupport

/// `House`, a library type, leads to one place on several ways, of which some come round a loop through what fills another
/// library type’s place. What the loop does to the place holds whichever way `House` declares first.
struct SafeDIToolLibraryPlaceOnSeveralWaysTests: ~Copyable {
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

	/// `House` builds a `Shed`, which holds the place, and a `Yard`, whose `Door` leads back to it. A `Yard` builds a `Shed` too,
	/// so `Pane` would read the lamp that stands above the first `Yard` in every later one, though each `Door` makes its own.
	@Test(arguments: MakerOfOlderLamp.allCases.flatMap { maker in [false, true].map { (maker: maker, windowIsOptional: $0) } }, [false, true])
	mutating func generate_throwsUnfulfillable_whenHouseLeadsToThePlaceBesideTheLoopThatMakesTheValueAnew(app: (maker: MakerOfOlderLamp, windowIsOptional: Bool), reversed: Bool) async {
		let modules = Self.lampApp(maker: app.maker, windowIsOptional: app.windowIsOptional, paneReadsLamp: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp`, which `Door` declares between where `House` instantiates `yard: Yard` and where `Passage` instantiates it again. Inline, the `Yard` built again receives `Door`’s `lamp`, but SafeDI can hand the builder for `Shed`’s \(app.windowIsOptional ? "`window: (any Window)?` (`window` of `windowOptionalBuilder`)" : "`window: any Window` (`window` of `windowBuilder`)") the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
			\(fixtures["Doors"]!["Doors.swift"]):\(reversed ? 11 : 12):2: note: `Door` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Three rooms of what fills `Door`’s place each make a lamp and open the `Door` again behind a `Sendable` builder, so
	/// `Passage` enters its place again beneath each of three lamps. The error names the room that `Passage` declares first,
	/// however many of the ways back SafeDI follows.
	@Test(arguments: [["Attic", "Cellar", "Porch"], ["Attic", "Porch", "Cellar"], ["Cellar", "Attic", "Porch"], ["Cellar", "Porch", "Attic"], ["Porch", "Attic", "Cellar"], ["Porch", "Cellar", "Attic"]])
	mutating func generate_namesTheRoomDeclaredFirst_whenThreeRoomsMakeTheValueBeforeTheFillIsEnteredAgain(rooms: [String]) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `\(rooms[0])` declares between where `Door` instantiates `hall: any Hall` and where `Door` instantiates it again. Inline, the `Passage` built again receives `\(rooms[0])`’s `lamp`, but SafeDI can hand the builder for `Passage`’s `window: any Window` (`window` of `windowSendableBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(["Attic": 20, "Cellar": 26, "Porch": 32][rooms[0]]!):2: note: `\(rooms[0])` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.lampRoomsApp(rooms: rooms).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: MakerOfOlderLamp.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenHouseLeadsToThePlaceBesideTheLoopAndTheFillReadsNothing(maker: MakerOfOlderLamp, reversed: Bool) async throws {
		try await compareWithOneModule(Self.lampApp(maker: maker, windowIsOptional: false, paneReadsLamp: false), reversed: reversed)
	}

	/// Each round of these loops hands on a level that leads to the place, its own or one of an earlier round.
	@Test(arguments: TwoLoops.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenEachWayRoundHasALevelForIt(loops: TwoLoops, reversed: Bool) async throws {
		try await compareWithOneModule(loops.app, reversed: reversed)
	}

	/// `House` opens the place’s loop at `Yard`, and once more through `Porch`, of the smaller loop inside it.
	@Test(arguments: HoldsWindow.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenHouseOpensTheLoopAtTwoTypes(window: HoldsWindow, reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopOpenedAtTwoTypes(window: window), reversed: reversed)
	}

	/// `Passage` opens a `Closet` before or after the `Door` whose `Foyer` opens the loop again. Whichever comes first, the
	/// `Closet` beneath the `Foyer` takes the mark of the `Passage` that opens it.
	@Test(arguments: HoldsWindow.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheMarkOfItsOwnRound_whenLoopStandsBeneathItselfAndBesideItself(window: HoldsWindow, reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopBeneathAndBesideItself(window: window), reversed: reversed)
	}

	/// `Attic` builds a `Yard` and beside it the `Foyer` that the loop beneath the `Yard` builds again. Whichever `Attic` builds
	/// first, no later round can read the level of that `Foyer` where it takes the `Yard`, so `House` makes one that doesn’t.
	@Test(arguments: HoldsWindow.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheMarkOfItsOwnRound_whenWhatTheLoopBuildsAgainStandsBesideItToo(window: HoldsWindow, reversed: Bool) async throws {
		try await compareWithOneModule(Self.foyerBesideTheLoop(window: window), reversed: reversed)
	}

	/// `Passage` stands in `House` beside the loop too, where no `Shed` has made a lamp. Every later `Pane` reads its round’s.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsOwnRound_whenPassageStandsInAndBesideTheLoop(reversed: Bool) async throws {
		try await compareWithOneModule(Self.passageInAndBesideTheLoop, reversed: reversed)
	}

	/// `House` leads to the place through an `Attic`, which makes a lamp, and past it, where `Room` reads the one of the `House`’s
	/// caller, and `Pane` opens the `House` again in a `@Sendable` function. Whichever way `House` declares first, `Street` takes
	/// that lamp for a `@Sendable` function. Otherwise Swift 6.2 reports "cannot convert value of type
	/// 'LazilyInstantiated<Lamp?>' to expected argument type 'SendableLazilyInstantiated<Lamp?>'".
	@Test(arguments: [false, true], [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_handsPaneTheLampOfItsOwnWay_whenOneWayMakesItAndTheOtherReadsTheCallers(paneReadsLamp: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(Self.wayWithLampBesideWayWithout(paneReadsLamp: paneReadsLamp), reversed: reversed)
	}

	/// `Ring1` stands beneath the `Page` that fills `Board`’s place and beside it. On either way `RealMark` gets the title of the
	/// `Ring2` around it, whether it needs the title or not.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheMarkTheTitleOfItsRound_whenItsTypeStandsBeneathTheFillAndBesideIt(titleIsRequired: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(Self.ringApp(titleIsRequired: titleIsRequired), reversed: reversed)
	}

	/// Which plain levels lead to a place past every type that makes a title is looked up for each title and kind of place that
	/// the level in hand lacks. Each look-up reads each case of the library’s levels at most once for the kind, and once more
	/// for all kinds, so twice the further kinds, or types on the way, add twice as much to what each further title adds.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsPlainLevelsOfOneKindForEachTitle_whenTheLevelInHandTakesFewerValuesThanTheLoopMakes() async throws {
		var stepsAddedByTitles = [[Int]]()
		for (typeCount, kindCount) in [(4, 4), (4, 8), (4, 16), (8, 4), (16, 4)] {
			var steps = [Int]()
			for titleCount in [2, 4, 8] {
				try await steps.append(stepsOfReadsFromAbove(in: Self.ringApp(typeCount: typeCount, kindCount: kindCount, titleCount: titleCount)))
			}
			stepsAddedByTitles.append(zip(steps.dropFirst(), steps).map(-))
		}
		#expect(stepsAddedByTitles == [[98, 196], [170, 340], [314, 628], [138, 276], [218, 436]])
	}

	/// `Nook`, `Attic` and `Hall` lead back to one another through `Sendable` builders, and each may hold a leaf of its own.
	/// Beneath `Hall` stands the place of `Deep`, whose `Motor` receives nothing, so no round misses a leaf there.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenTheTypesOfTheLoopMakeLeavesThatTheFillDoesNotRead(reversed: Bool) async throws {
		try await compareWithOneModule(Self.leavesBesideThePlace, reversed: reversed)
	}

	/// `Passage` reads the level that `Attic`’s `@Sendable` function made, which can’t take the `sign` of `Room`. No type of the
	/// library receives a `sign`, so the library isn’t refused for a value that `Pane` doesn’t read either.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenNoTypeOfTheLibraryReceivesTheValueThatTheLevelInHandLacks(reversed: Bool) async throws {
		try await compareWithOneModule(Self.valueNobodyReceives, reversed: reversed)
	}

	/// `Yard` reads the level that a `@Sendable` function made, which can’t take the title of the `Room` around it, and `Sign`
	/// receives a title. The library’s signature says that a `Pane` reading the title gets none, so only such an app is refused.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenOnlyAnotherTypeReceivesTheValueThatTheLevelInHandLacks(reversed: Bool) async throws {
		try await compareWithOneModule(Self.titleBesideThePlace(paneReadsTitle: false), reversed: reversed)
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenTheFillReadsTheValueThatTheLevelInHandLacks(reversed: Bool) async {
		let modules = Self.titleBesideThePlace(paneReadsTitle: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			[("Attic", "Room"), reversed ? ("Room", "Attic") : ("Room", "Room")].map { outer, inner in
				"""
				\(fixtures["App"]!["App.swift"]):5:2: error: `Pane` receives `title: Title?`, which `Room` declares between where `\(outer)` instantiates `yardBuilder: Instantiator<Yard>` and where `\(inner)` instantiates it again. Inline, the `Yard` built again receives `Room`’s `title`, but SafeDI can hand the builder for `Yard`’s `window: any Window` (`window` of `windowSendableBuilder`) the `title` of an earlier level of that cycle. Declare `@Received(onlyIfAvailable: true) let title: Title?` on `Yard`, so each `Yard` receives the `title` of its own level and hands it on, or move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 21 : 23):2: note: `Room` declares `title: Title` here.
				"""
			}.joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Yard` makes a lamp, and `Door`’s `@Sendable` function can’t take it. On every way through `Door` a nearer lamp stands above
	/// `Hall`, so no `Passage` reads `Yard`’s there.
	@Test(arguments: LampInsideDoor.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenACalledLibraryMakesTheValueThatItsSendableFunctionLacks(lamp: LampInsideDoor, reversed: Bool) async throws {
		try await compareWithOneModule(Self.lampInsideDoor(typesOnTheWay: lamp.typesOnTheWay), reversed: reversed)
	}

	/// Whether a type of `Door` hides `Yard`’s lamp is asked of the cases of `Door`’s levels, each once. So twice the types that
	/// lead to its `Hall` add twice as much.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachTypeOfTheCalledLibraryOnce_whenItMakesTheValueThatItsSendableFunctionLacks() async throws {
		var steps = [Int]()
		for typeCount in [8, 16, 32, 64] {
			let typesOnTheWay = [("Porch", ["@Instantiated public let step: Step1", LampInsideDoor.lamp])] + (1...typeCount).map { number in
				("Step\(number)", [number == typeCount ? LampInsideDoor.hall : "@Instantiated public let step: Step\(number + 1)"])
			}
			try await steps.append(stepsOfReadsFromAbove(in: Self.lampInsideDoor(typesOnTheWay: typesOnTheWay)))
		}
		let stepsAdded = zip(steps.dropFirst(), steps).map(-)
		#expect(stepsAdded == [32, 64, 128])
	}

	/// `Door` calls `Keep`, whose `Nave` holds the place behind a builder of its own, so a level of `Keep` leads there through
	/// another. `Gate` makes a lamp above that call, which `Door` can’t hand to `Passage`.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueMadeAboveCall_whenACalledLibrarysPlaceStandsBehindABuilderOfItsOwn(reversed: Bool) async {
		let modules = Self.lampAboveCallOfKeep.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Houses", diagnostics: { fixtures in
			"""
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 15 : 13):2: error: `Passage` receives `lamp: Lamp`, which `Gate` builds above `Door`’s call of `Keep`, but `Door` passes the builder for `Nave`’s `hall: any Hall` (`hall` of `hallSendableBuilder`) on from its own caller, which cannot hand it that value. Instantiate `lamp` outside `Door` and declare `@Received let lamp: Lamp` on `Door`, so the builder’s caller reads its own, or move `Passage` and the types it instantiates to module `Doors` or a module that `Doors` lists among its SafeDI dependencies, so `Door` fills the builder itself.
			\(fixtures["Doors"]!["Doors.swift"]):\(reversed ? 6 : 5):2: note: `Gate` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Gate` makes no lamp, so on the way through it `Pane` would read the lamp of `Yard`, which no `@Sendable` function takes.
	/// The lamp of `Porch` reaches the window on the other way, so the error names `Yard`’s alone.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenACalledLibraryMakesTheValueThatItsSendableFunctionLacksOnOneWayOnly(reversed: Bool) async {
		let modules = Self.lampInsideDoor(typesOnTheWay: [("Porch", [LampInsideDoor.hall, LampInsideDoor.lamp]), ("Gate", [LampInsideDoor.hall])]).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `Yard` declares outside the `@Sendable` function that builds `hall: any Hall`, and SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowSendableBuilder`) only what that function binds. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 6 : 7):2: note: `Yard` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Garden` stands in the place of `Room`, so `Street` makes no level of `Garden` that could hand the lamp of `Wing` to the
	/// `Hall` in it. The `Hall` that `Street` builds itself, where no `Wing` stands, doesn’t make up for that.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueMadeAboveCall_whenAnotherWayToThePlacePassesALevelThatTheCallNeverMakes(reversed: Bool) async {
		let modules = Self.hallInAndBesideTheRoom.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `Print` receives `lamp: Lamp`, which `Wing` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `view: any View` (`view` of `viewBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `Garden` and the types it instantiates to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 11 : 10):2: note: `Wing` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Both `Porch` and `Gate` hold the `Nook` that leads to the window. `Porch` makes the lamp nearest to it, and `Gate` makes
	/// none, so what one way tells of the lamp doesn’t hold for the other.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenOnlyOneOfTwoWaysToATypeMakesTheValueThatTheSendableFunctionLacks(reversed: Bool) async {
		let modules = Self.nookOfPorchAndGate(gateMakesLamp: false).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `Yard` declares outside the `@Sendable` function that builds `hall: any Hall`, and SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowSendableBuilder`) only what that function binds. Instantiate `lamp` outside `Yard` and declare `@Received let lamp: Lamp` on `Yard`, so the builder’s caller reads its own, or move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 13 : 12):2: note: `Yard` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Gate` makes a lamp too, so every `Pane` gets the one nearest to it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsWay_whenBothWaysToATypeMakeTheValueThatTheSendableFunctionLacks(reversed: Bool) async throws {
		try await compareWithOneModule(Self.nookOfPorchAndGate(gateMakesLamp: true), reversed: reversed)
	}

	/// `Porch` makes a `Bulb` under the label of `Yard`’s lamp. The nearer declaration hides the lamp whatever its type, and a type
	/// beneath that receives the lamp is refused for that. So a look at labels alone finds what `Door`’s function lacks.
	@Test(arguments: [false, true])
	mutating func generate_throwsHiddenLabel_whenACalledLibraryDeclaresTheLabelOfTheValueWithAnotherType(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: @Received property `lamp: Lamp?` is hidden in chain: Root -> House -> SendableInstantiator<Yard> -> Door -> SendableInstantiator<Porch> -> any Hall -> Pane. `Porch` declares `lamp: Bulb` with the same label, so the types below `Porch` receive `lamp: Bulb` instead. Give `lamp: Bulb` on `Porch` a different label to fix.
			\(fixtures["Doors"]!["Doors.swift"]):\(reversed ? 15 : 16):2: note: `lamp: Bulb` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.bulbInsideDoor.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Each `Hall` makes a lamp for the `Passage` that it holds, and what fills `Porch`’s place leads to a `Passage` that opens the
	/// next `Hall`. Every way to the window hands on a level of its own, whatever the order in which `House` and `Passage` declare
	/// what they hold.
	@Test(arguments: LampOfEachHall.orders(of: 3), LampOfEachHall.orders(of: 3))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsOwnRound_whenHallsLampReachesTheWindowOnlyRoundTheLoop(orderOfHouse: [Int], orderOfPassage: [Int]) async throws {
		try await compareWithOneModule(LampOfEachHall(orderOfHouse: orderOfHouse, orderOfPassage: orderOfPassage).app, reversed: false)
	}

	/// The same loop with a `Pane` that receives nothing, so every `Passage` can have its window. `House` tells what fills
	/// `Porch`’s place nothing of the `Hall` that a `Passage` opens there, so the `Passage` tells it from what it knows itself.
	@Test(arguments: LampOfEachHall.orders(of: 3), LampOfEachHall.orders(of: 3))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenPassageOpensHallThatHouseTellsPorchNothingOf(orderOfHouse: [Int], orderOfPassage: [Int]) async throws {
		try await compareWithOneModule(LampOfEachHall(orderOfHouse: orderOfHouse, orderOfPassage: orderOfPassage, paneReadsLamp: false).app, reversed: false)
	}

	/// Here only `House` opens a `Porch`, so its place is filled once and the loop beneath it goes round without the library.
	@Test(arguments: LampOfEachHall.orders(of: 3), LampOfEachHall.orders(of: 2))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenOnlyHouseOpensThePorchThatItTellsNothingOfHall(orderOfHouse: [Int], orderOfPassage: [Int]) async throws {
		try await compareWithOneModule(LampOfEachHall(orderOfHouse: orderOfHouse, orderOfPassage: orderOfPassage, passageOpensPorch: false, paneReadsLamp: false).app, reversed: false)
	}

	/// Loops in which some way round hands a type the level that holds the lamp of its own round, and another place of the loop is
	/// handed none by its caller. A level that the type made from its own would leave the lamp out, so that each later `Pane`
	/// would silently hold the lamp of a round before.
	@Test(arguments: LampHandedOn.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsOwnRound_whenOnlySomeWaysRoundHandALevelThatHoldsIt(loop: LampHandedOn, reversed: Bool) async throws {
		try await compareWithOneModule(loop.app, reversed: reversed)
	}

	/// `Cabin` is opened by `Deck`, and again inside what fills the place of `Bridge`, where `Helm` makes a mark before it. The
	/// app’s `Radio` reads the mark only if available: the second one gets `Helm`’s, and the first gets `House`’s or none.
	/// `Helm` has to declare the mark first: nothing in its own module reads it, so its code builds the two in the order declared.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachWayItsMark_whenOnlyTheWayThroughAFillMakesOneAndTheAppsFillReadsIt(houseMakesMark: Bool) async throws {
		try await compareWithOneModule(Self.markOfOneWay(houseMakesMark: houseMakesMark), reversed: false)
	}

	/// `House` builds a `Room` itself and through a builder. The loop that comes back to `Attic` makes the lamp anew in both, and
	/// `Attic` has no level of its own for it, which only the way through the `Room` that `House` holds can tell the place of.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenHouseHoldsATypeOfTheLoopItselfAndThroughABuilder(reversed: Bool) async {
		let modules = Self.roomHeldTwice.modules(reversed: reversed)
		let waysAround = [
			(outer: "House", property: "room: Room", inner: "Attic", builtAgain: "Room"),
			(outer: "House", property: "roomBuilder: Instantiator<Room>", inner: "Attic", builtAgain: "Room"),
			(outer: "Room", property: "attic: Attic", inner: "Passage", builtAgain: "Attic"),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			waysAround.filter { !reversed || $0.property != "roomBuilder: Instantiator<Room>" }.map { wayAround in
				"""
				\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `Door` declares between where `\(wayAround.outer)` instantiates `\(wayAround.property)` and where `\(wayAround.inner)` instantiates it again. Inline, the `\(wayAround.builtAgain)` built again receives `Door`’s `lamp`, but SafeDI can hand the builder for `Room`’s `window: any Window` (`window` of `windowBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
				\(fixtures["Doors"]!["Doors.swift"]):\(reversed ? 10 : 11):2: note: `Door` declares `lamp: Lamp` here.
				"""
			}.joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `House` leads to the loop of `Shed` and `Nook` twice, once through the loop of `Door`. `Nook` is handed the level of the
	/// `Shed` around it, since a level that it made itself would leave out the lamp of the `Shed` that it builds.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsOwnRound_whenALevelMadeOnTheWayRoundWouldLeaveItOut(reversed: Bool) async throws {
		try await compareWithOneModule(Self.lampInTheInnerLoop, reversed: reversed)
	}

	/// `Yard` makes a lamp and then the builder that calls `Door` again, so each later `Pane` reads the lamp of the `Yard` that
	/// opened its round. A `Yard` that declares the builder first has no lamp yet to hand over, and the app is refused.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsOwnRound_whenYardMakesTheLampBeforeTheBuilderThatCallsTheDoorAgain() async throws {
		try await compareWithOneModule(Self.lampBeforeTheCall, reversed: false)
	}

	/// `Room` opens one library through a plain builder and one through a `Sendable` one, and what fills either place opens
	/// `Room` again. SafeDI once gave `Porch`’s place in a later round the level of the thread-safe way, which has no such place:
	/// a place built only if available was silently `nil`, and an app with a required one was refused.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPorchsWindowInEveryRound_whenPlainAndSendableBuildersBothLeadBackToRoom(windowIsOnlyIfAvailable: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(Self.roomOfTwoDoors(windowIsOnlyIfAvailable: windowIsOnlyIfAvailable), reversed: reversed)
	}

	/// A round of these rings opens in a `@Sendable` function that the title of the round before stays outside of, beside a way
	/// back through the fill `Page`, on which another type is the last. Each round’s title has to be told apart on either way.
	@Test(arguments: RingApp.leavingTitleOutside, [false, true])
	mutating func generate_throwsValueOutsideSendableFunction_whenTheRingComesBackThroughAFillToo(app: (ring: RingApp, refusal: RingApp.Refusal), reversed: Bool) async {
		let modules = app.ring.app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(app.refusal.readerAndLine.line):2: error: `\(app.refusal.readerAndLine.name)` receives \(app.refusal.error)
			\(fixtures["Home"]!["Home.swift"]):\(app.refusal.makerAndLine.line + (reversed ? 1 : 0)):2: note: `\(app.refusal.makerAndLine.name)` declares `title: Title` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The way through the fill enters the ring a second time and builds each of its types again, `Ring1` beneath `Ring1` among
	/// them. The later one runs the function of the first, which takes the title.
	@Test(arguments: RingApp.handingEveryRoundItsTitle, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsTitle_whenTheWayThroughAFillEntersTheRingTwice(ring: RingApp, reversed: Bool) async throws {
		try await compareWithOneModule(ring.app, reversed: reversed)
	}

	/// `Shelf` makes a title before it builds `Drawer`, and `Drawer` declares its own after the builder that calls `Board` again.
	/// That call hands `Drawer`’s title on, so `Drawer` makes it first.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheTitleOfTheCallingType_whenItDeclaresTheTitleAfterTheCall(shelfCallsToo: Bool, reversed: Bool) async throws {
		let call = shelfCallsToo ? ["@Instantiated public let boardBuilder: Instantiator<Board>"] : []
		let app = Self.titleMadeTwice(
			shelf: ["@Instantiated public let title: Title"] + call + ["@Instantiated public let drawer: Drawer"],
			drawer: ["@Instantiated public let boardBuilder: Instantiator<Board>", "@Instantiated public let title: Title"],
		)
		try await compareWithOneModule(app, reversed: reversed)
	}

	/// The other way about: `Shelf`’s title comes after `Drawer`, and `Drawer` makes its own before the call, which hands it on.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheTitleOfTheCallingType_whenTheTypeAboveMakesItsOwnTooLate() async throws {
		let app = Self.titleMadeTwice(
			shelf: ["@Instantiated public let drawer: Drawer", "@Instantiated public let title: Title"],
			drawer: ["@Instantiated public let title: Title", "@Instantiated public let boardBuilder: Instantiator<Board>"],
		)
		try await compareWithOneModule(app, reversed: false)
	}

	/// `Attic` stands on no way to the place that leads around the loop once, but the fill comes back to it with the level of an
	/// earlier round, and each step from there to `Porch` has a level of its own to hand that on with.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenATypeBesideTheWayToThePlaceHandsBackAnEarlierRound(reversed: Bool) async {
		let modules = Self.atticBesideTheWay.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			[("porchBuilder: Instantiator<Porch>", "Yard", "Porch"), ("yard: Yard", "Attic", "Yard")].map { property, reenteringType, type in
				"""
				\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `Door` declares between where `House` instantiates `\(property)` and where `\(reenteringType)` instantiates it again. Inline, the `\(type)` built again receives `Door`’s `lamp`, but SafeDI can hand the builder for `Porch`’s `window: any Window` (`window` of `windowBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
				\(fixtures["Doors"]!["Doors.swift"]):\(reversed ? 11 : 10):2: note: `Door` declares `lamp: Lamp` here.
				"""
			}.joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Room`’s builder of `Gate` leads round to `Room`’s own window again, so no function that it calls can be handed that builder:
	/// the window would get the builder of the round before, and `nil` where `Shed` was the way in.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenTheFillReadsTheBuilderThatLeadsRoundToIt(reversed: Bool) async {
		let modules = Self.gateLeadsRoundToItsReader.modules(reversed: reversed)
		let place = "`Room` declares between the builder for `Shed`’s `post: any Post` (`post` of `postBuilder`) and the call by which `Room` instantiates"
		let (calls, pass) = reversed
			? ("\(place) `Gate` (`gateBuilder`), which instantiates `Shed` again and \(place) `Shed` again (`shed`)", "those calls pass")
			: ("\(place) `Gate` (`gateBuilder`), which instantiates `Shed` again", "that call passes")
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `gateBuilder: Instantiator<Gate>?`, which \(calls), but \(pass) the builder on as module `Houses` fills it, which cannot hand it `Room`’s values. Declare `@Received(onlyIfAvailable: true) let gateBuilder: Instantiator<Gate>?` on `Shed`, so SafeDI hands it to the builder, or move the type that fulfills `Post`, and the types it instantiates, to module `Porches` or a module that `Porches` lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 7 : 6):2: note: `Room` declares `gateBuilder: Instantiator<Gate>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `House` opens `Yard` beside the `Passage` that makes a lamp for it. `Loft`’s door leads to a `Passage` whose level no round
	/// opened, so the window of the `Loft` behind it would be `nil`. Following either error’s advice brings the lamp there.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenNoRoundOpenedTheLevelThatLeadsBackToThePlace(reversed: Bool) async {
		let modules = Self.houseOpensYardBesidePassage.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			["House", "Passage"].map { type in
				"""
				\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `Passage` declares between where `\(type)` instantiates `yard: Yard` and where `Passage` instantiates it again. Inline, the `Yard` built again receives `Passage`’s `lamp`, but SafeDI can hand the builder for `Loft`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
				\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 11):2: note: `Passage` declares `lamp: Lamp` here.
				"""
			}.joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Closet` hands `Shelf`’s place the title of its own round where it makes `Shelf`’s level, so it arrives also on the way
	/// through `Page`, where a `@Sendable` function stands between the title and the place.
	@Test(arguments: TitleRead.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsTitle_whenTheLevelAboveThePlaceTakesIt(titleRead: TitleRead, reversed: Bool) async throws {
		try await compareWithOneModule(Self.closetHandsTitle(titleRead), reversed: reversed)
	}

	/// `Passage` hands its lamp on where it calls `Door`, whose `@Sendable` function builds `Foyer`. The level that the call makes
	/// holds the lamp, so the window behind the passage gets it, and the window of the first round has none above it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheLampOfThePassage_whenItsCallTakesItPastASendableFunction(reversed: Bool) async throws {
		try await compareWithOneModule(Self.passageCallsDoorWithLamp, reversed: reversed)
	}

	/// `Room` opens the loop of `Hall` and `Nook` through a plain builder and a `Sendable` one, and each of the two builds the other,
	/// so the loop’s types stand in a plain and in a `@Sendable` function with the same declarations. The levels of the two are
	/// told apart: taken for one, `Pane` would silently get no lamp in the plain one.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenTypeWithSameDeclarationsStandsInPlainAndSendableFunction(reversed: Bool) async {
		let modules = Self.loopInPlainAndSendableFunctions(nookReceivesLamp: false).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):5:2: error: `Pane` receives `lamp: Lamp?`, which `Hall` declares between where `Hall` instantiates `nookBuilder: Instantiator<Nook>` and where `Hall` instantiates it again. Inline, the `Nook` built again receives `Hall`’s `lamp`, but SafeDI can hand the builder for `Nook`’s `window: (any Window)?` (`window` of `windowOptionalSendableBuilder`) the `lamp` of an earlier level of that cycle. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Nook`, so each `Nook` receives the `lamp` of its own level and hands it on, or move `Pane` to module `Rooms` or a module that `Rooms` lists among its SafeDI dependencies.
			\(fixtures["Rooms"]!["Rooms.swift"]):17:2: note: `Hall` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same loop with the declaration on `Nook` that the error above asks for.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsOwnRound_whenTypeWithSameDeclarationsStandsInPlainAndSendableFunction(reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopInPlainAndSendableFunctions(nookReceivesLamp: true), reversed: reversed)
	}

	/// The `Side` of a `Room` makes a badge and builds the `Room` again, whose `HomeDoor` reads it and builds the `Room` once more. So
	/// one way passes the `Room` more than once, and `Pane` reads the badge that its `HomeDoor` holds in each round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheBadgeOfItsHomeDoor_whenTheWayToItPassesTheRoomTwice(reversed: Bool) async throws {
		try await compareWithOneModule(Self.roomPassedTwice, reversed: reversed)
	}

	/// `Street`’s `Curtain` fills the place of `House` and that of `Cellar`, and opens the `House` again. So `Street` has `Curtain`’s own
	/// place twice, and what the ways to one of the two carry holds for both.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsOwnRound_whenOneTypeFillsThePlacesOfTwoLibraryTypesOfTheLoop(reversed: Bool) async throws {
		try await compareWithOneModule(Self.curtainOfHouseAndCellar, reversed: reversed)
	}

	// MARK: Apps

	private static var curtainOfHouseAndCellar: LibraryOwnTreeApp {
		let text = """
		// module: Plans package: Port
		public protocol Den: Sendable {}
		public protocol Home: Sendable {}
		public protocol Shade: Sendable {}
		\(type("Lamp", "", []))
		// module: Dens package: Port
		import Plans
		\(type("Cellar", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Den).self]", conformance: "Den", ["@Instantiated(fulfilledByType: \"House\") public let homeBuilder: ErasedInstantiator<(), any Home>", "@Instantiated(fulfilledByType: \"Curtain\") public let shadeBuilder: ErasedInstantiator<(), any Shade>"]))
		// module: Homes package: Port
		import Plans
		\(type("House", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Home).self]", conformance: "Home", ["@Instantiated(fulfilledByType: \"Cellar\") public let denBuilder: ErasedInstantiator<(), any Den>", "@Instantiated public let shade: any Shade", "@Instantiated public let lamp: Lamp"]))
		// module: Streets package: Port
		import Plans
		import Dens
		import Homes
		public protocol Window: Sendable {}
		\(type("Curtain", "fulfillingAdditionalTypes: [(any Shade).self]", conformance: "Shade", ["@Instantiated public let window: any Window", "@Instantiated(fulfilledByType: \"House\") public let homeBuilder: ErasedInstantiator<(), any Home>"]))
		\(type("Street", "generateDependencyTree: true", ["@Instantiated public let house: House"]))
		// module: App package: Port
		import Plans
		import Dens
		import Homes
		import Streets
		\(type("Pane", "fulfillingAdditionalTypes: [(any Window).self]", conformance: "Window", ["@Received public let lamp: Lamp"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let street: Street"]))
		"""
		return LibraryOwnTreeApp(name: "one curtain for the house and its cellar", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}

	enum MakerOfOlderLamp: String, CaseIterable, CustomTestStringConvertible {
		case root
		case house

		var testDescription: String {
			rawValue
		}
	}

	private static func lampApp(maker: MakerOfOlderLamp, windowIsOptional: Bool, paneReadsLamp: Bool) -> LibraryOwnTreeApp {
		let lamp = "@Instantiated public let lamp: Lamp"
		let text = """
		// module: Doors package: Port
		public protocol Hall: Sendable {}
		public protocol Window: Sendable {}
		\(type("Lamp", "", []))
		\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall", lamp]))
		// module: Houses package: Port
		import Doors
		\(type("Yard", "", ["@Instantiated public let door: Instantiator<Door>", "@Instantiated public let shed: Shed"]))
		\(type("Shed", "", [windowIsOptional ? "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?" : "@Instantiated public let window: any Window"]))
		\(type("Passage", "fulfillingAdditionalTypes: [(any Hall).self]", conformance: "Hall", ["@Instantiated public let yard: Yard"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let shed: Shed", "@Instantiated public let yard: Yard"] + (maker == .house ? [lamp] : [])))
		// module: App package: Port
		import Doors
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [(any Window).self]", conformance: "Window", paneReadsLamp ? ["@Received public let lamp: Lamp"] : []))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"] + (maker == .root ? [lamp] : [])))
		"""
		return LibraryOwnTreeApp(name: "place-beside-loop-\(maker.rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func lampRoomsApp(rooms: [String]) -> LibraryOwnTreeApp {
		let text = """
		// module: Doors package: Port
		public protocol Hall: Sendable {}
		\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
		// module: Houses package: Port
		import Doors
		public protocol Window: Sendable {}
		\(type("Lamp", "", []))
		\(type("Passage", "fulfillingAdditionalTypes: [(any Hall).self]", conformance: "Hall", ["@Instantiated public let window: any Window"] + rooms.map { "@Instantiated public let \($0.lowercased()): \($0)" }))
		\(rooms.sorted().map { type($0, "", ["@Instantiated public let doorBuilder: SendableInstantiator<Door>", "@Instantiated public let lamp: Lamp"]) }.joined(separator: "\n"))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let door: Door"]))
		// module: App package: Port
		import Doors
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [(any Window).self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
		"""
		return LibraryOwnTreeApp(name: "lamp-rooms", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	enum HoldsWindow: String, CaseIterable, CustomTestStringConvertible {
		case required = "@Instantiated public let window: any Window"
		case lazy = "@Instantiated(fulfilledByType: \"Pane\") public let window: LazilyInstantiated<any Window>"
		case onlyIfAvailable = "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"

		var testDescription: String {
			String(describing: self)
		}
	}

	private static func loopOpenedAtTwoTypes(window: HoldsWindow) -> LibraryOwnTreeApp {
		let text = """
		// module: Doors package: Port
		public protocol Hall: AnyObject, Sendable {}
		\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
		// module: Houses package: Port
		import Doors
		public protocol Window: AnyObject, Sendable {}
		\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let attic: Attic"]))
		\(type("Attic", "", ["@Instantiated public let porchBuilder: Instantiator<Porch>", "@Instantiated public let yard: Yard"]))
		\(type("Porch", "", ["@Instantiated public let attic: Attic"]))
		\(type("Yard", "", [window.rawValue, "@Instantiated public let doorBuilder: Instantiator<Door>"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let yard: Yard", "@Instantiated public let porch: Porch"]))
		// module: App package: Port
		import Doors
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", []))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
		"""
		return LibraryOwnTreeApp(name: "loop-opened-at-two-types-\(window)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func loopBeneathAndBesideItself(window: HoldsWindow) -> LibraryOwnTreeApp {
		let text = """
		// module: Doors package: Port
		public protocol Hall: AnyObject, Sendable {}
		\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
		// module: Houses package: Port
		import Doors
		public protocol Window: AnyObject, Sendable {}
		\(type("Mark", "", []))
		\(type("Shelf", "", [window.rawValue, "@Received public let mark: Mark", "@Instantiated public let passageBuilder: SendableInstantiator<Passage>"]))
		\(type("Closet", "", ["@Instantiated public let shelf: Shelf"]))
		\(type("Passage", "", ["@Instantiated public let mark: Mark", "@Instantiated public let closetBuilder: SendableInstantiator<Closet>", "@Instantiated public let doorBuilder: Instantiator<Door>"]))
		\(type("Foyer", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let wayBackBuilder: SendableInstantiator<Passage>"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let entrance: Passage"]))
		// module: App package: Port
		import Doors
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let mark: Mark?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
		"""
		return LibraryOwnTreeApp(name: "loop-beneath-and-beside-itself-\(window)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func foyerBesideTheLoop(window: HoldsWindow) -> LibraryOwnTreeApp {
		let text = """
		// module: Doors package: Port
		public protocol Hall: AnyObject, Sendable {}
		\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
		// module: Houses package: Port
		import Doors
		public protocol Window: AnyObject, Sendable {}
		\(type("Mark", "", []))
		\(type("Passage", "", ["@Instantiated public let mark: Mark", window.rawValue, "@Instantiated public let doorBuilder: Instantiator<Door>"]))
		\(type("Yard", "", ["@Instantiated public let passage: Passage"]))
		\(type("Foyer", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let yard: Yard"]))
		\(type("Attic", "", ["@Instantiated public let yard: Yard", "@Instantiated public let foyer: Foyer"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let attic: Attic"]))
		// module: App package: Port
		import Doors
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let mark: Mark?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
		"""
		return LibraryOwnTreeApp(name: "foyer-beside-loop-\(window)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func wayWithLampBesideWayWithout(paneReadsLamp: Bool) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: "way-with-lamp-beside-way-without-\(paneReadsLamp ? "read" : "unread")", text: """
		// module: Houses package: Port
		public protocol Window: AnyObject, Sendable {}
		\(type("Lamp", "", []))
		\(type("Room", "", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?", "@Instantiated public let window: any Window"]))
		\(type("Attic", "", ["@Instantiated public let lamp: Lamp", "@Instantiated public let roomBuilder: Instantiator<Room>"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let atticBuilder: Instantiator<Attic>", "@Instantiated public let roomBuilder: Instantiator<Room>"]))
		// module: Streets package: Port
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Instantiated public let houseBuilder: SendableInstantiator<House>"] + (paneReadsLamp ? ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"] : [])))
		\(type("Street", "generateDependencyTree: true", ["@Instantiated public let houseBuilder: Instantiator<House>"]))
		// module: App package: Port
		import Houses
		import Streets
		\(type("Root", "isRoot: true", ["@Instantiated public let lamp: Lamp", "@Instantiated public let streetBuilder: Instantiator<Street>"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static let passageInAndBesideTheLoop = LibraryOwnTreeApp(name: "passage-in-and-beside-the-loop", text: """
	// module: Doors package: Port
	public protocol Hall: AnyObject, Sendable {}
	\(type("Lamp", "", []))
	\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
	// module: Houses package: Port
	import Doors
	public protocol Window: AnyObject, Sendable {}
	\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let yard: Yard"]))
	\(type("Yard", "", ["@Instantiated public let shed: Shed", "@Instantiated public let window: any Window"]))
	\(type("Shed", "", ["@Instantiated public let lamp: Lamp", "@Instantiated public let doorBuilder: Instantiator<Door>"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let shed: Shed", "@Instantiated public let passage: Passage"]))
	// module: App package: Port
	import Doors
	import Houses
	\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
	\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static let valueNobodyReceives = LibraryOwnTreeApp(name: "value-nobody-receives", text: """
	// module: Doors package: Port
	public protocol Hall: AnyObject, Sendable {}
	\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
	// module: Houses package: Port
	import Doors
	public protocol Window: AnyObject, Sendable {}
	public protocol Sign: AnyObject, Sendable {}
	\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let room: Room", "@Instantiated public let attic: Attic", "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]))
	\(type("Room", "", ["@Instantiated public let doorBuilder: Instantiator<Door>", "@Instantiated(onlyIfAvailable: true) public let sign: (any Sign)?"]))
	\(type("Attic", "", ["@Instantiated public let doorBuilder: SendableInstantiator<Door>"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let passage: Passage"]))
	// module: App package: Port
	import Doors
	import Houses
	\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", []))
	\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static func markOfOneWay(houseMakesMark: Bool) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: "mark-of-one-way", text: """
		// module: Ships package: Port
		public protocol Wheel: AnyObject, Sendable {}
		public protocol Desk: AnyObject, Sendable {}
		\(type("Mark", "", []))
		\(type("Bridge", "generateDependencyTree: true", ["@Instantiated public let wheel: any Wheel"]))
		\(type("Cabin", "generateDependencyTree: true", ["@Instantiated public let desk: any Desk"]))
		\(type("Deck", "generateDependencyTree: true", ["@Instantiated public let bridge: Bridge", "@Instantiated public let cabin: Cabin"]))
		// module: Houses package: Port
		import Ships
		public protocol Radio: AnyObject, Sendable {}
		\(type("Helm", "fulfillingAdditionalTypes: [Wheel.self]", conformance: "Wheel", ["@Instantiated public let mark: Mark", "@Instantiated public let cabin: Cabin"]))
		\(type("Table", "fulfillingAdditionalTypes: [Desk.self]", conformance: "Desk", ["@Instantiated public let radio: any Radio"]))
		\(type("House", "generateDependencyTree: true", (houseMakesMark ? ["@Instantiated public let mark: Mark"] : []) + ["@Instantiated public let deck: Deck"]))
		// module: App package: Port
		import Houses
		import Ships
		\(type("ShipRadio", "fulfillingAdditionalTypes: [Radio.self]", conformance: "Radio", ["@Received(onlyIfAvailable: true) public let mark: Mark?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// The app of a `House` and a `Passage` that each declare what they hold in the order given.
	struct LampOfEachHall {
		let orderOfHouse: [Int]
		let orderOfPassage: [Int]
		var passageOpensPorch = true
		var paneReadsLamp = true

		/// Every order of `count` properties, by their positions.
		static func orders(of count: Int) -> [[Int]] {
			count == 0 ? [[]] : orders(of: count - 1).flatMap { order in
				(0..<count).map { position in
					var longer = order
					longer.insert(count - 1, at: position)
					return longer
				}
			}
		}

		var app: LibraryOwnTreeApp {
			let house = ["@Instantiated public let porch: Instantiator<Porch>", "@Instantiated public let hall: Hall", "@Instantiated public let lamp: Lamp"]
			let passage = ["@Instantiated public let hall: Instantiator<Hall>", "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"] + (passageOpensPorch ? ["@Instantiated public let porch: Instantiator<Porch>"] : [])
			return LibraryOwnTreeApp(name: "lamp-of-each-hall", text: """
			// module: Doors package: Port
			public protocol Post: AnyObject, Sendable {}
			\(type("Porch", "generateDependencyTree: true", ["@Instantiated public let post: any Post"]))
			// module: Houses package: Port
			import Doors
			public protocol Window: AnyObject, Sendable {}
			\(type("Lamp", "", []))
			\(type("Hall", "", ["@Instantiated public let lamp: Lamp", "@Instantiated public let passage: Passage"]))
			\(type("Passage", "", orderOfPassage.map { passage[$0] }))
			\(type("Pole", "fulfillingAdditionalTypes: [Post.self]", conformance: "Post", ["@Received public let lamp: Lamp", "@Instantiated public let passage: Passage"]))
			\(type("House", "generateDependencyTree: true", orderOfHouse.map { house[$0] }))
			// module: App package: Port
			import Doors
			import Houses
			\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", paneReadsLamp ? ["@Received public let lamp: Lamp"] : []))
			\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
			""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	/// What makes the lamp, and what opens the next round, in a loop of `Passage`, `Hall` and `Room` that a `Porch` leads back to.
	enum LampHandedOn: String, CaseIterable {
		case roomMakesLampAndHouseHoldsOne
		case onlyRoomMakesLamp
		case hallMakesLampAndPoleMakesOne

		var app: LibraryOwnTreeApp {
			let lamp = "@Instantiated public let lamp: Lamp"
			let opensHall = "@Instantiated public let hall: Instantiator<Hall>"
			let holdsHall = "@Instantiated public let hall: Hall"
			let declarations: (passagesHall: String, hall: [String], room: [String], pole: [String], house: [String]) = switch self {
			case .roomMakesLampAndHouseHoldsOne: (holdsHall, [], [lamp], [], [opensHall, lamp])
			case .onlyRoomMakesLamp: (holdsHall, [], [lamp], [], [holdsHall])
			case .hallMakesLampAndPoleMakesOne: (opensHall, [lamp], [], [lamp], [opensHall])
			}
			return LibraryOwnTreeApp(name: "lamp-handed-on-\(rawValue)", text: """
			// module: Doors package: Port
			public protocol Post: AnyObject, Sendable {}
			\(type("Porch", "generateDependencyTree: true", ["@Instantiated public let post: any Post"]))
			// module: Houses package: Port
			import Doors
			public protocol Window: AnyObject, Sendable {}
			\(type("Lamp", "", []))
			\(type("Passage", "", ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?", declarations.passagesHall, "@Instantiated public let porch: Instantiator<Porch>"]))
			\(type("Hall", "", declarations.hall + ["@Instantiated public let room: Instantiator<Room>"]))
			\(type("Room", "", declarations.room + ["@Instantiated public let passage: Instantiator<Passage>"]))
			\(type("Pole", "fulfillingAdditionalTypes: [Post.self]", conformance: "Post", declarations.pole + ["@Instantiated public let passage: Passage"]))
			\(type("House", "generateDependencyTree: true", declarations.house))
			// module: App package: Port
			import Doors
			import Houses
			\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received public let lamp: Lamp"]))
			\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
			""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	enum TitleRead: String, CaseIterable {
		case required = "@Received public let title: Title"
		case onlyIfAvailable = "@Received(onlyIfAvailable: true) public let title: Title?"
	}

	private static func closetHandsTitle(_ titleRead: TitleRead) -> LibraryOwnTreeApp {
		let text = """
		// module: Boards package: Port
		public protocol Row: AnyObject, Sendable {}
		\(type("Board", "generateDependencyTree: true", ["@Instantiated public let row: any Row"]))
		// module: Houses package: Port
		import Boards
		public protocol Window: AnyObject, Sendable {}
		\(type("Title", "", []))
		\(type("Shelf", "", ["@Instantiated public let window: any Window", "@Received public let title: Title", "@Instantiated public let passageBuilder: SendableInstantiator<Passage>"]))
		\(type("Closet", "", ["@Instantiated public let shelf: Shelf"]))
		\(type("Passage", "", ["@Instantiated public let title: Title", "@Instantiated public let closetBuilder: Instantiator<Closet>", "@Instantiated public let boardBuilder: SendableInstantiator<Board>"]))
		\(type("Page", "fulfillingAdditionalTypes: [Row.self]", conformance: "Row", ["@Instantiated public let back: Passage"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let passage: Passage"]))
		// module: App package: Port
		import Boards
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", [titleRead.rawValue]))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
		"""
		return LibraryOwnTreeApp(name: "closet-hands-title-\(titleRead)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static let passageCallsDoorWithLamp = LibraryOwnTreeApp(name: "passage-calls-door-with-lamp", text: """
	// module: Doors package: Port
	public protocol Hall: AnyObject, Sendable {}
	\(type("Porch", "", ["@Instantiated public let hall: any Hall"]))
	\(type("Gate", "", ["@Instantiated public let porchBuilder: Instantiator<Porch>"]))
	\(type("Door", "generateDependencyTree: true", ["@Instantiated public let gateBuilder: SendableInstantiator<Gate>"]))
	// module: Houses package: Port
	import Doors
	public protocol Window: AnyObject, Sendable {}
	\(type("Lamp", "", []))
	\(type("Passage", "", ["@Instantiated public let doorBuilder: Instantiator<Door>", "@Instantiated public let lamp: Lamp"]))
	\(type("Foyer", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let window: any Window", "@Instantiated public let passageBuilder: SendableInstantiator<Passage>"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let doorBuilder: Instantiator<Door>"]))
	// module: App package: Port
	import Doors
	import Houses
	\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
	\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	/// Where `Door`, a library type that `Yard` calls, makes the lamp nearest to its `Hall`.
	enum LampInsideDoor: CaseIterable {
		case besideHall
		case aboveHall
		case lazily
		case onBothWays

		/// The types that lead from `Door` to its `Hall`, by what each declares.
		var typesOnTheWay: [(name: String, declarations: [String])] {
			switch self {
			case .besideHall:
				[("Porch", [LampInsideDoor.hall, LampInsideDoor.lamp])]
			case .aboveHall:
				[("Porch", ["@Instantiated public let step: Step", LampInsideDoor.lamp]), ("Step", [LampInsideDoor.hall])]
			case .lazily:
				[("Porch", [LampInsideDoor.hall, "@Instantiated public let lamp: LazilyInstantiated<Lamp>"])]
			case .onBothWays:
				[("Porch", [LampInsideDoor.hall, LampInsideDoor.lamp]), ("Gate", [LampInsideDoor.hall, LampInsideDoor.lamp])]
			}
		}

		static let hall = "@Instantiated public let hall: any Hall"
		static let lamp = "@Instantiated public let lamp: Lamp"
	}

	private static func lampInsideDoor(typesOnTheWay: [(name: String, declarations: [String])]) -> LibraryOwnTreeApp {
		let builders = typesOnTheWay.map(\.name).filter { !$0.hasPrefix("Step") }.map { "@Instantiated public let \($0.lowercased())Builder: SendableInstantiator<\($0)>" }
		let text = """
		// module: Doors package: Port
		public protocol Hall: AnyObject, Sendable {}
		\(type("Lamp", "", []))
		\(typesOnTheWay.map { type($0.name, "", $0.declarations) }.joined(separator: "\n"))
		\(type("Door", "generateDependencyTree: true", builders))
		// module: Houses package: Port
		import Doors
		public protocol Window: AnyObject, Sendable {}
		\(type("Yard", "", ["@Instantiated public let door: Door", LampInsideDoor.lamp]))
		\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let yard: LazilyInstantiated<Yard>", "@Received public let lamp: Lamp", "@Instantiated public let window: any Window"]))
		\(type("House", "generateDependencyTree: true", [LampInsideDoor.lamp, "@Instantiated public let yardBuilder: Instantiator<Yard>"]))
		// module: App package: Port
		import Doors
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
		"""
		return LibraryOwnTreeApp(name: "lamp-inside-door-\(typesOnTheWay.map(\.name).joined(separator: "-"))", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static let lampAboveCallOfKeep = LibraryOwnTreeApp(name: "lamp-above-call-of-keep", text: """
	// module: Keeps package: Port
	public protocol Hall: AnyObject, Sendable {}
	\(type("Lamp", "", []))
	\(type("Nave", "", [LampInsideDoor.hall]))
	\(type("Keep", "generateDependencyTree: true", ["@Instantiated public let naveBuilder: SendableInstantiator<Nave>"]))
	// module: Doors package: Port
	import Keeps
	\(type("Gate", "", [LampInsideDoor.lamp, "@Instantiated public let keep: Keep"]))
	\(type("Porch", "", [LampInsideDoor.lamp, LampInsideDoor.hall]))
	\(type("Door", "generateDependencyTree: true", ["@Instantiated public let porchBuilder: SendableInstantiator<Porch>", "@Instantiated public let gateBuilder: SendableInstantiator<Gate>"]))
	// module: Houses package: Port
	import Doors
	import Keeps
	public protocol Window: AnyObject, Sendable {}
	\(type("Yard", "", [LampInsideDoor.lamp, "@Instantiated public let door: Door"]))
	\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Received public let lamp: Lamp", "@Instantiated public let yardBuilder: SendableInstantiator<Yard>", "@Instantiated public let window: any Window"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let yardBuilder: Instantiator<Yard>"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static func nookOfPorchAndGate(gateMakesLamp: Bool) -> LibraryOwnTreeApp {
		let nook = "@Instantiated public let nook: Nook"
		return LibraryOwnTreeApp(name: "nook-of-porch-and-gate-\(gateMakesLamp ? "two-lamps" : "one-lamp")", text: """
		// module: Doors package: Port
		public protocol Hall: AnyObject, Sendable {}
		\(type("Lamp", "", []))
		\(type("Nook", "", [LampInsideDoor.hall]))
		\(type("Porch", "", [LampInsideDoor.lamp, nook]))
		\(type("Gate", "", (gateMakesLamp ? [LampInsideDoor.lamp] : []) + [nook]))
		\(type("Door", "generateDependencyTree: true", ["@Instantiated public let gateBuilder: SendableInstantiator<Gate>", "@Instantiated public let porchBuilder: SendableInstantiator<Porch>"]))
		// module: Houses package: Port
		import Doors
		public protocol Window: AnyObject, Sendable {}
		\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let window: any Window", "@Instantiated public let yardBuilder: SendableInstantiator<Yard>"]))
		\(type("Yard", "generateDependencyTree: true", [LampInsideDoor.lamp, "@Instantiated public let door: Door"]))
		// module: App package: Port
		import Doors
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let yard: Yard"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static let hallInAndBesideTheRoom = LibraryOwnTreeApp(name: "hall-in-and-beside-the-room", text: """
	// module: Plans package: Port
	public protocol Bed: AnyObject, Sendable {}
	public protocol View: AnyObject, Sendable {}
	public protocol Picture: AnyObject, Sendable {}
	\(type("Lamp", "", []))
	// module: Houses package: Port
	import Plans
	\(type("House", "", ["@Instantiated(fulfilledByType: \"Room\") public let bedBuilder: SendableErasedInstantiator<(), any Bed>"]))
	\(type("Wing", "", [LampInsideDoor.lamp, "@Instantiated public let house: House"]))
	\(type("Manor", "generateDependencyTree: true", ["@Instantiated public let wing: Wing"]))
	// module: Rooms package: Port
	import Plans
	\(type("Room", "generateDependencyTree: true, fulfillingAdditionalTypes: [Bed.self]", conformance: "Bed", ["@Instantiated public let view: any View"]))
	// module: Halls package: Port
	import Plans
	\(type("Hall", "generateDependencyTree: true", ["@Instantiated public let picture: any Picture"]))
	// module: Streets package: Port
	import Halls
	import Houses
	import Plans
	import Rooms
	\(type("Street", "generateDependencyTree: true", ["@Instantiated public let manor: Manor", "@Instantiated public let hall: Hall"]))
	// module: App package: Port
	import Halls
	import Plans
	import Streets
	\(type("Print", "fulfillingAdditionalTypes: [Picture.self]", conformance: "Picture", ["@Received public let lamp: Lamp"]))
	\(type("Garden", "fulfillingAdditionalTypes: [View.self]", conformance: "View", ["@Instantiated public let hall: Hall"]))
	\(type("Root", "isRoot: true", [LampInsideDoor.lamp, "@Instantiated public let street: Street"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static let bulbInsideDoor = LibraryOwnTreeApp(name: "bulb-inside-door", text: """
	// module: Doors package: Port
	public protocol Hall: AnyObject, Sendable {}
	\(type("Lamp", "", []))
	\(type("Bulb", "", []))
	\(type("Porch", "", [LampInsideDoor.hall, "@Instantiated public let lamp: Bulb"]))
	\(type("Door", "generateDependencyTree: true", ["@Instantiated public let porchBuilder: SendableInstantiator<Porch>"]))
	// module: Houses package: Port
	import Doors
	public protocol Window: AnyObject, Sendable {}
	\(type("Cellar", "", ["@Received public let lamp: Lamp"]))
	\(type("Yard", "", ["@Instantiated public let cellar: Cellar", "@Instantiated public let door: Door", LampInsideDoor.lamp]))
	\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let yardBuilder: SendableInstantiator<Yard>", "@Instantiated public let window: any Window"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let yardBuilder: SendableInstantiator<Yard>"]))
	// module: App package: Port
	import Doors
	import Houses
	\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
	\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static func titleBesideThePlace(paneReadsTitle: Bool) -> LibraryOwnTreeApp {
		let text = """
		// module: Houses package: Port
		public protocol Window: AnyObject, Sendable {}
		\(type("Title", "", []))
		\(type("Sign", "", ["@Received public let title: Title"]))
		\(type("Yard", "", ["@Instantiated public let window: any Window", "@Instantiated public let room: SendableLazilyInstantiated<Room>"]))
		\(type("Room", "", ["@Instantiated public let yardBuilder: Instantiator<Yard>", "@Instantiated public let attic: SendableLazilyInstantiated<Attic>", "@Instantiated public let title: Title"]))
		\(type("Attic", "", ["@Instantiated public let yardBuilder: Instantiator<Yard>", "@Instantiated public let sign: LazilyInstantiated<Sign>"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let roomBuilder: Instantiator<Room>"]))
		// module: App package: Port
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", paneReadsTitle ? ["@Received(onlyIfAvailable: true) public let title: Title?"] : []))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
		"""
		return LibraryOwnTreeApp(name: "title-beside-the-place-\(paneReadsTitle)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func loopInPlainAndSendableFunctions(nookReceivesLamp: Bool) -> LibraryOwnTreeApp {
		let text = """
		// module: Rooms package: Port
		public protocol Window: AnyObject, Sendable {}
		\(type("Lamp", "", []))
		\(type("Room", "generateDependencyTree: true", ["@Instantiated public let sendableNookBuilder: SendableInstantiator<Nook>", "@Instantiated public let hallBuilder: Instantiator<Hall>"]))
		\(type("Hall", "", ["@Instantiated public let nookBuilder: Instantiator<Nook>", "@Instantiated public let lamp: Lamp", "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]))
		\(type("Nook", "", (nookReceivesLamp ? ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"] : []) + ["@Instantiated public let sendableHallBuilder: SendableInstantiator<Hall>", "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]))
		// module: App package: Port
		import Rooms
		\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let room: Room"]))
		"""
		return LibraryOwnTreeApp(name: "loop-in-plain-and-sendable-functions-\(nookReceivesLamp)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static let roomPassedTwice = LibraryOwnTreeApp(name: "room-passed-twice", text: """
	// module: Porches package: Port
	public protocol Door: AnyObject, Sendable {}
	\(type("Porch", "generateDependencyTree: true", ["@Instantiated public let door: any Door"]))
	// module: Houses package: Port
	import Porches
	public protocol Window: AnyObject, Sendable {}
	\(type("Badge", "", []))
	\(type("Room", "", ["@Instantiated public let porchBuilder: Instantiator<Porch>", "@Instantiated public let sideBuilder: Instantiator<Side>"]))
	\(type("HomeDoor", "fulfillingAdditionalTypes: [Door.self]", conformance: "Door", ["@Instantiated public let window: any Window", "@Received public let badge: Badge", "@Instantiated public let roomBuilder: Instantiator<Room>"]))
	\(type("Side", "", ["@Instantiated public let badge: Badge", "@Instantiated public let roomBuilder: Instantiator<Room>"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let badge: Badge", "@Instantiated public let room: Room"]))
	// module: App package: Port
	import Porches
	import Houses
	\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received public let badge: Badge"]))
	\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static let leavesBesideThePlace = LibraryOwnTreeApp(name: "leaves-beside-the-place", text: """
	// module: Houses package: Port
	public protocol Engine: AnyObject, Sendable {}
	\(type("Token", "", []))
	\(type("Leaf", "", ["@Received public let token: Token"]))
	\(type("Deep", "", ["@Instantiated public let engine: any Engine"]))
	\(type("Reader", "", ["@Received(onlyIfAvailable: true) public let leaf: Leaf?"]))
	\(type("Clerk", "", ["@Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf>?"]))
	\(type("Hall", "", ["@Instantiated public let nookBuilder: SendableInstantiator<Nook>", "@Instantiated public let deep: Deep"]))
	\(type("Nook", "", ["@Instantiated public let token: Token", "@Instantiated(onlyIfAvailable: true) public let leaf: Leaf?", "@Instantiated public let atticBuilder: SendableInstantiator<Attic>", "@Instantiated public let hall: Hall", "@Instantiated public let reader: Reader"]))
	\(type("Attic", "", ["@Instantiated public let leaf: SendableLazilyInstantiated<Leaf>", "@Instantiated public let hall: Hall"]))
	\(type("Room", "", ["@Instantiated public let hall: LazilyInstantiated<Hall>", "@Instantiated public let hallBuilder: Instantiator<Hall>", "@Instantiated public let clerk: Clerk"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let token: Token", "@Instantiated public let roomBuilder: Instantiator<Room>"]))
	// module: App package: Port
	import Houses
	\(type("Motor", "fulfillingAdditionalTypes: [Engine.self]", conformance: "Engine", []))
	\(type("Root", "isRoot: true", ["@Instantiated public let leaf: SendableLazilyInstantiated<Leaf>", "@Instantiated public let token: Token", "@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static let roomHeldTwice = LibraryOwnTreeApp(name: "room-held-twice", text: """
	// module: Doors package: Port
	public protocol Hall: AnyObject, Sendable {}
	\(type("Lamp", "", []))
	\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall", "@Instantiated public let lamp: Lamp"]))
	// module: Houses package: Port
	import Doors
	public protocol Window: AnyObject, Sendable {}
	\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let attic: Attic"]))
	\(type("Attic", "", ["@Instantiated public let roomBuilder: Instantiator<Room>", "@Instantiated public let doorBuilder: Instantiator<Door>"]))
	\(type("Room", "", ["@Instantiated public let window: any Window", "@Instantiated public let attic: Attic"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let roomBuilder: Instantiator<Room>", "@Instantiated public let room: Room"]))
	// module: App package: Port
	import Doors
	import Houses
	\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
	\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static let lampInTheInnerLoop = LibraryOwnTreeApp(name: "lamp-in-the-inner-loop", text: """
	// module: Doors package: Port
	public protocol Hall: AnyObject, Sendable {}
	\(type("Lamp", "", []))
	\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
	// module: Houses package: Port
	import Doors
	public protocol Window: AnyObject, Sendable {}
	\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let yard: Yard"]))
	\(type("Yard", "", ["@Instantiated public let shed: Shed", "@Instantiated public let doorBuilder: Instantiator<Door>"]))
	\(type("Shed", "", ["@Instantiated public let lamp: Lamp", "@Instantiated public let nookBuilder: Instantiator<Nook>"]))
	\(type("Nook", "", ["@Instantiated public let shed: Shed", "@Instantiated public let window: any Window"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let lamp: Lamp", "@Instantiated public let yard: Yard", "@Instantiated public let shed: Shed"]))
	// module: App package: Port
	import Doors
	import Houses
	\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received public let lamp: Lamp"]))
	\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static let lampBeforeTheCall = LibraryOwnTreeApp(name: "lamp-before-the-call", text: """
	// module: Doors package: Port
	public protocol Hall: AnyObject, Sendable {}
	\(type("Lamp", "", []))
	\(type("Porch", "", ["@Instantiated public let hall: any Hall"]))
	\(type("Door", "generateDependencyTree: true", ["@Instantiated public let porchBuilder: Instantiator<Porch>"]))
	// module: Houses package: Port
	import Doors
	public protocol Window: AnyObject, Sendable {}
	\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let window: any Window", "@Instantiated public let yard: Yard"]))
	\(type("Yard", "", ["@Instantiated public let lamp: Lamp", "@Instantiated public let doorBuilder: Instantiator<Door>"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let lamp: Lamp", "@Instantiated public let door: Door"]))
	// module: App package: Port
	import Doors
	import Houses
	\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received public let lamp: Lamp"]))
	\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static func roomOfTwoDoors(windowIsOnlyIfAvailable: Bool) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: "room-of-two-doors\(windowIsOnlyIfAvailable ? "-only-if-available" : "")", text: """
		// module: Doors package: Port
		public protocol Hall: AnyObject, Sendable {}
		public protocol Yard: AnyObject, Sendable {}
		\(type("Front", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
		\(type("Back", "generateDependencyTree: true", ["@Instantiated public let yard: any Yard"]))
		// module: Houses package: Port
		import Doors
		public protocol Window: AnyObject, Sendable {}
		\(type("Hallway", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let room: Instantiator<Room>"]))
		\(type("Porch", "fulfillingAdditionalTypes: [Yard.self]", conformance: "Yard", [
			windowIsOnlyIfAvailable ? "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?" : "@Instantiated public let window: any Window",
			"@Instantiated public let room: Instantiator<Room>",
		]))
		\(type("Room", "", ["@Instantiated public let back: Instantiator<Back>", "@Instantiated public let front: SendableInstantiator<Front>"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let room: Room"]))
		// module: App package: Port
		import Doors
		import Houses
		\(type("Lamp", "", []))
		\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received public let lamp: Lamp"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let lamp: Lamp", "@Instantiated public let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static let atticBesideTheWay = LibraryOwnTreeApp(name: "attic-beside-the-way", text: """
	// module: Doors package: Port
	public protocol Hall: AnyObject, Sendable {}
	\(type("Lamp", "", []))
	\(type("Door", "generateDependencyTree: true", ["@Instantiated public let lamp: Lamp", "@Instantiated public let hall: any Hall"]))
	// module: Houses package: Port
	import Doors
	public protocol Window: AnyObject, Sendable {}
	\(type("Porch", "", ["@Instantiated public let attic: Attic", "@Instantiated public let window: any Window"]))
	\(type("Attic", "", ["@Instantiated public let yard: Yard", "@Instantiated public let doorBuilder: Instantiator<Door>"]))
	\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let attic: Attic"]))
	\(type("Yard", "", ["@Instantiated public let porchBuilder: Instantiator<Porch>"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let yard: Yard", "@Instantiated public let porchBuilder: Instantiator<Porch>"]))
	// module: App package: Port
	import Doors
	import Houses
	\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
	\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	/// `Page` fills `Stand`’s place with a `Shelf` that holds a `Drawer`, and calls of `Board` beneath them lead to the place that
	/// the app’s `RealMark` fills, which reads a title.
	private static func titleMadeTwice(shelf: [String], drawer: [String]) -> LibraryOwnTreeApp {
		let text = """
		// module: Core package: Port
		public protocol Cover: AnyObject, Sendable {}
		public protocol Row: AnyObject, Sendable {}
		public protocol Mark: AnyObject, Sendable {}
		\(type("Title", "", []))
		\(type("Stand", "", ["@Instantiated public let cover: any Cover"]))
		\(type("Board", "generateDependencyTree: true", ["@Instantiated public let row: any Row"]))
		\(type("Desk", "generateDependencyTree: true", ["@Instantiated public let standBuilder: Instantiator<Stand>"]))
		\(type("Office", "generateDependencyTree: true", ["@Instantiated public let desk: Desk", "@Instantiated public let board: Board"]))
		// module: Home package: Port
		import Core
		\(type("Shelf", "", shelf))
		\(type("Drawer", "", drawer))
		\(type("Page", "fulfillingAdditionalTypes: [Cover.self]", conformance: "Cover", ["@Instantiated public let shelf: Shelf"]))
		\(type("Line", "fulfillingAdditionalTypes: [Row.self]", conformance: "Row", ["@Instantiated public let mark: any Mark"]))
		\(type("Home", "generateDependencyTree: true", ["@Instantiated public let office: Office"]))
		// module: App package: Port
		import Core
		import Home
		\(type("RealMark", "fulfillingAdditionalTypes: [Mark.self]", conformance: "Mark", ["@Received(onlyIfAvailable: true) public let title: Title?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let home: Home"]))
		"""
		return LibraryOwnTreeApp(name: "title-made-twice", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// The loop of `ringApp` below with `typeCount` further types on its way, `kindCount` kinds of place and `titleCount` titles.
	private static func ringApp(typeCount: Int, kindCount: Int, titleCount: Int) -> LibraryOwnTreeApp {
		let titlesReceived = (0..<titleCount).map { "@Received public let title\($0): Title\($0)" }
		let titlesMade = (0..<titleCount).map { "@Instantiated public let title\($0): Title\($0)" }
		let marks = (0..<kindCount).map { "@Instantiated public let mark\($0): any Mark\($0)" }
		let steps = (0..<typeCount).map { type("Step\($0)", "", ["@Instantiated public let next: LazilyInstantiated<\($0 + 1 < typeCount ? "Step\($0 + 1)" : "Ring1")>"]) }
		return LibraryOwnTreeApp(name: "ring-\(typeCount)-\(kindCount)-\(titleCount)", text: """
		// module: Core package: Port
		\((0..<kindCount).map { "public protocol Mark\($0): Sendable {}" }.joined(separator: "\n"))
		public protocol Row: Sendable {}
		\((0..<titleCount).map { type("Title\($0)", "", []) }.joined(separator: "\n"))
		\(type("Board", "generateDependencyTree: true", ["@Instantiated public let row: any Row"]))
		// module: Home package: Port
		import Core
		\(type("Ring0", "", titlesReceived + ["@Instantiated public let next: LazilyInstantiated<Step0>", "@Instantiated public let open: LazilyInstantiated<Ring2>"]))
		\(steps.joined(separator: "\n"))
		\(type("Ring1", "", marks + titlesReceived + ["@Instantiated public let next: LazilyInstantiated<Ring2>", "@Instantiated public let board: Instantiator<Board>"]))
		\(type("Ring2", "", titlesMade + ["@Instantiated public let round: SendableInstantiator<Ring0>"]))
		\(type("Page", "fulfillingAdditionalTypes: [(any Row).self]", conformance: "Row", titlesReceived + ["@Instantiated public let back: LazilyInstantiated<Ring0>"]))
		\(type("Home", "generateDependencyTree: true", ["@Instantiated public let ring: SendableInstantiator<Ring2>"] + titlesMade))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func ringApp(titleIsRequired: Bool) -> LibraryOwnTreeApp {
		let title = "@Received public let title: Title"
		let text = """
		// module: Core package: Port
		public protocol Mark: Sendable {}
		public protocol Row: Sendable {}
		\(type("Title", "", []))
		\(type("Board", "generateDependencyTree: true", ["@Instantiated public let row: any Row"]))
		// module: Home package: Port
		import Core
		\(type("Ring0", "", [title, "@Instantiated public let next: LazilyInstantiated<Ring1>", "@Instantiated public let open: LazilyInstantiated<Ring2>"]))
		\(type("Ring1", "", ["@Instantiated public let mark: any Mark", title, "@Instantiated public let next: LazilyInstantiated<Ring2>", "@Instantiated public let board: Instantiator<Board>"]))
		\(type("Ring2", "", ["@Instantiated public let title: Title", "@Instantiated public let round: SendableInstantiator<Ring0>"]))
		\(type("Page", "fulfillingAdditionalTypes: [(any Row).self]", conformance: "Row", [title, "@Instantiated public let back: LazilyInstantiated<Ring0>"]))
		\(type("Home", "generateDependencyTree: true", ["@Instantiated public let ring: SendableInstantiator<Ring2>", "@Instantiated public let title: Title"]))
		// module: App package: Port
		import Core
		import Home
		\(type("RealMark", "fulfillingAdditionalTypes: [(any Mark).self]", conformance: "Mark", [titleIsRequired ? title : "@Received(onlyIfAvailable: true) public let title: Title?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let home: Home"]))
		"""
		return LibraryOwnTreeApp(name: "ring-\(titleIsRequired)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// Loops through the library types `Door1` and `Door2`, whose places `Passage1` and `Passage2` of `House`’s module fill.
	struct TwoLoops: CustomTestStringConvertible {
		let name: String
		/// How each `Door` holds its `Hall`.
		let halls: [String]
		/// What `House` builds.
		let entry: String
		/// The properties of `House`’s other types.
		let types: [(name: String, properties: [String])]
		/// The windows that the app has a type for.
		let filled: [Int]

		var testDescription: String {
			name
		}

		static let all = [
			TwoLoops(
				name: "the place’s two builders",
				halls: ["", "LazilyInstantiated"],
				entry: "Passage2",
				types: [
					("Passage1", ["window1", "attic: Attic"]),
					("Passage2", ["room: Room"]),
					("Room", ["door1: SendableLazilyInstantiated<Door1>", "door2: SendableInstantiator<Door2>", "attic: Attic"]),
					("Attic", ["window1", "door1: SendableInstantiator<Door1>"]),
				],
				filled: [1],
			),
			TwoLoops(
				name: "the place stands beneath a `Sendable` and a plain door",
				halls: ["", ""],
				entry: "Room",
				types: [
					("Passage1", ["room: Room"]),
					("Passage2", ["room: Room", "window1"]),
					("Room", ["door1: SendableInstantiator<Door1>", "door2: Instantiator<Door2>"]),
					("Attic", ["window1"]),
				],
				filled: [1],
			),
			TwoLoops(
				name: "two types hold the place",
				halls: ["LazilyInstantiated", ""],
				entry: "Room",
				types: [
					("Passage1", ["room: Room", "window1"]),
					("Passage2", ["attic: Attic", "room: Room", "window2"]),
					("Room", ["door1: SendableInstantiator<Door1>", "door2: Instantiator<Door2>"]),
					("Attic", ["door1: SendableInstantiator<Door1>", "window2"]),
				],
				filled: [1, 2],
			),
			TwoLoops(
				name: "a `Sendable` door on one way round of two",
				halls: ["", ""],
				entry: "Room",
				types: [
					("Passage1", ["door2: Instantiator<Door2>", "room: Room", "attic: Attic"]),
					("Passage2", ["attic: Attic"]),
					("Room", ["door2: Instantiator<Door2>"]),
					("Attic", ["door1: SendableInstantiator<Door1>", "window1"]),
				],
				filled: [1],
			),
			TwoLoops(
				name: "a later round hands on the level of the first",
				halls: ["", "SendableLazilyInstantiated"],
				entry: "Passage1",
				types: [
					("Passage1", ["room: Room"]),
					("Passage2", ["window1", "window2", "door1: SendableInstantiator<Door1>", "room: Room", "attic: Attic"]),
					("Room", ["window1", "door2: Instantiator<Door2>", "attic: Attic"]),
					("Attic", ["door2: SendableInstantiator<Door2>"]),
				],
				filled: [2],
			),
			TwoLoops(
				name: "a lazy door between two `Sendable` ones",
				halls: ["", "SendableLazilyInstantiated"],
				entry: "Room",
				types: [
					("Passage1", ["room: Room", "window1"]),
					("Passage2", ["door2: SendableInstantiator<Door2>", "attic: Attic"]),
					("Room", ["door2: SendableInstantiator<Door2>", "window2"]),
					("Attic", ["door1: LazilyInstantiated<Door1>"]),
				],
				filled: [1],
			),
			TwoLoops(
				name: "two `Sendable` doors in one type",
				halls: ["LazilyInstantiated", "SendableLazilyInstantiated"],
				entry: "Room",
				types: [
					("Passage1", ["attic: Attic", "room: Room"]),
					("Passage2", ["room: Room", "window1"]),
					("Room", ["door1: SendableInstantiator<Door1>", "door2: SendableInstantiator<Door2>", "attic: Attic"]),
					("Attic", ["door2: SendableInstantiator<Door2>"]),
				],
				filled: [1],
			),
		]

		var app: LibraryOwnTreeApp {
			let doors = halls.enumerated().map { index, hall in
				let hallProtocol = "Hall\(index + 1)"
				return """
				public protocol \(hallProtocol): AnyObject, Sendable {}
				\(type("Door\(index + 1)", "generateDependencyTree: true", ["@Instantiated public let hall: \(hall.isEmpty ? "any \(hallProtocol)" : "\(hall)<any \(hallProtocol)>")"]))
				"""
			}
			let houses = types.map { name, properties in
				let declarations = properties.map { property in
					if property.hasPrefix("window") {
						"@Instantiated(onlyIfAvailable: true) public let \(property): (any W\(property.dropFirst()))?"
					} else {
						"@Instantiated public let \(property)"
					}
				}
				let hall = name.hasPrefix("Passage") ? "Hall\(name.suffix(1))" : nil
				return type(name, hall.map { "fulfillingAdditionalTypes: [\($0).self]" } ?? "", conformance: hall, declarations)
			}
			let panes = filled.map { type("Pane\($0)", "fulfillingAdditionalTypes: [Window\($0).self]", conformance: "Window\($0)", []) }
			let text = """
			// module: Doors package: Port
			\(doors.joined(separator: "\n"))
			// module: Houses package: Port
			import Doors
			public protocol Window1: AnyObject, Sendable {}
			public protocol Window2: AnyObject, Sendable {}
			\(houses.joined(separator: "\n"))
			\(type("House", "generateDependencyTree: true", ["@Instantiated public let \(entry.lowercased()): \(entry)"]))
			// module: App package: Port
			import Doors
			import Houses
			\(panes.joined(separator: "\n"))
			\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
			"""
			return LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	/// A ring of `Home`’s types, `Ring0` first, whose rounds open in `@Sendable` functions, and a `Board`, whose place `Page` fills
	/// with a type that leads back into the ring.
	struct RingApp: CustomTestStringConvertible {
		let name: String
		let board: [String]
		let rings: [[String]]
		let page: [String]
		let homesRing: String
		let mark: [String]
		/// The type that `RealMark` builds, where it doesn’t read the title itself.
		var reader: [String]?

		/// What SafeDI says of an app that it refuses.
		struct Refusal {
			let readerAndLine: (name: String, line: Int)
			/// What the error says that the reader receives.
			let error: String
			let makerAndLine: (name: String, line: Int)
		}

		var testDescription: String {
			name
		}

		private static let receivesTitle = "@Received public let title: Title"
		private static let readsTitle = "@Received(onlyIfAvailable: true) public let title: Title?"
		private static let makesTitle = "@Instantiated public let title: Title"

		static let leavingTitleOutside: [(ring: RingApp, refusal: Refusal)] = [
			(
				ring: RingApp(
					name: "the ring comes back through a fill to the type that made the title",
					board: [receivesTitle],
					rings: [
						["@Instantiated public let next: SendableInstantiator<Ring1>", "@Instantiated public let board: SendableInstantiator<Board>"],
						["@Instantiated public let mark: any Mark", receivesTitle, "@Instantiated public let next: SendableInstantiator<Ring2>", "@Instantiated public let open: LazilyInstantiated<Ring0>"],
						[makesTitle, "@Instantiated public let round: SendableInstantiator<Ring0>"],
					],
					page: [receivesTitle, "@Instantiated public let back: LazilyInstantiated<Ring2>"],
					homesRing: "Ring2",
					mark: [receivesTitle],
				),
				refusal: Refusal(
					readerAndLine: ("RealMark", 6),
					error: "`title: Title`, which `Ring0`’s builder function takes as a parameter outside the `@Sendable` function that builds `next: SendableInstantiator<Ring1>`, because a cycle inside `Ring0`’s tree passes it (`Ring2` declares `title: Title`), and SafeDI hands the builder for `Ring1`’s `mark: any Mark` (`mark` of `markSendableBuilder`) only what that function binds. Declare `@Forwarded let title: Title` on `Ring1` too, so that function binds it, or move `RealMark` to module `Home` or a module that `Home` lists among its SafeDI dependencies.",
					makerAndLine: ("Ring2", 19),
				),
			),
			(
				ring: RingApp(
					name: "a type beneath the mark reads the title",
					board: [receivesTitle],
					rings: [
						[makesTitle, "@Instantiated public let next: SendableInstantiator<Ring1>"],
						[receivesTitle, "@Instantiated public let next: SendableInstantiator<Ring2>"],
						["@Instantiated public let mark: any Mark", receivesTitle, "@Instantiated public let round: SendableInstantiator<Ring0>", "@Instantiated public let open: LazilyInstantiated<Ring0>", "@Instantiated public let board: Instantiator<Board>"],
					],
					page: [receivesTitle, "@Instantiated public let back: Instantiator<Ring0>"],
					homesRing: "Ring0",
					mark: ["@Instantiated public let reader: Reader"],
					reader: [readsTitle],
				),
				refusal: Refusal(
					readerAndLine: ("Reader", 11),
					error: "`title: Title?`, which `Ring1`’s builder function takes as a parameter outside the `@Sendable` function that builds `next: SendableInstantiator<Ring2>`, because a cycle inside `Ring1`’s tree passes it (`Ring0` declares `title: Title`), and SafeDI hands the builder for `Ring2`’s `mark: any Mark` (`mark` of `markSendableBuilder`) only what that function binds. Declare `@Forwarded let title: Title` on `Ring2` too, so that function binds it, or move `RealMark` and the types it instantiates to module `Home` or a module that `Home` lists among its SafeDI dependencies.",
					makerAndLine: ("Ring0", 5),
				),
			),
			(
				ring: RingApp(
					name: "the fill comes back to the last of four types",
					board: [receivesTitle],
					rings: [
						["@Instantiated public let next: SendableInstantiator<Ring1>"],
						["@Instantiated public let mark: any Mark", "@Instantiated public let next: SendableInstantiator<Ring2>", "@Instantiated public let board: SendableInstantiator<Board>"],
						[makesTitle, "@Instantiated public let next: SendableInstantiator<Ring3>"],
						["@Instantiated public let round: SendableInstantiator<Ring0>"],
					],
					page: ["@Instantiated public let back: Ring3"],
					homesRing: "Ring2",
					mark: [readsTitle],
				),
				refusal: Refusal(
					readerAndLine: ("RealMark", 6),
					error: "`title: Title?`, which `Ring3`’s builder function takes as a parameter outside the `@Sendable` function that builds `next: SendableInstantiator<Ring1>`, because a cycle inside `Ring3`’s tree passes it (`Ring2` declares `title: Title`), and SafeDI hands the builder for `Ring1`’s `mark: any Mark` (`mark` of `markSendableBuilder`) only what that function binds. Declare `@Forwarded let title: Title` on `Ring1` too, so that function binds it, or move `RealMark` to module `Home` or a module that `Home` lists among its SafeDI dependencies.",
					makerAndLine: ("Ring2", 17),
				),
			),
		]

		static let handingEveryRoundItsTitle = [
			RingApp(
				name: "the mark is built only if available",
				board: [],
				rings: [
					[makesTitle, "@Instantiated public let next: SendableInstantiator<Ring1>"],
					[receivesTitle, "@Instantiated public let next: SendableInstantiator<Ring2>"],
					["@Instantiated(onlyIfAvailable: true) public let mark: (any Mark)?", receivesTitle, "@Instantiated public let round: SendableInstantiator<Ring0>", "@Instantiated public let open: LazilyInstantiated<Ring0>", "@Instantiated public let board: LazilyInstantiated<Board>"],
				],
				page: ["@Instantiated public let back: SendableInstantiator<Ring1>"],
				homesRing: "Ring0",
				mark: [readsTitle],
			),
			RingApp(
				name: "the title is declared by the type that opens the round",
				board: [],
				rings: [
					["@Instantiated public let mark: any Mark", receivesTitle, "@Instantiated public let next: SendableInstantiator<Ring1>", "@Instantiated public let board: SendableInstantiator<Board>"],
					[receivesTitle, "@Instantiated public let next: SendableInstantiator<Ring2>"],
					[makesTitle, "@Instantiated public let round: SendableInstantiator<Ring0>"],
				],
				page: ["@Instantiated public let back: SendableInstantiator<Ring2>"],
				homesRing: "Ring1",
				mark: [readsTitle],
			),
			RingApp(
				name: "the fill comes back to the type that makes the title",
				board: [],
				rings: [
					[makesTitle, "@Instantiated public let next: Ring1", "@Instantiated public let board: SendableInstantiator<Board>"],
					["@Instantiated public let mark: any Mark", receivesTitle, "@Instantiated public let next: Ring2"],
					[receivesTitle, "@Instantiated public let round: SendableInstantiator<Ring0>"],
				],
				page: ["@Instantiated public let back: SendableInstantiator<Ring0>"],
				homesRing: "Ring2",
				mark: [readsTitle],
			),
			RingApp(
				name: "the type that makes the title builds the mark’s type in its own function",
				board: [receivesTitle],
				rings: [
					["@Instantiated public let mark: any Mark", receivesTitle, "@Instantiated public let next: SendableInstantiator<Ring1>"],
					[makesTitle, "@Instantiated public let round: Instantiator<Ring0>", "@Instantiated public let board: SendableInstantiator<Board>"],
				],
				page: [receivesTitle, "@Instantiated public let back: SendableInstantiator<Ring1>"],
				homesRing: "Instantiator<Ring0>",
				mark: ["@Instantiated public let reader: Reader"],
				reader: [receivesTitle],
			),
		]

		var app: LibraryOwnTreeApp {
			let ringTypes = rings.enumerated().map { index, declarations in type("Ring\(index)", "", declarations) }
			let appTypes = [type("RealMark", "fulfillingAdditionalTypes: [(any Mark).self]", conformance: "Mark", mark)] + (reader.map { [type("Reader", "", $0)] } ?? [])
			let text = """
			// module: Core package: Port
			public protocol Mark: Sendable {}
			public protocol Row: Sendable {}
			\(type("Title", "", []))
			\(type("Board", "generateDependencyTree: true", board + ["@Instantiated public let row: any Row"]))
			// module: Home package: Port
			import Core
			\(ringTypes.joined(separator: "\n"))
			\(type("Page", "fulfillingAdditionalTypes: [(any Row).self]", conformance: "Row", page))
			\(type("Home", "generateDependencyTree: true", ["@Instantiated public let ring: \(homesRing)", Self.makesTitle]))
			// module: App package: Port
			import Core
			import Home
			\(appTypes.joined(separator: "\n"))
			\(type("Root", "isRoot: true", ["@Instantiated public let home: Home"]))
			"""
			return LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	private static var gateLeadsRoundToItsReader: LibraryOwnTreeApp {
		let text = """
		// module: Porches package: Port
		public protocol Post: Sendable {}
		\(type("Shed", "generateDependencyTree: true", ["@Instantiated public let post: any Post"]))
		\(type("Gate", "generateDependencyTree: true", ["@Instantiated public let shed: Shed"]))
		// module: Houses package: Port
		import Porches
		public protocol Window: Sendable {}
		\(type("Room", "", ["@Instantiated public let gateBuilder: Instantiator<Gate>", "@Instantiated public let shed: Shed"]))
		\(type("Pole", "fulfillingAdditionalTypes: [(any Post).self]", conformance: "Post", ["@Instantiated public let roomBuilder: Instantiator<Room>", "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let shed: Shed"]))
		// module: App package: Port
		import Houses
		import Porches
		\(type("Pane", "fulfillingAdditionalTypes: [(any Window).self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let gateBuilder: Instantiator<Gate>?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
		"""
		return LibraryOwnTreeApp(name: "a builder leads round to its reader", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static var houseOpensYardBesidePassage: LibraryOwnTreeApp {
		let text = """
		// module: Doors package: Port
		public protocol Hall: Sendable {}
		public protocol Attic: Sendable {}
		\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
		\(type("Hatch", "generateDependencyTree: true", ["@Instantiated public let attic: any Attic"]))
		// module: Houses package: Port
		import Doors
		public protocol Window: Sendable {}
		\(type("Lamp", "", []))
		\(type("Passage", "fulfillingAdditionalTypes: [(any Hall).self]", conformance: "Hall", ["@Instantiated public let lamp: Lamp", "@Instantiated public let yard: Yard"]))
		\(type("Yard", "", ["@Instantiated public let hatchBuilder: Instantiator<Hatch>"]))
		\(type("Loft", "fulfillingAdditionalTypes: [(any Attic).self]", conformance: "Attic", ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?", "@Instantiated public let doorBuilder: Instantiator<Door>", "@Instantiated public let hatchBuilder: Instantiator<Hatch>"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let lamp: Lamp", "@Instantiated public let yard: Yard", "@Instantiated public let passage: Passage"]))
		// module: App package: Port
		import Doors
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [(any Window).self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
		"""
		return LibraryOwnTreeApp(name: "the house opens the yard beside the passage", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsOfReadsFromAbove(in app: LibraryOwnTreeApp) async throws -> Int {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(0) { $1.step == .answeringReadsFromAbove ? $0 + $1.elementCount : $0 }
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		// Three rounds tell a level that is handed on from the one that it was made with.
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}
}

/// The declaration of a class whose initializer takes `declarations`.
private func type(_ name: String, _ arguments: String = "", conformance: String? = nil, _ declarations: [String]) -> String {
	let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
	return """
	@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
	public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
	\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
	}
	"""
}
