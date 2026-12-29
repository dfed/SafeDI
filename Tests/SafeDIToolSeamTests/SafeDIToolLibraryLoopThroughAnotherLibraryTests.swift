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

/// `Room`, in the tree of the library type `House`, builds a `Door`, a library type of another module, whose place `Passage`
/// of `House`’s module fills. `Passage` builds a `Room` again, with a `Cellar` between them where the app has one. The
/// `Window` of a `Room`, which only the app builds, may read a `Lamp`. No level that the app hands `House` leads to the window
/// of the second round, so a `Room` hands on its own. A window that reads a lamp made on the way round would be handed the one
/// of the round before, so SafeDI refuses it, whoever makes the older lamp, and builds a window that reads none. Where another
/// type of the loop holds the window, each round opens the levels that lead to it.
struct SafeDIToolLibraryLoopThroughAnotherLibraryTests: ~Copyable {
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

	@Test(arguments: [
		Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: false),
		Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: true),
		Loop(entry: .room, makerOfLamp: .room, isWindowRequired: false),
		Loop(entry: .room, makerOfLamp: .room, isWindowRequired: false, holderOfWindow: .nook),
		Loop(entry: .room, makerOfLamp: .room, isWindowRequired: false, holderOfWindow: .porch),
		Loop(entry: .passage, makerOfLamp: .nobody, isWindowRequired: false),
		Loop(entry: .passage, makerOfLamp: .passage, isWindowRequired: false),
		Loop(entry: .passage, makerOfLamp: .passage, isWindowRequired: true),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundWhatOneModuleDoes_whenNothingOnTheWayRoundMakesTheValueAnew(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop, reversed: reversed, expecting: loop.windowsInOneModule)
	}

	@Test(arguments: [false, true].flatMap { isWindowRequired in
		[
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .root, paneReads: .nothing),
			Loop(entry: .room, makerOfLamp: .cellar, isWindowRequired: isWindowRequired, ownerOfLamp: .root, paneReads: .nothing),
			Loop(entry: .room, makerOfLamp: .door, isWindowRequired: isWindowRequired, ownerOfLamp: .root, paneReads: .nothing),
			Loop(entry: .room, makerOfLamp: .doorItself, isWindowRequired: isWindowRequired, ownerOfLamp: .root, paneReads: .nothing),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .root, paneReads: .nothing, holderOfWindow: .nook),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .root, paneReads: .nothing, holderOfWindow: .attic),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, paneReads: .nothing),
			Loop(entry: .room, makerOfLamp: .door, isWindowRequired: isWindowRequired, paneReads: .nothing),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .root, houseReceivesLamp: true, paneReads: .nothing),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, paneReads: .nothing, holderOfWindow: .roomTwice),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, paneReads: .nothing, holderOfWindow: .roomAndPassage),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, paneReads: .nothing, holderOfWindow: .attic, atticReceivesLamp: true),
		]
	}, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenTheFillDoesNotReadTheValueThatTheWayRoundMakesAnew(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop, reversed: reversed, expecting: loop.windowsInOneModule)
	}

	/// Every type on the way round to these windows has a level of its own for the next one, or hands on one that holds nothing
	/// made on the way.
	@Test(arguments: [false, true].flatMap { isWindowRequired in
		[
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .root, holderOfWindow: .passage),
			Loop(entry: .room, makerOfLamp: .door, isWindowRequired: isWindowRequired, ownerOfLamp: .root, holderOfWindow: .passage),
			Loop(entry: .passage, makerOfLamp: .door, isWindowRequired: isWindowRequired, holderOfWindow: .passage),
			Loop(entry: .room, makerOfLamp: .cellar, isWindowRequired: isWindowRequired, ownerOfLamp: .root, holderOfWindow: .cellar),
			Loop(entry: .room, makerOfLamp: .door, isWindowRequired: isWindowRequired, ownerOfLamp: .root, holderOfWindow: .cellar),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, holderOfWindow: .passage),
			Loop(entry: .room, makerOfLamp: .door, isWindowRequired: isWindowRequired, holderOfWindow: .cellar),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, holderOfWindow: .attic, atticReceivesLamp: true),
			Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: isWindowRequired, holderOfWindow: .roomAndPassage),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .root, paneReads: .nothing, holderOfWindow: .roomAndPassage),
			Loop(entry: .passage, makerOfLamp: .passage, isWindowRequired: isWindowRequired, holderOfWindow: .roomAndPassage),
			Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: isWindowRequired, holderOfWindow: .roomTwice),
			Loop(entry: .room, makerOfLamp: .room, isWindowRequired: isWindowRequired, holderOfWindow: .roomTwice),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .root, paneReads: .nothing, holderOfWindow: .roomTwice),
		]
	}, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundWhatOneModuleDoes_whenOtherTypesOfTheLoopHoldWindowsOrOneHoldsTwo(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop, reversed: reversed, expecting: loop.windowsInOneModule)
	}

	/// The second `Room` is built under a label of its own, so the app fills its window apart from the first one’s, with the
	/// `Passage`’s lamp at hand.
	@Test(arguments: [
		Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: true, labelOfNextRoom: "chamber"),
		Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: false, ownerOfLamp: .nobody, paneReads: .lampIfAvailable, labelOfNextRoom: "chamber"),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsOwnValue_whenLaterRoundsAreBuiltUnderAnotherLabel(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop, reversed: reversed, expecting: loop.windowsInOneModule)
	}

	/// The app is refused where it makes the older lamp itself, where `House` makes or receives it, and where nobody makes one. A
	/// window built only if available gets the same error as a required one, though SafeDI 2.4.6 handed it `nil` from the second
	/// round on.
	@Test(arguments: Loop.readingLampMadeAnew, [false, true])
	mutating func generate_throwsUnfulfillable_whenFillReadsTheValueThatTheWayRoundMakesAnew(loop: Loop, reversed: Bool) async {
		let modules = loop.app.modules(reversed: reversed)
		let maker = loop.makerOfLamp == .passage ? "Passage" : "Door"
		// The loop comes back to the first of its types that `House` builds. `Passage` builds each further `Room`, and `Door`’s place each
		// further `Passage`.
		let (label, type, typeBuildingItAgain) = loop.entry == .room ? ("room", "Room", "Passage") : ("passage", "Passage", "Door")
		// Reversed, the lamp is the last of its maker’s properties.
		let propertiesBeforeLamp = reversed ? (loop.holderOfWindow == .roomAndPassage ? 2 : 1) : 0
		let lineOfLamp = (loop.makerOfLamp == .passage ? 6 : 10) + propertiesBeforeLamp
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp0: \(loop.paneReads == .lampIfAvailable ? "Lamp?" : "Lamp")`, which `\(maker)` declares between where `House` instantiates `\(label): \(type)` and where `\(typeBuildingItAgain)` instantiates it again. Inline, the `\(type)` built again receives `\(maker)`’s `lamp0`, but SafeDI hands the builder for \(loop.ownerOfFirstWindow)’s \(loop.spelledWindow) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(maker == "Passage" ? fixtures["Houses"]!["Houses.swift"] : fixtures["Doors"]!["Doors.swift"]):\(lineOfLamp):2: note: `\(maker)` declares `lamp0: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A second loop of `House`’s types stands round the one that comes back through `Door`, or inside it. The value is made on
	/// one of the two, whichever type holds the window.
	@Test(arguments: TwoLoops.all.flatMap { loops in [(loops, Loop.OwnerOfLamp.root), (loops, .nobody)] }, [false, true])
	mutating func generate_throwsUnfulfillable_whenOneOfTwoLoopsMakesTheValueAnewThatTheFillReads(loopsAndOwner: (loops: TwoLoops, ownerOfLamp: Loop.OwnerOfLamp), reversed: Bool) async {
		let (loops, ownerOfLamp) = loopsAndOwner
		// Reversed, the lamp is the second of its maker’s two properties.
		let lineOfLamp = loops.lineOfLamp + (reversed ? 1 : 0)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: \(ownerOfLamp == .root ? "Lamp" : "Lamp?")`, which \(loops.expectedWayRound) Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(loops.isLampInDoor ? fixtures["Doors"]!["Doors.swift"] : fixtures["Houses"]!["Houses.swift"]):\(lineOfLamp):2: note: `\(loops.isLampInDoor ? "Door" : "Yard")` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: loops.app(ownerOfLamp: ownerOfLamp).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `House` passes the place of the library type `Attic` up to the app. The error names one of the two places where a `Room`
	/// that calls `Attic` is instantiated, the one that the tree of `House` reaches first.
	@Test(arguments: [false, true], [false, true])
	mutating func generate_throwsUnfulfillable_whenPlacePassedUpFromAnotherLibraryReadsTheValueThatTheWayRoundMakesAnew(isWindowRequired: Bool, reversed: Bool) async {
		let loop = Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .root, holderOfWindow: .attic)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp0: Lamp`, which `Passage` declares between where `\(reversed ? "House" : "Passage")` instantiates `room: Room` and where `Passage` instantiates it again. Inline, the `Room` built again receives `Passage`’s `lamp0`, but SafeDI hands the builder for `Attic`’s \(loop.spelledWindow) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Doors` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 7 : 6):2: note: `Passage` declares `lamp0: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: loop.app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the errors of the two tests above advise.
	@Test(arguments: Loop.readingLampMadeAnew + [false, true].map { Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: $0, ownerOfLamp: .root, holderOfWindow: .attic) }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsOwnValue_whenTheModuleOfTheLibraryTypeFulfillsThePlace(loop: Loop, reversed: Bool) async throws {
		var loop = loop
		loop.isPaneBesideWindow = true
		try await compareWithOneModule(loop, reversed: reversed, expecting: loop.windowsInOneModule)
	}

	// MARK: Growth

	/// Each type on the way round is asked for each value it binds, and nothing is asked twice.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToTypesAndLabels_whenWayRoundIsLong(isWindowRequired: Bool) async throws {
		var steps = [[Int]]()
		for lamps in [4, 8, 16] {
			var stepsOfLamps = [Int]()
			for cellars in [4, 8, 16] {
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				let modules = Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: isWindowRequired, lamps: lamps, cellars: cellars).app.modules(reversed: false)
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
				stepsOfLamps.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 })
			}
			steps.append(stepsOfLamps)
		}
		#expect(steps == [[896, 1_272, 2_024], [1_024, 1_400, 2_152], [1_280, 1_656, 2_408]])
	}

	/// Behind a `Sendable` builder, the levels that a loop hands on are looked through once for each type on the way to the place.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForPlacesLeftNilInProportionToTypes_whenWayRoundBehindSendableBuilderIsLong() async throws {
		var steps = [Int]()
		for cellars in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: false, cellars: cellars, isDoorBuilderSendable: true).libraries
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [608, 880, 1_464])
	}

	/// Each `Cellar` builds the one before it again, so a way down through all of them stands in as many loops at once. The
	/// types are looked through once for the level that is handed on, not once for each loop.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToTypes_whenLoopsAreNested() async throws {
		var steps = [Int]()
		for cellars in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: true, cellars: cellars, cellarsLeadBack: true).app.modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [1_158, 2_046, 3_822])
	}

	// MARK: Apps

	/// One app of the loop.
	struct Loop: Sendable, CustomTestStringConvertible {
		/// The type that `House` builds, at which the loop begins.
		enum Entry: String {
			case room
			case passage
		}

		/// The type on the way round that makes a `Lamp`.
		enum MakerOfLamp: String {
			case nobody
			case room
			case passage
			case cellar
			/// `Door` forwards one.
			case door
			/// `Door` instantiates one beside its place.
			case doorItself
		}

		/// The type above the loop that makes a `Lamp`.
		enum OwnerOfLamp: String {
			case house
			case root
			case nobody
		}

		/// The type whose property the window is.
		enum HolderOfWindow: String {
			case room
			/// A type that each `Room` builds.
			case nook
			/// A library type of another module that each `Room` builds, whose place `House` passes up to the app.
			case attic
			/// A type that fills the place of `Gate`, a library type of another module that each `Room` builds beside its `Door`.
			case porch
			case passage
			/// The first type between `Passage` and `Room`.
			case cellar
			case roomAndPassage
			/// `Room` holds a second one, `skylight`.
			case roomTwice
		}

		/// How the app’s fill of `Window` reads the lamp.
		enum PaneReads: String {
			case lamp
			case lampIfAvailable
			case nothing
		}

		/// The loops with a window that reads a lamp made anew on the way round.
		static let readingLampMadeAnew = [false, true].flatMap { isWindowRequired in
			[
				Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .root),
				Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .nobody, paneReads: .lampIfAvailable),
				Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .root, holderOfWindow: .nook),
				Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .root, holderOfWindow: .roomAndPassage),
				Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired),
				Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, paneReads: .lampIfAvailable),
				Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, ownerOfLamp: .root, houseReceivesLamp: true),
				Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: isWindowRequired, holderOfWindow: .nook),
				Loop(entry: .room, makerOfLamp: .doorItself, isWindowRequired: isWindowRequired, ownerOfLamp: .root),
				Loop(entry: .room, makerOfLamp: .door, isWindowRequired: isWindowRequired, holderOfWindow: .porch),
				Loop(entry: .passage, makerOfLamp: .door, isWindowRequired: isWindowRequired, ownerOfLamp: .root),
				Loop(entry: .passage, makerOfLamp: .door, isWindowRequired: isWindowRequired, ownerOfLamp: .root, holderOfWindow: .cellar),
			]
		}

		let entry: Entry
		let makerOfLamp: MakerOfLamp
		let isWindowRequired: Bool
		var ownerOfLamp = OwnerOfLamp.house
		/// Whether `House` receives the lamp that the root makes.
		var houseReceivesLamp = false
		var paneReads = PaneReads.lamp
		var labelOfNextRoom = "room"
		var holderOfWindow = HolderOfWindow.room
		/// Whether `Attic` receives the lamp, so that the level of its place holds it.
		var atticReceivesLamp = false
		/// Whether the module of `Window` fulfills it, not the app.
		var isPaneBesideWindow = false
		/// How many values a `Room`’s window is handed, and how many types stand between `Passage` and `Room`.
		var lamps = 1
		var cellars: Int?
		/// Whether each `Cellar` but the first builds the one before it again.
		var cellarsLeadBack = false
		var isDoorBuilderSendable = false

		var testDescription: String {
			"from \(entry.rawValue), lamp made by \(ownerOfLamp.rawValue)\(houseReceivesLamp ? " for house" : "") and \(makerOfLamp.rawValue), window \(isWindowRequired ? "required" : "only if available") reads \(paneReads.rawValue), next room \(labelOfNextRoom)\(holderOfWindow == .room ? "" : ", held by \(holderOfWindow.rawValue)\(atticReceivesLamp ? " that receives the lamp" : "")")"
		}

		/// How an error names the type that declares the first window on the loop, and the window.
		var ownerOfFirstWindow: String {
			switch holderOfWindow {
			case .room, .roomAndPassage, .roomTwice: "`Room`"
			case .nook: "`Nook`"
			case .attic: "`Attic`"
			case .porch: "`Porch`"
			case .passage: "`Passage`"
			case .cellar: "`Cellar0`"
			}
		}

		var spelledWindow: String {
			isWindowRequired ? "`window: any Window` (`window` of `windowBuilder`)" : "`window: (any Window)?` (`window` of `windowOptionalBuilder`)"
		}

		/// What the windows of the first four rounds read in one module: each a lamp, numbered in the order they are met.
		var windowsInOneModule: [String] {
			var lampsMade = 0
			var lamp: Int?
			var lampsMet = [Int]()
			var windows = [String]()
			func makeLamp(ifMadeBy maker: MakerOfLamp) {
				if makerOfLamp == maker {
					lampsMade += 1
					lamp = lampsMade
				}
			}
			func readWindows(of holder: String) {
				for _ in windowsByHolder[holder, default: []] {
					guard paneReads != .nothing, let lamp else {
						windows.append("no lamp")
						continue
					}
					if !lampsMet.contains(lamp) {
						lampsMet.append(lamp)
					}
					windows.append("lamp \(lampsMet.firstIndex(of: lamp)!)")
				}
			}
			if ownerOfLamp != .nobody {
				lamp = 0
			}
			for round in 0..<4 {
				if round > 0 {
					makeLamp(ifMadeBy: .door)
					makeLamp(ifMadeBy: .doorItself)
				}
				if round > 0 || entry == .passage {
					makeLamp(ifMadeBy: .passage)
					readWindows(of: "passage")
					makeLamp(ifMadeBy: .cellar)
					readWindows(of: "passage.cellar0")
				}
				makeLamp(ifMadeBy: .room)
				readWindows(of: "room")
			}
			return windows
		}

		/// What the windows of the first four rounds read, or `nil` for one that a round lacks.
		var windows: String {
			let nextRoom = "passage\(numberOfCellars == 0 ? "" : ".cellar0").\(labelOfNextRoom)"
			let lamp = paneReads == .nothing ? "nil as Lamp?" : "window.lamp0 as Lamp?"
			func reads(of holder: String) -> String {
				windowsByHolder[holder, default: []].map { "read(\(holder).\($0)); " }.joined()
			}
			return """
			{
				var lamps = [Lamp]()
				var windows = [String]()
				func read(_ window: (any Window)?) {
					windows.append(window.map { window in
						guard let lamp = \(lamp) else { return "no lamp" }
						if !lamps.contains(where: { $0 === lamp }) { lamps.append(lamp) }
						return "lamp \\(lamps.firstIndex { $0 === lamp }!)"
					} ?? "nil")
				}
				let house = Root().house
				var nextPassage: Passage? = \(entry == .passage ? "house.passage" : "nil")
				var nextRoom: Room? = \(entry == .room ? "house.room" : "nil")
				for _ in 0..<4 {
					if let passage = nextPassage { \(reads(of: "passage"))\(reads(of: "passage.cellar0"))nextRoom = \(nextRoom) }
					guard let room = nextRoom else { continue }
					\(reads(of: "room"))
					nextPassage = (room.doorBuilder.instantiate(\(makerOfLamp == .door ? "Lamp()" : "")).hall as! Passage)
				}
				return windows
			}()
			"""
		}

		/// The ways to the windows of a `Room` and of what a `Passage` leads to, by who holds them.
		private var windowsByHolder: [String: [String]] {
			switch holderOfWindow {
			case .room: ["room": ["window"]]
			case .nook: ["room": ["nook.window"]]
			case .attic: ["room": ["attic.window"]]
			case .porch: ["room": ["gateBuilder.instantiate().window"]]
			case .passage: ["passage": ["window"]]
			case .cellar: ["passage.cellar0": ["window"]]
			case .roomAndPassage: ["passage": ["window"], "room": ["window"]]
			case .roomTwice: ["room": ["window", "skylight"]]
			}
		}

		var app: LibraryOwnTreeApp {
			let lampDeclarations = (0..<lamps).map { "@Instantiated public let lamp\($0): Lamp" }
			func made(by maker: MakerOfLamp) -> [String] {
				makerOfLamp == maker ? lampDeclarations : []
			}
			let window = isWindowRequired ? "@Instantiated public let window: any Window" : "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"
			let nextRoom = "@Instantiated public let \(labelOfNextRoom): Room"
			let cellars = (0..<numberOfCellars).map { index in
				Self.type("Cellar\(index)", made(by: .cellar) + (holderOfWindow == .cellar && index == 0 ? [window] : []) + (cellarsLeadBack && index > 0 ? ["@Instantiated public let cellarBefore\(index): Instantiator<Cellar\(index - 1)>"] : []) + [index + 1 == numberOfCellars ? nextRoom : "@Instantiated public let cellar\(index + 1): Cellar\(index + 1)"])
			}
			let (requirements, reads) = switch paneReads {
			case .lamp:
				((0..<lamps).map { "var lamp\($0): Lamp { get }" }, (0..<lamps).map { "@Received public let lamp\($0): Lamp" })
			case .lampIfAvailable:
				((0..<lamps).map { "var lamp\($0): Lamp? { get }" }, (0..<lamps).map { "@Received(onlyIfAvailable: true) public let lamp\($0): Lamp?" })
			case .nothing:
				([String](), [String]())
			}
			let pane = Self.type("Pane", conformances: ", Window", fulfilling: "Window", reads)
			let windowDeclarations = "public protocol Window: AnyObject { \(requirements.joined(separator: "; ")) }" + (isPaneBesideWindow ? "\n\(pane)" : "")
			let propertiesOfRoom = switch holderOfWindow {
			case .room, .roomAndPassage: [window]
			case .roomTwice: [window, window.replacingOccurrences(of: "let window:", with: "let skylight:")]
			case .nook: ["@Instantiated public let nook: Nook"]
			case .attic: ["@Instantiated public let attic: Attic"]
			case .porch: ["@Instantiated public let gateBuilder: Instantiator<Gate>"]
			case .passage, .cellar: [String]()
			}
			let windowsOfPassage = holderOfWindow == .passage || holderOfWindow == .roomAndPassage ? [window] : []
			let text = """
			// module: Doors package: Shop
			public protocol Hall: AnyObject {}
			\(Self.type("Lamp", []))
			\(Self.type("Door", isLibraryType: true, (makerOfLamp == .door ? ["@Forwarded public let lamp0: Lamp"] : []) + made(by: .doorItself) + ["@Instantiated public let hall: any Hall"]))
			\(holderOfWindow == .attic ? "\(windowDeclarations)\n\(Self.type("Attic", isLibraryType: true, (atticReceivesLamp ? ["@Received public let lamp0: Lamp"] : []) + [window]))" : "")
			\(holderOfWindow == .porch ? "public protocol Side: AnyObject {}\n\(Self.type("Gate", isLibraryType: true, ["@Instantiated public let side: any Side"]))" : "")
			// module: Houses package: Shop
			import Doors
			\(holderOfWindow == .attic ? "" : windowDeclarations)
			\(Self.type("Passage", conformances: ", Hall", fulfilling: "Hall", made(by: .passage) + windowsOfPassage + [numberOfCellars == 0 ? nextRoom : "@Instantiated public let cellar0: Cellar0"]))
			\(holderOfWindow == .nook ? Self.type("Nook", [window]) : "")
			\(holderOfWindow == .porch ? "\(Self.type("Porch", conformances: ", Side", fulfilling: "Side", [window]))\nextension Gate { public var window: (any Window)? { (side as! Porch).window } }" : "")
			\(Self.type("Room", made(by: .room) + ["@Instantiated public let doorBuilder: \(isDoorBuilderSendable ? "Sendable" : "")Instantiator<Door>"] + propertiesOfRoom))
			\(Self.type("House", isLibraryType: true, (ownerOfLamp == .house ? lampDeclarations : []) + (houseReceivesLamp ? ["@Received public let lamp0: Lamp"] : []) + ["@Instantiated public let \(entry.rawValue): \(entry == .room ? "Room" : "Passage")"]))
			\(cellars.joined(separator: "\n"))
			// module: App package: Shop
			import Doors
			import Houses
			\(isPaneBesideWindow ? "" : pane)
			\(Self.type("Root", isRoot: true, (ownerOfLamp == .root ? lampDeclarations : []) + ["@Instantiated public let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "loop-through-another-library", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		/// The app’s modules but the last, which alone fulfills the window.
		var libraries: [ModuleFixture] {
			app.modules(reversed: false).dropLast()
		}

		private var numberOfCellars: Int {
			cellars ?? (makerOfLamp == .cellar || holderOfWindow == .cellar ? 1 : 0)
		}

		static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformances: String = "", fulfilling type: String? = nil, _ declarations: [String]) -> String {
			let arguments = (isLibraryType ? ["generateDependencyTree: true"] : []) + (isRoot ? ["isRoot: true"] : []) + (type.map { ["fulfillingAdditionalTypes: [\($0).self]"] } ?? [])
			let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
			public final class \(name): Instantiable\(conformances) {
				public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
			\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
			}
			"""
		}
	}

	/// Two loops of `House`’s types that share a type, of which one comes back through `Door`.
	struct TwoLoops: Sendable, CustomTestStringConvertible {
		static let all = [
			TwoLoops(
				testDescription: "the loop through Door inside one of Porch",
				isLampInDoor: true,
				types: [
					("Passage", ["window: any Window", "shed: Shed"]),
					("Porch", ["yard: Yard"]),
					("Yard", ["porchBuilder: Instantiator<Porch>", "shed: Shed"]),
					("Shed", ["window: any Window", "doorBuilder: Instantiator<Door>"]),
					("House", ["yard: Yard"]),
				],
				expectedWayRound: "`Door` declares between where `Yard` instantiates `shed: Shed` and where `Passage` instantiates it again. Inline, the `Shed` built again receives `Door`’s `lamp`, but SafeDI hands the builder for `Shed`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle.",
			),
			TwoLoops(
				testDescription: "the same with windows built only if available",
				isLampInDoor: true,
				types: [
					("Passage", ["window: (any Window)?", "shed: Shed"]),
					("Porch", ["yard: Yard"]),
					("Yard", ["porchBuilder: Instantiator<Porch>", "shed: Shed"]),
					("Shed", ["window: (any Window)?", "doorBuilder: Instantiator<Door>"]),
					("House", ["yard: Yard"]),
				],
				expectedWayRound: "`Door` declares between where `Yard` instantiates `shed: Shed` and where `Passage` instantiates it again. Inline, the `Shed` built again receives `Door`’s `lamp`, but SafeDI hands the builder for `Shed`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) the same values at every level of that cycle.",
			),
			TwoLoops(
				testDescription: "the same with lazy windows",
				isLampInDoor: true,
				types: [
					("Passage", ["window: LazilyInstantiated<any Window>", "shed: Shed"]),
					("Porch", ["yard: Yard"]),
					("Yard", ["porchBuilder: Instantiator<Porch>", "shed: Shed"]),
					("Shed", ["window: LazilyInstantiated<any Window>", "doorBuilder: Instantiator<Door>"]),
					("House", ["yard: Yard"]),
				],
				expectedWayRound: "`Door` declares between where `Yard` instantiates `shed: Shed` and where `Passage` instantiates it again. Inline, the `Shed` built again receives `Door`’s `lamp`, but SafeDI hands the builder for `Shed`’s `window: LazilyInstantiated<any Window>` (`window` of `windowBuilder`) the same values at every level of that cycle.",
			),
			TwoLoops(
				testDescription: "a loop of Porch inside the one through Door",
				isLampInDoor: true,
				types: [
					("Passage", ["attic: Attic"]),
					("Attic", ["window: any Window", "porchBuilder: Instantiator<Porch>", "yard: Yard"]),
					("Porch", ["window: any Window", "attic: Attic"]),
					("Yard", ["doorBuilder: Instantiator<Door>"]),
					("House", ["passage: Passage"]),
				],
				expectedWayRound: "`Door` declares between where `House` instantiates `passage: Passage` and where `Door` instantiates it again. Inline, the `Passage` built again receives `Door`’s `lamp`, but SafeDI hands the builder for `Attic`’s `window: any Window` (`window` of `windowBuilder`) and `Porch`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle.",
			),
			TwoLoops(
				testDescription: "the window on the loop without Door",
				isLampInDoor: true,
				types: [
					("Passage", ["attic: Attic"]),
					("Attic", ["yard: Yard", "doorBuilder: Instantiator<Door>"]),
					("Porch", ["attic: Attic"]),
					("Yard", ["porchBuilder: Instantiator<Porch>", "window: any Window"]),
					("House", ["attic: Attic"]),
				],
				expectedWayRound: "`Door` declares between where `House` instantiates `attic: Attic` and where `Passage` instantiates it again. Inline, the `Attic` built again receives `Door`’s `lamp`, but SafeDI hands the builder for `Yard`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle.",
			),
			TwoLoops(
				testDescription: "the lamp made by a type of the library",
				isLampInDoor: false,
				types: [
					("Passage", ["yard: Yard"]),
					("Yard", ["lamp: Lamp", "porchBuilder: Instantiator<Porch>"]),
					("Porch", ["shed: Shed"]),
					("Shed", ["porchBuilder: Instantiator<Porch>", "doorBuilder: Instantiator<Door>", "window: any Window"]),
					("House", ["porch: Porch"]),
				],
				expectedWayRound: "`Yard` declares between where `House` instantiates `porch: Porch` and where `Yard` instantiates it again. Inline, the `Porch` built again receives `Yard`’s `lamp`, but SafeDI hands the builder for `Shed`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle.",
			),
		]

		let testDescription: String
		/// Whether `Door` makes the lamp, not `Yard`.
		let isLampInDoor: Bool
		/// `House`’s module: each type with what it instantiates. `Passage` fills `Door`’s place.
		let types: [(name: String, properties: [String])]
		/// What the error says between the received lamp and its advice.
		let expectedWayRound: String

		/// The line of the lamp’s declaration, the first of its type’s.
		var lineOfLamp: Int {
			isLampInDoor ? 10 : 11
		}

		func app(ownerOfLamp: Loop.OwnerOfLamp) -> LibraryOwnTreeApp {
			let instantiatedLamp = "@Instantiated public let lamp: Lamp"
			let lampRead = ownerOfLamp == .root ? "@Received public let lamp: Lamp" : "@Received(onlyIfAvailable: true) public let lamp: Lamp?"
			let declarations = types.map { name, properties in
				Loop.type(name, isLibraryType: name == "House", conformances: name == "Passage" ? ", Hall" : "", fulfilling: name == "Passage" ? "Hall" : nil, properties.map { "@Instantiated\($0.hasSuffix("?") ? "(onlyIfAvailable: true)" : "") public let \($0)" })
			}
			let text = """
			// module: Doors package: Shop
			public protocol Hall: AnyObject {}
			\(Loop.type("Lamp", []))
			\(Loop.type("Door", isLibraryType: true, (isLampInDoor ? [instantiatedLamp] : []) + ["@Instantiated public let hall: any Hall"]))
			// module: Houses package: Shop
			import Doors
			public protocol Window: AnyObject {}
			\(declarations.joined(separator: "\n"))
			// module: App package: Shop
			import Doors
			import Houses
			\(Loop.type("Pane", conformances: ", Window", fulfilling: "Window", [lampRead]))
			\(Loop.type("Root", isRoot: true, (ownerOfLamp == .root ? [instantiatedLamp] : []) + ["@Instantiated public let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "two-loops-through-another-library", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Compiles `loop`’s app in its three modules and in one. The windows have to be `windows` in the first and
	/// `loop.windowsInOneModule` in the second.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ loop: Loop, reversed: Bool, expecting windows: [String]) async throws {
		let app = loop.app
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: "{ let windows = \(loop.windows); return windows == \(loop.windowsInOneModule) ? \(windows) : windows }()",
			splitProbe: loop.windows,
			filesToDelete: &files,
		)
	}
}
